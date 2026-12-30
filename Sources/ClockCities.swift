import Cocoa

struct ClockCity: Decodable {
    let key, country, countryEn, city, cityEn, zone: String
    let lat, lon: Double

    static func load(legacy: [String]) -> [ClockCity] {
        guard let url = Bundle.main.url(forResource:"cities", withExtension:"json"),
              let data = try? Data(contentsOf:url),
              let rows = try? JSONDecoder().decode([ClockCity].self, from:data),
              rows.map(\.key).starts(with:legacy), Set(rows.map(\.key)).count == rows.count,
              rows.allSatisfy({ !$0.key.isEmpty && (-90...90).contains($0.lat) && (-180...180).contains($0.lon) }),
              rows.dropFirst(legacy.count).allSatisfy({ TimeZone(identifier:$0.zone) != nil })
        else { return [] }
        return rows
    }

    private static let regionCodes: [String:String] = {
        let locale = Locale(identifier:"zh_CN")
        var codes = ["阿联酋":"AE","中国":"CN"]
        for code in Locale.Region.isoRegions.map(\.identifier) where code.count == 2 {
            if let name = locale.localizedString(forRegionCode:code) { codes[name] = code }
        }
        return codes
    }()
    var region: String { Self.regionCodes[country] ?? "" }
    var flag: String {
        guard region.count == 2 else { return "🌐" }
        return String(String.UnicodeScalarView(region.unicodeScalars.compactMap { UnicodeScalar(127397 + $0.value) }))
    }
    var label: String { country == city ? city : country + " · " + city }
    static func normalize(_ s:String) -> String {
        s.folding(options:[.diacriticInsensitive,.widthInsensitive,.caseInsensitive],locale:Locale(identifier:"en_US_POSIX"))
            .replacingOccurrences(of:"−",with:"-")
            .filter { !$0.isWhitespace && $0 != "_" && $0 != "·" && $0 != "." }
    }
    var searchIndex: String {
        let chinese = country + " " + city
        let pinyin = chinese.applyingTransform(.mandarinToLatin, reverse:false) ?? ""
        return Self.normalize([chinese, countryEn, cityEn, zone, key, pinyin, key == "vladivostok" ? "海参崴" : ""].joined(separator:"|"))
    }
}

private let searchIndex = clockCities.map(\.searchIndex)

extension ClockLocation {
    func calendarDay(at date:Date) -> String {
        let local = floor((date.timeIntervalSince1970 + Double(zone.secondsFromGMT(for:date))) / 86400)
        let shenzhen = floor((date.timeIntervalSince1970 + Double(chinaZone.secondsFromGMT(for:date))) / 86400)
        return local < shenzhen ? "昨天" : (local > shenzhen ? "明天" : "今天")
    }
}

