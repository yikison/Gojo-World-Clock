import Cocoa

// The clock has one controller. Tests use their own isolated defaults suite.
enum W {
    static let core = Array(Places.languages.prefix(12))
    static var store = UserDefaults.standard
    static let tools = [("timeline","时间滑动"),("overlap","共同工作时间"),("offset","时差对照"),("calendar","节假日月历"),("bank","银行营业提示"),("dst","夏令时提醒"),("sun","日出日落"),("groups","收藏与分组"),("formats","小时制与温度单位"),("compact","紧凑模式")]
    static var ui:String { store.string(forKey:"world.interface") ?? "zh-Hans" }
    static var mode:String { store.string(forKey:"world.display") ?? "same" }
    static func lang(_ i:Int)->String {
        switch mode {
        case "same":return ui
        case "local":return Places.local(i)
        case "custom":return store.string(forKey:"world.lang."+photoRegionKeys[i]) ?? store.string(forKey:"world.base") ?? ui
        default:return mode
        }
    }
    static func enabled(_ key:String)->Bool {
        #if BASIC
        return false
        #else
        if store.bool(forKey:"world.disable") {return false}
        return store.object(forKey:"world.feature."+key) as? Bool ?? (key != "compact")
        #endif
    }
    static var compact:Bool { enabled("compact") }
    static var hasTools:Bool { tools.prefix(7).contains { enabled($0.0) } }
    static func option(_ key:String,_ i:Int)->Bool {
        guard enabled("formats") else {return false}
        return store.object(forKey:key+"."+photoRegionKeys[i]) as? Bool ?? store.bool(forKey:key)
    }
    static func load<T:Decodable>(_ resource:String,_ type:T.Type)->T? {
        guard let u=Bundle.main.url(forResource:resource,withExtension:"json"),let data=try? Data(contentsOf:u) else {return nil}
        return try? JSONDecoder().decode(type,from:data)
    }
    static let copy = load("WorldUI",[String:[String:String]].self) ?? [:]
    // Keep local translations and fill gaps in newly added regional holidays.
    static let festivals: [String:[String:[String]]] = {
        let rows = load("Festivals",[String:[String:[String]]].self) ?? [:]
        let english = rows["en"] ?? [:]
        return rows.mapValues { $0.merging(english) { local,_ in local } }
    }()
    static let weatherLabels=[
        "zh-Hant":"動態天氣",
        "en":"Dynamic weather",
        "pt-BR":"Clima dinâmico",
        "ja":"天気のアニメーション",
        "ko":"날씨 효과",
        "fr":"Météo dynamique",
        "de":"Dynamisches Wetter",
        "es":"Tiempo dinámico",
        "it":"Meteo dinamico",
        "ru":"Динамическая погода",
        "ar":"الطقس المتحرك",
        "nl":"Dynamisch weer",
        "tr":"Dinamik hava durumu",
        "pl":"Dynamiczna pogoda",
        "sv":"Dynamiskt väder",
        "da":"Dynamisk vejr",
        "fi":"Dynaaminen sää",
        "nb":"Dynamisk vær",
        "cs":"Dynamické počasí",
        "hu":"Dinamikus időjárás",
        "ro":"Vreme dinamică",
        "uk":"Динамічна погода",
        "el":"Δυναμικός καιρός",
        "th":"สภาพอากาศแบบเคลื่อนไหว",
        "vi":"Thời tiết động",
        "id":"Cuaca dinamis",
        "he":"מזג אוויר דינמי",
        "hi":"गतिशील मौसम",
        "ms":"Cuaca dinamik",
        "ca":"Temps dinàmic",
        "hr":"Dinamično vrijeme",
        "sk":"Dynamické počasie",
        "bg":"Динамично време",
        "sl":"Dinamično vreme",
        "sr-Latn":"Dinamično vreme",
        "fa":"آب‌وهوای پویا",
        "bn":"আবহাওয়ার অ্যানিমেশন",
        "fil":"Gumagalaw na panahon",
    ]
    static func t(_ key:String,_ language:String?=nil)->String {
        let l=language ?? ui
        if l=="zh-Hans" {return key}
        if key=="动态天气" {return weatherLabels[l] ?? "Dynamic weather"}
        return copy[l]?[key] ?? copy["en"]?[key] ?? key
    }
    static func languageName(_ code:String)->String {
        let names=["简体中文","繁體中文","English","Português (Brasil)","日本語","한국어","Français","Deutsch","Español","Italiano","Русский","العربية"]
        if let i=core.firstIndex(of:code) {return names[i]}
        let locale=Locale(identifier:code)
        return locale.localizedString(forIdentifier:code)?.capitalized(with:locale) ?? code
    }
    static func city(_ i:Int,_ l:String)->String {Places.city(i,l)}
    static func label(_ i:Int,_ l:String)->String {
        let city=Places.city(i,l), country=Places.country(i,l)
        if city==country || country.isEmpty {return city}
        return (l.hasPrefix("zh") || l=="ko" || l=="ja") ? country+" · "+city : city+" · "+country
    }
    static func time(_ i:Int,_ d:Date,_ l:String)->String {
        option("world.12",i) ? localized("h:mm a",locations[i].zone,"en_US_POSIX").string(from:d) : locations[i].time.string(from:d)
    }
    private static var formats=[String:DateFormatter]()
    static func localized(_ pattern:String,_ tz:TimeZone,_ l:String)->DateFormatter {
        let key=pattern+"|"+tz.identifier+"|"+l
        if let f=formats[key] {return f}
        let f=DateFormatter()
        f.locale=Locale(identifier:l)
        f.calendar=Calendar(identifier:.gregorian)
        f.timeZone=tz
        f.dateFormat=pattern
        if formats.count>800 {formats.removeAll(keepingCapacity:true)}
        formats[key]=f
        return f
    }
    private static func weekdayPattern(_ l:String)->String {
        if l=="en" {return "MMM d · EEE"}
        return DateFormatter.dateFormat(fromTemplate:"MMMdEEE",options:0,locale:Locale(identifier:l)) ?? "d MMM EEE"
    }
    // Keep the full localized date for details and accessibility.
    static func cardDate(_ i:Int,_ d:Date,_ l:String)->String {
        // On a world-clock face every date stands on its own. A relative
        // label compares to the Mac's zone and can look like stale data.
        let pattern=l.hasPrefix("zh") ? "M.d EEE" : weekdayPattern(l)
        return localized(pattern,locations[i].zone,l).string(from:d)
    }
    static func dateLine(_ i:Int,_ d:Date,_ l:String)->String {
        let loc=locations[i]
        if l=="zh-Hans" {return loc.dateAndWeekday(at:d)}
        let template=l=="zh-Hant" ? "M月d日 EEEE" : weekdayPattern(l)
        let date=localized(template,loc.zone,l).string(from:d)
        return t(loc.calendarDay(at:d),l)+"  "+date
    }
    static func base(_ e:ClockHoliday)->String {e.name.replacingOccurrences(of:"（补休）",with:"")}
    static func event(_ e:ClockHoliday,_ l:String)->String {
        if l=="zh-Hans" {return e.label}
        let k=base(e)
        let name=festivals[l]?[k]?.first ?? festivals["en"]?[k]?.first ?? e.sourceName
        return (e.estimated ? t("预计",l)+" · " : "")+name+(e.name==k ? "" : " ("+t("补休",l)+")")
    }
    static let bankKeys=["银行提前关门":"银行柜台","银行时段待定":"当天可能调整柜台营业时间，具体以当年公告为准。","银行休业":"巴西银行网点暂停对外营业，Pix 仍可使用。","网点安排待核":"地方假日，网点营业情况请查当地公告。","预计银行休业":"预计银行休业，以当年公告为准。","银行特殊营业":"银行通常延后开门，具体时段以网点公告为准。","联储休业":"联储银行休业，商业银行以网点公告为准。","联储照常营业":"联邦机关补休，联储银行照常营业。","英国银行假日":"英格兰银行假日，具体营业安排以网点为准。"]
    static func bank(_ e:ClockHoliday,_ l:String)->String {
        guard let b=e.bank else{return ""}
        return t(bankKeys[b] ?? b,l)+(b=="银行提前关门" ? " 09:00–11:00" : "")
    }
    static func detail(_ e:ClockHoliday,_ l:String)->String {
        event(e,l)+" · "+t(e.kind,l)+(e.bank.map{" · "+t($0,l)} ?? "")
    }
    static func story(_ e:ClockHoliday,_ i:Int,_ l:String)->String {
        if l=="zh-Hans" {return e.story(for:i)}
        let k=base(e)
        let pair=festivals[l]?[k] ?? festivals["en"]?[k] ?? []
        return [bank(e,l),pair.count>1 ? pair[1] : "",e.estimated ? t("节日日期为预计，以当地公告为准。",l) : ""].filter{!$0.isEmpty}.joined(separator:"\n")
    }
    static func title(_ notice:HolidayCatalog.Notice,_ l:String,short:Bool=false)->String {
        if l=="zh-Hans" && !short {return notice.title}
        let e=notice.events[0]
        let suffix=notice.events.count>1 ? " +\(notice.events.count-1)" : ""
        let md=notice.day.split(separator:"/")
        let day=(["zh-Hans","zh-Hant","ja","ko","en"].contains(l) ? notice.day : md.reversed().joined(separator:"/"))
        var extra=""
        if !short, let bank=e.bank, bank.hasPrefix("银行") || bank=="预计银行休业" {extra=" · "+t(bank,l)}
        return day+"  "+event(e,l)+extra+suffix
    }
    static func zone(_ i:Int,_ d:Date,_ l:String)->String {
        let place=locations[i]
        if l=="zh-Hans" {return place.relative(at:d)+"\n\n"+place.explanation(at:d)}
        let diff=(place.zone.secondsFromGMT(for:d)-chinaZone.secondsFromGMT(for:d))/60
        let delta=String(format:"%+d:%02d",abs(diff)/60,abs(diff)%60).replacingOccurrences(of:"+",with:diff<0 ? "−" : "+")
        let name=place.zone.localizedName(for:place.zone.isDaylightSavingTime(for:d) ? .daylightSaving : .standard,locale:Locale(identifier:l)) ?? place.zone.identifier
        let fixed=i==4 && place.title=="太平洋标准时间"
        return city(0,l)+" "+delta+"\n\n"+name+" · "+place.zone.identifier+"\n"+(fixed ? t("当地时间固定为 UTC−8，加州实行夏令时期间慢一小时。",l) : t(place.zone.isDaylightSavingTime(for:d) ? "夏令时" : "标准时间",l))
    }
}

