import Foundation

enum Places {
    static let languages = [
        "zh-Hans", "zh-Hant", "en", "pt-BR", "ja", "ko", "fr", "de", "es", "it", "ru", "ar",
        "nl", "tr", "pl", "sv", "da", "fi", "nb", "cs", "hu", "ro", "uk", "el", "th", "vi",
        "id", "he", "hi", "ms", "ca", "hr", "sk", "bg", "sl", "sr-Latn", "fa", "bn", "fil"
    ]

    static let systemLanguages: [String] = {
        let ids=Set(Locale.availableIdentifiers.compactMap { Locale(identifier:$0).language.languageCode?.identifier })
        let bundled=Set(languages + ["pt","zh"])
        return ids.subtracting(bundled).sorted()
    }()

    private struct Place: Decodable {
        let local, region, pinyin, kana: String
        let names: [String: String] // Only translations differing from the English name.
        let aliases: [String]
    }
    private struct Catalog: Decodable {
        let places: [String: Place]
        let countries: [String: [String: String]]
    }

    private static let catalog: Catalog = {
        guard let url = Bundle.main.url(forResource: "WorldPlaces", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let catalog = try? JSONDecoder().decode(Catalog.self, from: data)
        else { return Catalog(places: [:], countries: [:]) }
        return catalog
    }()

    // Use stable keys. Multiple cities can share the same IANA time zone.
    private static let rows = photoRegionKeys.map { catalog.places[$0] }

    static func local(_ i: Int) -> String {
        rows.indices.contains(i) ? rows[i]?.local ?? "en" : "en"
    }

    static func city(_ i: Int, _ lang: String) -> String {
        guard clockCities.indices.contains(i) else {
            return photoRegionKeys.indices.contains(i) ? photoRegionKeys[i] : ""
        }
        let city = clockCities[i]
        if lang == "zh-Hans" || lang == "zh" { return city.city }
        return rows[i]?.names[lang == "pt" ? "pt-BR" : lang] ?? city.cityEn
    }

    static func country(_ i: Int, _ lang: String) -> String {
        guard clockCities.indices.contains(i) else { return "" }
        let city = clockCities[i]
        if lang == "zh-Hans" || lang == "zh" { return city.country }
        if let code = rows[i]?.region,
           let name = catalog.countries[lang == "pt" ? "pt-BR" : lang]?[code] { return name }
        if let code=rows[i]?.region, let name=Locale(identifier:lang).localizedString(forRegionCode:code) {return name}
        return city.countryEn
    }

    private static func reading(_ i: Int, _ lang: String) -> String {
        if let row = rows[i] {
            if lang.hasPrefix("zh") { return row.pinyin }
            if lang == "ja" { return row.kana }
        }
        return city(i, lang)
    }

    // Compute once, independent of the Mac's current language and the selected clock.
    private static var orders: [String:[Int]] = [:]
    static func ordered(_ lang: String) -> [Int] {
        if let cached=orders[lang] {return cached}
        let locale = Locale(identifier: lang)
        let keys = photoRegionKeys.indices.map { reading($0, lang) }
        let sorted = keys.indices.sorted {
            keys[$0].compare(keys[$1], options: .caseInsensitive, locale: locale) == .orderedAscending
        }
        orders[lang]=sorted
        return sorted
    }

    static func initial(_ i: Int, _ lang: String) -> String {
        guard rows.indices.contains(i) else { return "" }
        let key = reading(i, lang)
        guard let first = key.first, let scalar = first.unicodeScalars.first else { return "" }
        if lang == "ko", (0xAC00...0xD7A3).contains(scalar.value) {
            return String(Array("ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ")[Int(scalar.value - 0xAC00) / 588])
        }
        if lang == "ja", (0x30A1...0x30F6).contains(scalar.value),
           let hira = UnicodeScalar(scalar.value - 0x60) {
            return String(String(hira).decomposedStringWithCanonicalMapping.unicodeScalars.prefix(1))
        }
        let locale = Locale(identifier: lang)
        let letter = String(first).uppercased(with: locale)
        switch lang {
        case "cs", "sk":
            return key.hasPrefix("Ch") ? "Ch" : letter
        case "hi", "bn":
            return String(scalar)
        case "th":
            // Leading vowel signs sort under the following Thai consonant.
            return String(key.unicodeScalars.first { (0x0E01...0x0E2E).contains($0.value) } ?? scalar)
        case "ar", "fa":
            return "أإآ".contains(first) ? "ا" : letter
        case "es", "fr", "pt-BR", "de", "it", "en", "nl", "el", "ca":
            return letter.folding(options: .diacriticInsensitive, locale: locale)
        default: return letter
        }
    }

    private static let searchLocale = Locale(identifier: "en_US_POSIX")
    private static func normalized(_ value: String) -> String {
        value.folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: searchLocale)
            .filter { !$0.isWhitespace && !$0.isPunctuation }
            .replacingOccurrences(of: "أ", with: "ا")
            .replacingOccurrences(of: "إ", with: "ا")
            .replacingOccurrences(of: "آ", with: "ا")
    }

    // Keep terms separate so a query cannot straddle two unrelated translations.
    private static let index: [String] = photoRegionKeys.indices.map { i in
        guard clockCities.indices.contains(i) else { return normalized(photoRegionKeys[i]) }
        let city = clockCities[i]
        var terms = [city.city, city.cityEn, city.country, city.countryEn, city.key, city.country + city.city]
        if let row = rows[i] {
            terms += [row.pinyin, row.kana]
            terms += row.aliases
            terms += row.names.values
            terms += catalog.countries.values.compactMap { $0[row.region] }
        }
        return normalized(Set(terms).joined(separator: "|"))
    }

    static func matches(_ i: Int, _ query: String) -> Bool {
        guard index.indices.contains(i) else { return false }
        let q = normalized(query)
        if q.isEmpty { return query.allSatisfy(\.isWhitespace) }
        return !q.contains("|") && index[i].contains(q)
    }
}