extension ClockView {
    func label(_ i:Int) -> String {
        if let name = aliases[photoRegionKeys[i]] { return name }
        return clockCities.isEmpty ? locations[i].title : W.label(i,W.lang(i))
    }
    func matches(_ query:String) -> [Int] {
        let ordered = Places.ordered(W.ui)
        let q = ClockCity.normalize(query)
        guard !q.isEmpty else { return ordered }
        // A shared IANA zone (e.g. Asia/Shanghai) is not a city alias.
        // Preserve city-code searches even when a personal label is a country code.
        let aliasHits = Set(ordered.filter { i in
            guard let alias=aliases[photoRegionKeys[i]] else {return false}
            return ClockCity.normalize(alias)==q
        })
        func includingAliases(_ hits:[Int])->[Int] {
            guard !aliasHits.isEmpty else {return hits}
            return hits + ordered.filter {aliasHits.contains($0) && !hits.contains($0)}
        }
        if ["utc+","utc-","gmt+","gmt-"].contains(String(q.prefix(4))) {
            // Keep decimal points here: generic search normalization removes them.
            let raw=query.precomposedStringWithCompatibilityMapping.filter { !$0.isWhitespace }
            let value=String(raw.dropFirst(4))
            let sign=q.prefix(4).last=="-" ? -1 : 1
            let minutes:Int?
            if value.contains("."), value.allSatisfy({$0.isNumber || $0=="."}),
               let hours=Double(value), (0...14).contains(hours) {
                minutes=Int(exactly:hours*60)
            } else {
                var parts=value.split(separator:":",omittingEmptySubsequences:false)
                if parts.count==1 && (3...4).contains(value.count) {
                    parts=[value.dropLast(2),value.suffix(2)]
                }
                let m=parts.count==2 ? Int(parts[1]) : 0
                if (1...2).contains(parts.count), parts.allSatisfy({!$0.isEmpty && $0.count<=2 && $0.allSatisfy(\.isNumber)}),
                   let h=Int(parts[0]), let m, m<60, parts.count==1 || parts[1].count==2 {
                    minutes=h*60+m
                } else {minutes=nil}
            }
            guard let minutes, minutes<=14*60 else {return includingAliases([])}
            let seconds=sign*minutes*60
            return includingAliases(ordered.filter {locations[$0].zone.secondsFromGMT(for:now)==seconds})
        }
        if q.contains("/") {
            let hits=ordered.filter {ClockCity.normalize(locations[$0].zone.identifier)==q}
            if !hits.isEmpty {return includingAliases(hits)}
        }
        let cityCodes=["nyc":"newyork","sf":"pacific","hk":"hongkong"]
        if let key=cityCodes[q],let i=photoRegionKeys.firstIndex(of:key) {return includingAliases([i])}
        let shortcuts = ["brasil":"BR","unitedstatesofamerica":"US","unitedkingdom":"GB","greatbritain":"GB","britain":"GB","usa":"US","uk":"GB","prc":"CN","uae":"AE","ksa":"SA","rok":"KR","rsa":"ZA",
                         "印尼":"ID","澳洲":"AU","沙特":"SA","美利坚":"US","英国":"GB","大不列颠":"GB"]
        let code = shortcuts[q] ?? q.uppercased()
        if !clockCities.isEmpty && code.count == 2 && code.allSatisfy({ $0.isASCII && $0.isLetter }) {
            let hits = ordered.filter { clockCities[$0].region == code }
            if !hits.isEmpty { return includingAliases(hits) }
        }
        let exact=ordered.filter { i in
            clockCities.indices.contains(i) && (ClockCity.normalize(clockCities[i].cityEn)==q || ClockCity.normalize(clockCities[i].city)==q)
        }
        if !exact.isEmpty {return includingAliases(exact)}
        return ordered.filter { i in
            if Places.matches(i,query) || (!searchIndex.isEmpty && searchIndex[i].contains(q)) { return true }
            let place = locations[i]
            return ClockCity.normalize([place.title,label(i),place.zone.identifier,place.abbreviation(at:now),place.offset(at:now)].joined(separator:"|")).contains(q)
        }
    }
    func restoreOrder(_ settings: UserDefaults) {
        aliases = settings.dictionary(forKey:"clockAliases") as? [String:String] ?? [:]
        manual = settings.bool(forKey:"clockManual")
        var remaining = selectedLocations
        manualOrder = (settings.stringArray(forKey:"clockOrder") ?? []).compactMap { key in
            guard let index = photoRegionKeys.firstIndex(of:key) else { return nil }
            return remaining.remove(index)
        } + remaining.sorted()
    }
}

extension ClockController {
    func saveOrder(_ order:[Int], manual:Bool) {
        guard Set(order) == clock.selectedLocations, order.count == clock.selectedLocations.count else { return }
        if manual || clock.manual { settings.set(true,forKey:"clockHasManualOrder") }
        clock.manualOrder = order
        clock.manual = manual
        settings.set(order.map { photoRegionKeys[$0] },forKey:"clockOrder")
        settings.set(manual,forKey:"clockManual")
        layoutContent()
        updateClockAccessibility()
    }
    func rename(_ index:Int, to value:String) {
        guard locations.indices.contains(index) else { return }
        let name = String(value.trimmingCharacters(in:.whitespacesAndNewlines).prefix(24))
        clock.aliases[photoRegionKeys[index]] = name.isEmpty ? nil : name
        settings.set(clock.aliases,forKey:"clockAliases")
        clock.needsDisplay = true
        updateClockAccessibility()
    }
}