extension ClockController {
    func worldRefresh(_ refit:Bool=false) {
        clock.faces.removeAll()
        activePopover?.close()
        if refit {refitScreen()} else {layoutContent()}
        updateClockAccessibility()
        cityPicker?.refresh()
    }
    @objc func worldChoose(_ sender:NSMenuItem) {
        guard let pair=sender.representedObject as? [String],pair.count==2 else{return}
        let k=pair[0], v=pair[1]
        if W.mode != "custom" && ((k=="world.display" && v=="custom") || k.hasPrefix("world.lang.")) {
            // Preserve each current card until it is explicitly changed.
            // Direct city edits start from what is displayed. Explicitly returning
            // to Custom instead restores the previously saved choices.
            let editingCity = k.hasPrefix("world.lang.")
            for i in locations.indices where editingCity || settings.object(forKey:"world.lang."+photoRegionKeys[i])==nil {
                settings.set(W.lang(i),forKey:"world.lang."+photoRegionKeys[i])
            }
        }
        if v=="toggle" {settings.set(!settings.bool(forKey:k),forKey:k)}
        else if v=="remove" {settings.removeObject(forKey:k)}
        else if v=="on" || v=="off" {settings.set(v=="on",forKey:k)}
        else {settings.set(v,forKey:k)}
        if k.hasPrefix("world.lang.") {settings.set("custom",forKey:"world.display")}
        #if !BASIC
        if k=="world.motion" && v=="static" {resetWarning()}
        #endif
        if k=="world.layout" || k.hasPrefix("world.layout.") {clock.applyDesign(settings)}
        worldRefresh(k=="world.disable" || k=="world.feature.compact")
        #if !BASIC
        if k=="world.motion" && v != "static" {fetchWarning()}
        #endif
    }
    func worldItem(_ title:String,_ k:String,_ value:String,_ checked:Bool?=nil)->NSMenuItem {
        let item=NSMenuItem(title:title,action:#selector(worldChoose(_:)),keyEquivalent:"")
        item.target=self;item.representedObject=[k,value]
        if let b=checked {item.state=b ? .on : .off}
        return item
    }
    func languageMenu(_ i:Int?=nil,interface:Bool=false)->NSMenu {
        let m=NSMenu()
        let k=i.map{"world.lang."+photoRegionKeys[$0]} ?? (interface ? "world.interface" : "world.display")
        let current=i.map{W.lang($0)} ?? (interface ? W.ui : W.mode)
        if !interface && i==nil {
            for (value,title) in [("same","跟随界面"),("local","当地语言"),("custom","按城市设置")] {
                m.addItem(worldItem(W.t(title),k,value,current==value))
            }
            m.addItem(.separator())
        }
        for l in W.core {m.addItem(worldItem(W.languageName(l),k,l,l==current))}
        do {
            let more=NSMenu()
            let hint=NSMenuItem(title:W.t("仅地名与日期，其他内容为英语"),action:nil,keyEquivalent:"")
            hint.isEnabled=false;more.addItem(hint)
            for l in Places.languages.dropFirst(12) {more.addItem(worldItem(W.languageName(l),k,l,l==current))}
            let system=NSMenu()
            let label=W.t("系统语言 · 日期和部分地名")
            system.delegate=self
            system.identifier=NSUserInterfaceItemIdentifier(k)
            system.addItem(withTitle:label,action:nil,keyEquivalent:"")
            more.addItem(.separator())
            more.sub(label,system)
            m.sub(W.t("更多地名和日期语言"),more)
        }
        return m
    }
    func formatMenu(_ i:Int?=nil)->NSMenu {
        let m=NSMenu()
        for (k,title1,title2) in [("world.12","24 h","12 h"),("world.f","°C","°F")] {
            if m.items.count>0 {m.addItem(.separator())}
            let key=k+(i.map{"."+photoRegionKeys[$0]} ?? "")
            let actual=settings.object(forKey:key) as? Bool
            if i != nil {m.addItem(worldItem(W.t("默认"),key,"remove",actual==nil))}
            let value=actual ?? (i==nil ? false : nil)
            m.addItem(worldItem(title1,key,"off",value==false))
            m.addItem(worldItem(title2,key,"on",value==true))
        }
        return m
    }
    func extrasMenu()->NSMenu {
        let m=NSMenu(), enabled = !settings.bool(forKey:"world.disable")
        m.addItem(worldItem(W.t("启用增强功能"),"world.disable","toggle",enabled))
        if enabled {
            m.addItem(.separator())
            for (key,name) in W.tools {
                m.addItem(worldItem(W.t(name),"world.feature."+key,W.enabled(key) ? "off" : "on",W.enabled(key)))
            }
        }
        return m
    }
    @objc func launchTools() {
        #if !BASIC
        guard W.hasTools,let i=clock.orderedLocations.first else{return}
        showClockTools(i)
        #endif
    }
}
extension ClockController: NSMenuDelegate {
    // Defer the long macOS language list until its submenu is actually opened.
    func menuNeedsUpdate(_ system:NSMenu) {
        guard let k=system.identifier?.rawValue, system.items.count == 1 else {return}
        let current=settings.string(forKey:k)
        system.removeAllItems()
        let locale=Locale(identifier:W.ui)
        let names=Places.systemLanguages.map { code in
            (code, locale.localizedString(forLanguageCode:code) ?? W.languageName(code))
        }.sorted { $0.1.compare($1.1,locale:locale) == .orderedAscending }
        for (code,title) in names {
            let native=W.languageName(code)
            system.addItem(worldItem(title==native ? title : title+" · "+native,k,code,code==current))
        }
    }
}
extension NSMenu {
    func sub(_ text:String,_ menu:NSMenu) {
        let item=NSMenuItem(title:text,action:nil,keyEquivalent:"")
        item.submenu=menu;addItem(item)
    }
}
