import Cocoa
import Foundation
import ImageIO
import Network


let brazilZone = TimeZone(identifier: "America/Sao_Paulo")!
let cyan = NSColor(calibratedRed: 0.59, green: 0.98, blue: 0.98, alpha: 1)
// Used exclusively by the AppKit main thread; keys are the finite UI formats/zones.
private var clockFormatters: [String: DateFormatter] = [:]
func formatter(_ format: String, zone: TimeZone) -> DateFormatter {
    let key = zone.identifier + "|" + format
    if let cached = clockFormatters[key] { return cached }
    let f = DateFormatter(); f.locale = Locale(identifier: "zh_CN"); f.timeZone = zone; f.dateFormat = format
    clockFormatters[key] = f; return f
}
let brazilTime = formatter("HH:mm", zone: brazilZone)

let chinaZone = TimeZone(identifier: "Asia/Shanghai")!
private enum ClockPhotoPart: String, CaseIterable {
    case morning, day, dusk, night

    init(_ part: ClockDayPart) {
        switch part {
        case .dawn: self = .morning
        case .morning, .noon, .afternoon: self = .day
        case .dusk: self = .dusk
        case .night: self = .night
        }
    }
}
let legacyKeys = ["shenzhen","brazil","tokyo","newyork","pacific","london","sydney","auckland","singapore","berlin","delhi","mexico","istanbul","jakarta"]
let clockCities = ClockCity.load(legacy:legacyKeys)
let photoRegionKeys = clockCities.isEmpty ? legacyKeys : clockCities.map(\.key)
struct ClockLocation {
    let title: String
    let zone: TimeZone
    let latitude: Double
    let longitude: Double
    var time: DateFormatter { formatter("HH:mm", zone: zone) }
    var date: DateFormatter { formatter("M月d日", zone: zone) }
    func dateAndWeekday(at date:Date)->String { calendarDay(at:date) + "  " + formatter("M月d日  EEEE",zone:zone).string(from:date) }
    func dayPart(at date: Date) -> ClockDayPart {
        ClockDayPart.at(date, latitude: latitude, longitude: longitude)
    }
    func season(at date:Date) -> String {
        var calendar=Calendar(identifier:.gregorian);calendar.timeZone=zone
        let month=calendar.component(.month,from:date)
        if zone.identifier == "Asia/Singapore" {
            switch month {
            case 12,1,2,3:return "东北季风季"
            case 6,7,8,9:return "西南季风季"
            default:return "季风过渡期"
            }
        }
        if zone.identifier == "Asia/Jakarta" { return (5...9).contains(month) ? "旱季" : "雨季" }
        let southern=latitude < 0
        // Calendar (meteorological) seasons switch at local midnight on Mar/Jun/Sep/Dec 1.
        let quarter=(month%12)/3
        return (southern ? ["夏季","秋季","冬季","春季"] : ["冬季","春季","夏季","秋季"])[quarter]
    }
    func abbreviation(at date: Date) -> String {
        switch title {
        case "深圳时间": return "CST"
        case "巴西圣保罗时间": return "BRT"
        case "美国纽约时间": return zone.isDaylightSavingTime(for: date) ? "EDT" : "EST"
        case "新加坡时间": return "SGT"
        case "日本东京时间": return "JST"
        case "英国伦敦时间": return zone.isDaylightSavingTime(for: date) ? "BST" : "GMT"
        case "澳大利亚悉尼时间": return zone.isDaylightSavingTime(for: date) ? "AEDT" : "AEST"
        case "新西兰奥克兰时间": return zone.isDaylightSavingTime(for: date) ? "NZDT" : "NZST"
        case "德国柏林时间": return zone.isDaylightSavingTime(for:date) ? "CEST" : "CET"
        case "印度新德里时间": return "IST"
        case "墨西哥城时间": return "CST"
        case "土耳其伊斯坦布尔时间": return "TRT"
        case "印尼雅加达时间": return "WIB"
        case "太平洋标准时间","太平洋时间": return zone.isDaylightSavingTime(for: date) ? "PDT" : "PST"
        default: return zone.abbreviation(for:date) ?? offset(at:date)
        }
    }
    func offset(at date: Date) -> String {
        let minutes = zone.secondsFromGMT(for: date) / 60
        let fraction = abs(minutes) % 60
        return "UTC" + (minutes >= 0 ? "+" : "−") + String(abs(minutes)/60)
            + (fraction == 0 ? "" : String(format:":%02d",fraction))
    }
    func relative(at date: Date) -> String {
        let minutes = (zone.secondsFromGMT(for:date)-chinaZone.secondsFromGMT(for:date))/60
        guard minutes != 0 else { return title == "深圳时间" ? "深圳基准" : "与深圳同一时间" }
        let fraction = abs(minutes) % 60
        return "比深圳" + (minutes < 0 ? "慢" : "快") + "\(abs(minutes)/60)小时"
            + (fraction == 0 ? "" : "\(fraction)分钟")
    }
    func explanation(at date: Date) -> String {
        let common = "夏令时是把标准时间拨快一小时，不按天气或是否入冬判断。美国实行夏令时的地区，一般从3月第二个星期日当地凌晨2点开始，到11月第一个星期日凌晨2点结束；2026年是3月8日至11月1日。标准时间也常被称作冬令时。"
        switch title {
        case "深圳时间": return "CST 在这里指 China Standard Time，深圳采用中国标准时间，UTC+8，全年不切换夏令时。注意美国中部标准时间也会缩写为 CST，但不是此处含义。"
        case "巴西圣保罗时间": return "BRT = Brasília Time，巴西利亚时间。圣保罗使用此时区，UTC−3，比深圳慢11小时。目前全年不切换夏令时。"
        case "美国纽约时间": return "EDT = Eastern Daylight Time，美国东部夏令时间，UTC−4，比深圳慢12小时。\n\nEST = Eastern Standard Time，美国东部标准时间，UTC−5，比深圳慢13小时。纽约这一项随当地制度自动切换。\n\n" + common
        case "新加坡时间": return "SGT = Singapore Time，新加坡标准时间。使用 Asia/Singapore 时区，全年不切换夏令时。"
        case "日本东京时间": return "JST = Japan Standard Time，日本标准时间。东京使用此时区，全年不切换夏令时。"
        case "英国伦敦时间": return "BST = British Summer Time，英国夏令时间。GMT = Greenwich Mean Time，格林尼治标准时间。此项按伦敦当地时间自动切换。"
        case "澳大利亚悉尼时间": return "AEDT = Australian Eastern Daylight Time，澳大利亚东部夏令时间。AEST = Australian Eastern Standard Time，澳大利亚东部标准时间。澳大利亚有多个时区，这里显示悉尼，随当地夏令时自动切换。"
        case "新西兰奥克兰时间": return "NZDT = New Zealand Daylight Time，新西兰夏令时间。NZST = New Zealand Standard Time，新西兰标准时间。这里显示奥克兰，随当地夏令时自动切换。"
        case "德国柏林时间": return "柏林使用中欧时间 CET（UTC+1）和中欧夏令时间 CEST（UTC+2），按欧洲当地规则切换。假日采用柏林州日历。"
        case "印度新德里时间": return "IST 为印度标准时间，UTC+5:30，全年比深圳慢2小时30分钟。假日采用德里日历。"
        case "墨西哥城时间": return "墨西哥城使用中部标准时间 CST，自2022年末起全年 UTC−6。墨西哥部分边境地区另有规定。"
        case "土耳其伊斯坦布尔时间": return "土耳其时间 TRT 全年为 UTC+3。这里采用土耳其全国整日公共假日。"
        case "印尼雅加达时间": return "雅加达使用印尼西部时间 WIB，全年 UTC+7。印尼还有中部与东部时区。仅列全国公共假日。"
        case "太平洋标准时间": return "固定 PST 全年 UTC−8，比深圳慢16小时。加州使用夏令时间时，这张卡慢一小时，假日按卡上日期切换。可在右上角城市选择器中勾选跟随加州夏令时。\n\n" + common
        case "太平洋时间": return "美国太平洋时间按加州当地规则自动切换。PST 为标准时间，UTC−8，比深圳慢16小时。PDT 为夏令时间，UTC−7，比深圳慢15小时。\n\n" + common
        default: return title + "使用 " + zone.identifier + "，按系统时区规则自动更新。"
        }
    }
}
let pacificModeKey = "pacificFollowsCalifornia"
func pacificLocation(automatic: Bool) -> ClockLocation {
    ClockLocation(title: automatic ? "太平洋时间" : "太平洋标准时间",
                  zone: automatic ? TimeZone(identifier:"America/Los_Angeles")! : TimeZone(secondsFromGMT:-28800)!,
                  latitude:37.7749,longitude:-122.4194)
}
// The single app controller owns the active mode. Keep index 4 and the original pacific key.
var locations = [
    ClockLocation(title: "深圳时间", zone: chinaZone, latitude: 22.5431, longitude: 114.0579),
    ClockLocation(title: "巴西圣保罗时间", zone: brazilZone, latitude: -23.5505, longitude: -46.6333),
    ClockLocation(title: "日本东京时间", zone: TimeZone(identifier: "Asia/Tokyo")!, latitude: 35.6762, longitude: 139.6503),
    ClockLocation(title: "美国纽约时间", zone: TimeZone(identifier: "America/New_York")!, latitude: 40.7128, longitude: -74.0060),
    pacificLocation(automatic:false),
    ClockLocation(title: "英国伦敦时间", zone: TimeZone(identifier: "Europe/London")!, latitude: 51.5074, longitude: -0.1278),
    ClockLocation(title: "澳大利亚悉尼时间", zone: TimeZone(identifier: "Australia/Sydney")!, latitude: -33.8688, longitude: 151.2093),
    ClockLocation(title: "新西兰奥克兰时间", zone: TimeZone(identifier: "Pacific/Auckland")!, latitude: -36.8485, longitude: 174.7633),
    ClockLocation(title: "新加坡时间", zone: TimeZone(identifier: "Asia/Singapore")!, latitude: 1.3521, longitude: 103.8198),
    ClockLocation(title:"德国柏林时间", zone:TimeZone(identifier:"Europe/Berlin")!, latitude:52.5200, longitude:13.4050),
    ClockLocation(title:"印度新德里时间", zone:TimeZone(identifier:"Asia/Kolkata")!, latitude:28.6139, longitude:77.2090),
    ClockLocation(title:"墨西哥城时间", zone:TimeZone(identifier:"America/Mexico_City")!, latitude:19.4326, longitude:-99.1332),
    ClockLocation(title:"土耳其伊斯坦布尔时间", zone:TimeZone(identifier:"Europe/Istanbul")!, latitude:41.0082, longitude:28.9784),
    ClockLocation(title:"印尼雅加达时间", zone:TimeZone(identifier:"Asia/Jakarta")!, latitude:-6.2088, longitude:106.8456),
] + clockCities.dropFirst(legacyKeys.count).map {
    ClockLocation(title:$0.label + "时间", zone:TimeZone(identifier:$0.zone)!, latitude:$0.lat, longitude:$0.lon)
}
let defaultClockLocations: Set<Int> = [0, 1, 3, 4, 6, 7]
let clockLocationSettingsKey = "visibleClockLocations"

func savedClockLocations(in settings: UserDefaults) -> Set<Int> {
    let keys = Set(settings.stringArray(forKey: clockLocationSettingsKey) ?? [])
    let selected = Set(photoRegionKeys.indices.filter { keys.contains(photoRegionKeys[$0]) })
    return selected.isEmpty ? defaultClockLocations : selected
}

func clockHeight(for count: Int) -> CGFloat { CGFloat(count * 100 + 20) }

// Keep the user's preferred width per card. Read down each column before moving right.
struct ClockGrid {
    let columns: Int
    let rows: Int
    let count: Int
    var width: CGFloat { CGFloat(columns) * 340 }
    let rowPitch: CGFloat = W.compact ? 88 : 100
    var height: CGFloat { CGFloat(rows) * rowPitch + 20 }
    private var fullColumns:Int { count-(rows-1)*columns }
    func column(_ slot:Int)->Int {
        let end=fullColumns*rows
        return slot<end ? slot/rows:fullColumns+(slot-end)/max(1,rows-1)
    }
    func row(_ slot:Int)->Int {slot<fullColumns*rows ? slot%rows:(slot-fullColumns*rows)%max(1,rows-1)}
    func heightInRows(_ slot:Int)->Int {column(slot)<fullColumns ? rows:max(1,rows-1)}
    init(count:Int, columns:Int) {
        self.count = count
        self.columns = columns
        rows = max(1,(count + columns - 1) / columns)
    }
    func size(preferred:CGFloat, screen:NSRect) -> NSSize {
        let scale = min(max(220, min(520,preferred)) / 340, screen.width / width, max(0.84,screen.height / height))
        return NSSize(width:min(screen.width,max(288,width * scale)),height:min(screen.height,max(288,height * scale)))
    }
    // Fit the largest undistorted text that will fit the requested panel.
    // If necessary, keep a readable card width and scroll vertically.
    static func free(count:Int, size:NSSize) -> ClockGrid {
        let limit = max(1, min(count, Int(size.width / 232)))
        let choices = (1...limit).map { ClockGrid(count:count,columns:$0) }
        return choices.max { a,b in
            min(size.width/a.width, size.height/a.height) < min(size.width/b.width, size.height/b.height)
        }!
    }
    static func fitted(count:Int,screen:NSRect) -> ClockGrid {
        let single = ClockGrid(count:count,columns:1)
        if count >= 20 { return ClockGrid(count:count,columns:max(1,min((count+5)/6,Int(screen.width/260)))) }
        if count <= 7 && single.height * 0.80 <= screen.height { return single }
        return free(count:count,size:screen.size)
    }
}

// One uniform user-space scale for text, artwork and all hit targets. The
// remaining space expands the photo crop, never the glyph aspect ratio.
struct ClockCanvas {
    let grid: ClockGrid
    let size: NSSize
    let scale: CGFloat
    let scroll: CGFloat
    let arrangement:ClockArrangement?
    var strideX: CGFloat { size.width / CGFloat(grid.columns) }
    private func pitch(_ slot:Int) -> CGFloat {
        let remaining=grid.heightInRows(slot)
        let rows=overflow > 0 ? grid.rows : max(1,min(remaining,grid.rows))
        return max(grid.rowPitch,(size.height-20)/CGFloat(rows))
    }
    var overflow: CGFloat { arrangement?.overflow ?? (grid.height-size.height > 0.01 ? grid.height-size.height : 0) }
    init(grid:ClockGrid, frame:NSSize, free:Bool, scroll:CGFloat,style:ClockStyle = .classic) {
        self.grid=grid
        let w=max(1,frame.width), h=max(1,frame.height)
        if style != .classic {
            let plan=ClockArrangement(style,frame,grid.count,compact:grid.rowPitch<100)
            arrangement=plan;scale=1;size=frame;self.scroll=min(max(0,scroll),plan.overflow)
            return
        }
        arrangement=nil
        scale = free ? min(1.65,max(0.84,min(w/grid.width,h/grid.height))) : max(0.84,w/grid.width)
        size = free || w/grid.width<0.84 || abs(h/scale-grid.height)>2 ? NSSize(width:w/scale,height:h/scale) : NSSize(width:grid.width,height:grid.height)
        self.scroll=min(max(0,scroll),max(0,grid.height-size.height))
    }
    func offset(_ slot:Int) -> NSPoint {
        if let arrangement {return arrangement.frame(slot,scroll).origin}
        let row=CGFloat(grid.row(slot)), strideY=pitch(slot)
        let center=grid.rowPitch<100 ? CGFloat(44) : CGFloat(47)
        return NSPoint(x:CGFloat(grid.column(slot))*strideX,
                       y:size.height-clockHeight(for:grid.rows)+row*(100-strideY)+scroll+center+3-strideY/2)
    }
    func card(top:CGFloat,slot:Int) -> NSRect {
        if let arrangement {return NSRect(origin:.zero,size:arrangement.frame(slot,scroll).size)}
        let strideY=pitch(slot)
        let center=grid.rowPitch<100 ? CGFloat(44) : CGFloat(47)
        return NSRect(x:8,y:top-center-(strideY-6)/2,width:strideX-16,height:strideY-6)
    }
    func panelCard(_ slot:Int) -> CGRect {
        let d=offset(slot)
        return card(top:clockHeight(for:grid.rows)-10-CGFloat(grid.row(slot)*100),slot:slot)
            .offsetBy(dx:d.x,dy:d.y)
    }
    func target(_ rect:NSRect, slot:Int) -> NSRect {
        let d=offset(slot)
        let clipped=rect.offsetBy(dx:d.x,dy:d.y).intersection(NSRect(origin:.zero,size:size))
        guard !clipped.isNull else { return .zero }
        return NSRect(x:clipped.minX*scale,y:clipped.minY*scale,width:clipped.width*scale,height:clipped.height*scale)
    }
}

func orderedLocationIndices(_ selected: Set<Int>, at date: Date) -> [Int] {
    selected.filter { locations.indices.contains($0) }.sorted { a, b in
        let left = locations[a].zone.secondsFromGMT(for: date)
        let right = locations[b].zone.secondsFromGMT(for: date)
        // At the same instant, the offsets order full local timestamps, including the date.
        return left == right ? a < b : left < right
    }
}

struct ClockHoliday: Codable {
    let name: String
    let kind: String
    let estimated: Bool
    let sourceName: String
    let bank: String?
    var bankNote: String? {
        switch bank {
        case "银行提前关门": return "巴西银行联合会公布的当地柜台营业时间为 09:00–11:00。"
        case "银行时段待定": return "当天可能调整柜台营业时间，具体时段以当年银行公告为准。"
        case "银行休业": return "巴西银行网点不对外营业，Pix 仍可使用。"
        case "网点安排待核": return "当地放假，银行网点可能暂停营业，以当地公告为准。"
        case "预计银行休业": return "按巴西银行日历规则预计网点休业，以当年公告为准。"
        case "银行特殊营业": return "狂欢节后，巴西银行网点通常延后开门，具体时段以网点公告为准。"
        case "联储休业": return "美国联邦储备银行休业，商业银行各网点以自身公告为准。"
        case "联储照常营业": return "联邦机关补休，联邦储备银行照常营业。"
        case "英国银行假日": return "英格兰银行假日，具体营业安排以网点为准。"
        default: return nil
        }
    }
    var label: String { (estimated ? "预计·" : "") + name }
    var detail: String { label + " · " + kind + (bank.map { " · " + $0 } ?? "") }
    static let stories:[String:String] = {
        guard let url=Bundle.main.url(forResource:"holiday-stories-zh",withExtension:"json"),let data=try? Data(contentsOf:url) else {return [:]}
        return (try? JSONDecoder().decode([String:String].self,from:data)) ?? [:]
    }()
    func story(for index:Int)->String {
        let base=name.replacingOccurrences(of:"（补休）",with:"")
        let city = photoRegionKeys[index]
        var story = Self.stories[base] ?? "当地日历原名为 " + sourceName + "。"
        if base=="独立日" {
            switch city {
            case "brazil","rio","brasilia": story="巴西在9月7日纪念1822年独立。"
            case "delhi","mumbai": story="印度在8月15日纪念1947年独立。"
            case "mexico": story="墨西哥在9月16日纪念1810年独立运动的开端。"
            case "jakarta": story="印尼在8月17日纪念1945年宣布独立。"
            case "newyork","pacific","losangeles","chicago": story="美国在7月4日纪念1776年通过《独立宣言》。"
            default: break
            }
        }
        if base=="共和国日" {
            if ["delhi","mumbai"].contains(city) { story="印度纪念1950年1月26日宪法生效。" }
            if city=="istanbul" { story="土耳其纪念1923年10月29日共和国成立。" }
        }
        if base=="宪法纪念日" && city=="mexico" {story="墨西哥在二月第一个星期一纪念1917年宪法颁布。"}
        if base=="国庆节" {
            if city=="singapore" { story="新加坡8月9日的国庆节，纪念1965年独立，常有庆典和烟花活动。" }
            if ["shenzhen","beijing","shanghai","hongkong"].contains(city) { story="中国10月1日的国庆节，纪念中华人民共和国成立。" }
        }
        if let note = bankNote { story = note + "\n" + story }
        if name.contains("（补休）") {story += "\n这一天为相应节日的补休日。"}
        if estimated {story += "\n日期为预计，请以当地正式公告为准。"}
        return story
    }
}
struct HolidayCatalog: Decodable {
    let startYear: Int
    let endYear: Int
    let regions: [String:[String:[ClockHoliday]]]
    static let shared: HolidayCatalog? = {
        guard let url=Bundle.main.url(forResource:"holidays-zh",withExtension:"json"),
              let data=try? Data(contentsOf:url) else {return nil}
        return try? JSONDecoder().decode(HolidayCatalog.self,from:data)
    }()
    struct Notice {
        let key: String
        var day: String { String(key.suffix(5)).replacingOccurrences(of:"-",with:"/") }
        let events: [ClockHoliday]
        var title: String {
            let first = events[0]
            let extra = events.count > 1 ? " +\(events.count-1)" : ""
            var name = first.label
            if name.count > 10 { name = name.replacingOccurrences(of:"（补休）",with:"·补") }
            // Keep the full event and banking status available in the popover.
            if let bank = first.bank, bank.hasPrefix("银行") || bank=="预计银行休业" {
                let short = bank == "银行特殊营业" ? "银行晚开门" : bank
                let limit = extra.isEmpty ? 11 : 9
                if name.count + short.count > limit {
                    name = ["阿帕雷西达圣母节":"圣母节", "巴西利亚建城日":"建城日",
                            "蒂拉登特斯纪念日":"蒂拉登特斯日"][name] ?? name
                }
                if name.count + short.count <= limit { name += " · " + short }
            }
            return day + "  " + name + extra
        }
    }
    static let dates = shared?.regions.mapValues { $0.keys.sorted() } ?? [:]
    static func notice(for index:Int, at date:Date) -> Notice? {
        let local = formatter("yyyy-MM-dd",zone:locations[index].zone).string(from:date)
        let region = photoRegionKeys[index]
        guard let catalog = shared, let year = Int(local.prefix(4)), (catalog.startYear...catalog.endYear).contains(year),
              let key = dates[region]?.first(where: { $0 >= local }),
              let events = catalog.regions[region]?[key], !events.isEmpty else { return nil }
        return Notice(key:key,events:events)
    }
    static func events(for index:Int,at date:Date) -> [ClockHoliday] {
        let key=formatter("yyyy-MM-dd",zone:locations[index].zone).string(from:date)
        return shared?.regions[photoRegionKeys[index]]?[key] ?? []
    }
}
func holidayLabelFrame(for index:Int,row:Int,height:CGFloat,at date:Date)->NSRect {
    let width=(W.time(index,date,W.lang(index)) as NSString).size(withAttributes:[.font:NSFont.monospacedDigitSystemFont(ofSize:W.option("world.12",index) ? 20 : 25,weight:.medium)]).width
    let top=height-10-CGFloat(row*100)
    let x=24+ceil(width)+8
    return NSRect(x:x,y:top-67,width:max(44,306-x),height:23)
}
func holidayInfoView(events:[ClockHoliday],index:Int, headingText:String = "节日小故事")->NSView {
    let l=W.lang(index)
    let fullText=events.map { W.detail($0,l) + "\n" + W.story($0,index,l) }.joined(separator:"\n\n")
    let font=NSFont.systemFont(ofSize:13)
    let height=(fullText as NSString).boundingRect(with:NSSize(width:288,height:10000),options:[.usesLineFragmentOrigin,.usesFontLeading],attributes:[.font:font]).height
    let content=NSView(frame:NSRect(x:0,y:0,width:320,height:max(145,ceil(height)+83)))
    let heading=NSTextField(labelWithString:headingText)
    heading.font = .systemFont(ofSize:15,weight:.semibold)
    heading.frame=NSRect(x:16,y:content.bounds.height-38,width:288,height:23)
    let body=NSTextField(wrappingLabelWithString:fullText);body.font=font;body.isSelectable=true
    body.frame=NSRect(x:16,y:16,width:288,height:content.bounds.height-64)
    content.addSubview(heading);content.addSubview(body)
    return content
}
func drawLandmark(_ index: Int, in rect: NSRect, color: NSColor) {
    NSGraphicsContext.saveGraphicsState()
    let transform = NSAffineTransform()
    transform.translateX(by:rect.minX,yBy:rect.minY)
    transform.scaleX(by:rect.width/120,yBy:rect.height/90)
    transform.concat()
    color.setFill(); color.setStroke()
    func box(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat) { NSBezierPath(rect: NSRect(x:x,y:y,width:w,height:h)).fill() }
    func polygon(_ points: [(CGFloat,CGFloat)]) {
        let p=NSBezierPath(); for (i,q) in points.enumerated() { if i==0 {p.move(to:NSPoint(x:q.0,y:q.1))} else {p.line(to:NSPoint(x:q.0,y:q.1))} }; p.close();p.fill()
    }
    func line(_ points: [(CGFloat,CGFloat)], width: CGFloat=2) {
        let p=NSBezierPath();for (i,q) in points.enumerated() {if i==0 {p.move(to:NSPoint(x:q.0,y:q.1))}else{p.line(to:NSPoint(x:q.0,y:q.1))}};p.lineWidth=width;p.lineCapStyle = .round;p.stroke()
    }
    func ellipse(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat) { NSBezierPath(ovalIn:NSRect(x:x,y:y,width:w,height:h)).fill() }
    switch index {
    case 0: // Shenzhen — Ping An Finance Centre and Futian skyline.
        box(8,4,17,27);box(29,4,19,39);box(88,4,16,32);box(107,4,10,24)
        polygon([(50,4),(53,58),(57,74),(63,88),(69,74),(73,58),(76,4)])
        for y:CGFloat in [11,20,29,38,47,56,65] {
            line([(60,y),(66,y)],width:0.9)
        }
    case 1: // Brazil — Christ the Redeemer, a national visual symbol.
        polygon([(12,2),(25,10),(43,20),(59,27),(76,20),(98,8),(112,2)])
        box(51,23,18,7)
        polygon([(50,30),(70,30),(66,58),(54,58)])
        polygon([(20,65),(22,72),(56,67),(64,67),(99,72),(102,65),(67,58),(53,58)])
        box(55,65,10,8);ellipse(54,72,12,13)
        line([(54,35),(60,54),(66,35)],width:1.3)
    case 2: // New York — Empire State Building and skyline.
        box(9,4,18,29);box(31,4,17,42);box(89,4,19,35)
        box(54,4,27,49);box(58,53,19,12);box(62,65,11,9);box(66,74,3,12)
        line([(67.5,84),(67.5,90)],width:1.3)
        for y:CGFloat in [11,19,27,35,43] {for x:CGFloat in [59,67,75] {box(x,y,2,3)}}
    case 3: // Pacific standard time — Golden Gate Bridge, a geographic symbol only.
        box(25,4,5,66);box(86,4,5,66)
        box(23,63,9,4);box(84,63,9,4)
        line([(1,23),(118,23)],width:4)
        let cable=NSBezierPath();cable.move(to:NSPoint(x:0,y:30));cable.curve(to:NSPoint(x:27,y:66),controlPoint1:NSPoint(x:10,y:36),controlPoint2:NSPoint(x:17,y:57));cable.curve(to:NSPoint(x:88,y:66),controlPoint1:NSPoint(x:46,y:29),controlPoint2:NSPoint(x:69,y:29));cable.curve(to:NSPoint(x:120,y:30),controlPoint1:NSPoint(x:100,y:48),controlPoint2:NSPoint(x:108,y:38));cable.lineWidth=2;cable.stroke()
        for x:CGFloat in [8,18,38,49,60,71,80,101,111] {let y:CGFloat = x>30 && x<85 ? 39+abs(x-58)*0.7 : 42;line([(x,25),(x,y)],width:1)}
        for y:CGFloat in [8,14] {line([(6,y),(115,y)],width:0.8)}
    case 4: // London — Elizabeth Tower / Big Ben.
        box(10,4,46,20);for x:CGFloat in [13,24,35,46] {box(x,24,6,8)}
        box(65,4,25,54);box(62,56,31,5);box(66,61,23,8)
        polygon([(65,69),(77.5,86),(90,69)])
        line([(77.5,84),(77.5,90)],width:1)
        color.withAlphaComponent(0.8).setStroke()
        let face=NSBezierPath(ovalIn:NSRect(x:69,y:40,width:17,height:17));face.lineWidth=1.7;face.stroke();line([(77.5,53),(77.5,48.5),(83,46)],width:1.6)
        for x:CGFloat in [69,76,83] {line([(x,8),(x,33)],width:1)}
    case 5: // Sydney — Opera House shells.
        box(13,7,101,6)
        let shells:[[(CGFloat,CGFloat)]] = [[(18,15),(28,54),(52,15)],[(34,15),(45,77),(75,15)],[(53,15),(75,68),(93,15)],[(76,15),(103,47),(110,15)]]
        for points in shells {
            let left=points[0], tip=points[1], right=points[2]
            let sail=NSBezierPath();sail.move(to:NSPoint(x:left.0,y:left.1))
            sail.curve(to:NSPoint(x:tip.0,y:tip.1),controlPoint1:NSPoint(x:left.0-1,y:tip.1*0.58),controlPoint2:NSPoint(x:tip.0-4,y:tip.1-7))
            sail.curve(to:NSPoint(x:right.0,y:right.1),controlPoint1:NSPoint(x:right.0-13,y:tip.1*0.73),controlPoint2:NSPoint(x:right.0-3,y:27))
            sail.close();sail.fill()
        }
        for y:CGFloat in [1,4] {line([(5,y),(118,y)],width:0.8)}
    case 7: // Tokyo — Tokyo Tower.
        polygon([(32,3),(44,3),(59,64),(61,64),(77,3),(89,3),(65,69),(63,82),(57,82),(55,69)])
        line([(60,80),(60,90)],width:1.2)
        line([(39,24),(81,24)],width:3);line([(47,47),(73,47)],width:3)
        line([(42,9),(74,47),(50,47),(76,9)],width:1.3)
        box(51,59,18,5)
    case 8: // Singapore — Marina Bay Sands.
        for x:CGFloat in [25,49,73] { box(x,5,13,50) }
        let deck=NSBezierPath(roundedRect:NSRect(x:17,y:54,width:81,height:8),xRadius:4,yRadius:4);deck.fill()
        line([(2,2),(115,2)],width:2)
    default: // Auckland — Sky Tower.
        box(57,3,5,49);polygon([(53,3),(66,3),(61,50),(58,50)])
        ellipse(45,49,30,7);box(49,55,22,6);ellipse(46,60,28,5)
        polygon([(54,65),(66,65),(61,76),(59,76)])
        line([(60,73),(60,90)],width:1.6)
        box(12,3,14,23);box(29,3,17,32);box(76,3,17,29);box(97,3,14,17)
    }
    NSGraphicsContext.restoreGraphicsState()
}

func clockPhotoCrop(size: NSSize, destination: NSRect) -> NSRect {
    let scale=max(destination.width/size.width,destination.height/size.height)
    let width=destination.width/scale, height=destination.height/scale
    // Top-biased crop preserves tower tips; aspect-fill removes blank side bands.
    return NSRect(x:(size.width-width)*0.69,y:max(0,(size.height-height)*(destination.width/destination.height>4 ? 0.66:0.90)),width:width,height:height)
}
// Both Pacific modes use San Francisco for the weather and solar phase.
func clockWeatherURL(_ indices:[Int]) -> URL {
    var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
    components.queryItems = [
        URLQueryItem(name: "latitude", value: indices.map { String(locations[$0].latitude) }.joined(separator: ",")),
        URLQueryItem(name: "longitude", value: indices.map { String(locations[$0].longitude) }.joined(separator: ",")),
        URLQueryItem(name: "current", value: "temperature_2m,weather_code,is_day,wind_speed_10m,wind_direction_10m,wind_gusts_10m,precipitation,cloud_cover,visibility,snowfall"),
        URLQueryItem(name: "timeformat", value: "unixtime"),
        URLQueryItem(name: "temperature_unit", value: "celsius"),
        URLQueryItem(name: "timezone", value: "auto"),
    ]
    return components.url!
}
func decodeWeather(_ payload:Any, batch:[Int]) -> [Int:WeatherReading] {
    let rows = (payload as? [[String:Any]]) ?? ((payload as? [String:Any]).map { [$0] } ?? [])
    guard rows.count == batch.count else { return [:] }
    var values:[Int:WeatherReading] = [:]
    for (valuesOffset,(index,row)) in zip(batch,rows).enumerated() {
        if let id=row["location_id"] as? Int,id != valuesOffset {continue}
        if let lat=row["latitude"] as? Double,let lon=row["longitude"] as? Double,
           abs(lat-locations[index].latitude)>0.6 || abs(lon-locations[index].longitude)>0.6 {continue}
        if let c=row["current"] as? [String:Any],let t=c["temperature_2m"] as? Double,let code=c["weather_code"] as? Int,let day=c["is_day"] as? Int {
            values[index]=WeatherReading(temperature:t,code:code,isDay:day,fetched:Date(),windKmh:c["wind_speed_10m"] as? Double,
                windFrom:c["wind_direction_10m"] as? Double,gustKmh:c["wind_gusts_10m"] as? Double,
                rainMM:c["precipitation"] as? Double,intervalSeconds:c["interval"] as? Int,
                observed:(c["time"] as? Double).map{Date(timeIntervalSince1970:$0)},
                cloudPercent:c["cloud_cover"] as? Double,visibilityM:c["visibility"] as? Double,snowCM:c["snowfall"] as? Double)
        }
    }
    return values
}

struct WeatherReading: Codable {
    let temperature: Double
    let code: Int
    let isDay: Int
    let fetched: Date
    var windKmh:Double? = nil
    var windFrom:Double?,gustKmh:Double?,rainMM:Double?
    var intervalSeconds:Int?,observed:Date?
    var cloudPercent:Double?,visibilityM:Double?,snowCM:Double?
    var symbol: String {
        if (0...3).contains(code),hazardous {return "wind"}
        switch code {
        case 0: return isDay == 1 ? "sun.max.fill" : "moon.stars.fill"
        case 1,2: return isDay == 1 ? "cloud.sun.fill" : "cloud.moon.fill"
        case 3: return "cloud.fill"
        case 45,48: return "cloud.fog.fill"
        case 51...67,80...82: return "cloud.rain.fill"
        case 71...77,85,86: return "cloud.snow.fill"
        case 95,96,97,99: return hourly(rainMM)==0 ? "cloud.bolt.fill":"cloud.bolt.rain.fill"
        case 98: return "questionmark.circle"
        default: return "cloud.fill"
        }
    }
}
final class ResizeHandle: NSView {
    override var mouseDownCanMoveWindow: Bool { false }
    override func acceptsFirstMouse(for event:NSEvent?) -> Bool { true }
    weak var controller: ClockController?
    override func resetCursorRects() {
        if #available(macOS 15, *) {addCursorRect(bounds,cursor:.frameResize(position:.bottomRight,directions:.all))}
        else {addCursorRect(bounds,cursor:.crosshair)}
    }
    override func draw(_ rect:NSRect) {
        let light=controller?.clock?.design.style == .split && !ClockGlass.dark
        (light ? NSColor.black:NSColor.white).withAlphaComponent(0.52).setStroke()
        for i in [5.0,10.0,15.0] {
            let p=NSBezierPath();p.move(to:NSPoint(x:bounds.width-i,y:3));p.line(to:NSPoint(x:bounds.width-3,y:i));p.lineWidth=1.3;p.stroke()
        }
    }
    private var drag: (point:NSPoint, frame:NSRect)?
    override func mouseDown(with event:NSEvent) {
        guard let window else {return}
        drag=(window.convertPoint(toScreen:event.locationInWindow),window.frame)
    }
    override func mouseDragged(with event:NSEvent) {
        guard let window, let drag, let controller else {return}
        let point=window.convertPoint(toScreen:event.locationInWindow)
        let size=NSSize(width:drag.frame.width+point.x-drag.point.x,
                        height:drag.frame.height+drag.point.y-point.y)
        if !controller.clock.draggingSize { controller.beginResize() }
        controller.clock.draggingSize=true
        controller.resizeFreely(to:size,anchor:drag.frame,save:false)
    }
    override func mouseUp(with event:NSEvent) {
        defer {drag=nil}
        guard let window, let controller, controller.clock.draggingSize else {return}
        controller.clock.draggingSize=false
        controller.dragAnchor=nil
        controller.savePanelSize(window.frame.size)
        controller.layoutContent()
    }
}
final class ClockView: NSView {
    // The artwork is SDR. Render once at the actual backing resolution instead
    // of replaying every gradient into an extended-range window display list.
    override var wantsUpdateLayer:Bool {true}
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        wantsLayer=true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
    }
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        tiles.removeAll();weatherIcons.removeAll();needsDisplay=true
    }
    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        tiles.removeAll();needsDisplay=true
    }
    override func updateLayer() {
        guard let layer,frame.width>0,frame.height>0,bounds.width>0,bounds.height>0 else{return}
        #if !BASIC
        if layer.contents != nil,controller?.motion?.defersDrawing == true {return}
        #endif
        let k=window?.backingScaleFactor ?? 2
        let w=Int(ceil(frame.width*k)),h=Int(ceil(frame.height*k))
        guard let cg=CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else{return}
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current=NSGraphicsContext(cgContext:cg,flipped:false)
        cg.scaleBy(x:CGFloat(w)/bounds.width,y:CGFloat(h)/bounds.height)
        draw(bounds)
        NSGraphicsContext.restoreGraphicsState()
        // A static minute update is a direct image replacement, not a transition.
        #if !BASIC
        let suppress=controller?.motionMode == "static"
        #else
        let suppress=true
        #endif
        if suppress {CATransaction.begin();CATransaction.setDisableActions(true)}
        layer.contentsScale=k
        layer.contents=cg.makeImage()
        if suppress {CATransaction.commit()}
    }

    weak var controller: ClockController?
    var selectedLocations = defaultClockLocations { didSet {sortedCities=nil} }
    var columns = 1
    var grid: ClockGrid { ClockGrid(count:selectedLocations.count,columns:columns) }
    // Keep the original baseline coordinate system for text and holiday labels.
    var layoutHeight: CGFloat { clockHeight(for:grid.rows) }
    var freeLayout=false, draggingSize=false
    var scrollPosition: CGFloat=0
    var design=ClockDesign()
    var canvas:ClockCanvas { ClockCanvas(grid:grid,frame:frame.size,free:freeLayout,scroll:scrollPosition,style:design.style) }

    var faces=[Int:FaceText]() {didSet {if faces.isEmpty {tiles.removeAll()}}}
    var thumbnails=[String:NSImage](), weatherIcons=[String:NSImage]()
    private var tiles=[Int:(CGSize,CGFloat,Bool,CGImage)]()
    func discardRasters(keepPhotos:Bool=false) {
        if !keepPhotos {photoCache.removeAll()}
        tiles.removeAll();thumbnails.removeAll();weatherIcons.removeAll()
    }
    private var sortedCities:[Int]?
    var aliases: [String:String] = [:] {didSet {faces.removeAll()}}
    var manual = false
    var manualOrder: [Int] = []
    var orderedLocations:[Int] {
        if manual {return manualOrder}
        if let sortedCities {return sortedCities}
        let order=orderedLocationIndices(selectedLocations,at:now)
        sortedCities=order;return order
    }
    var confirmedWeather=[Int:Date]() {didSet {faces.removeAll()}}
    var warning:ShenzhenWarning? {didSet {faces.removeAll()}}
    var weather: [Int:WeatherReading] = [:] {didSet {faces.removeAll()}}
    var now = Date() {didSet {faces.removeAll();sortedCities=nil;parts.removeAll();slots.removeAll()}}
    #if WIDGET_CHECKS
    var filmFrame=false
    #endif
    var desktopActive = true
    var photoStyle = false {didSet {tiles.removeAll()}}
    private var parts=[Int:ClockDayPart]()
    private var slots=[Int:ClockSlot]()
    var previewSlot: ClockSlot? { didSet {tiles.removeAll();prunePhotos()} }
    var previewPart: ClockDayPart? {
        get { previewSlot?.artwork }
        set { previewSlot=newValue.flatMap { ClockSlot(rawValue:$0.rawValue) } }
    }
    func photoSlot(for index:Int) -> ClockSlot? {
        guard ClockSlot.cities.contains(photoRegionKeys[index]) else {return nil}
        if let slot=previewSlot ?? slots[index] {return slot}
        let place=locations[index]
        let slot=ClockSlot.at(now,latitude:place.latitude,longitude:place.longitude)
        slots[index]=slot
        return slot
    }
    // Keep the original asset key for crops, animation, tower and cache pruning.
    private var photoLighting = [String:Int](), seasonVerified = [String:Bool]()
    var photoCache: [String:NSImage] = [:]
    private var cachedPhotoRasterWidth = 0
    // Cache only the pixels that the card can display. Quantization avoids
    // rebuilding the visible photos for every point while resizing the widget.
    var photoRasterWidth: Int {
        if draggingSize && cachedPhotoRasterWidth > 0 {return cachedPhotoRasterWidth}
        let scale = window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
        let width = bounds.width > 0 ? (bounds.width/CGFloat(columns)-16) * frame.width / bounds.width : 324
        let target:CGFloat
        if let plan=canvas.arrangement,plan.count>0 {
            let item=plan.frame(0,0)
            let image=canvas.kind(0).photo(item)
            // Even a narrow portrait may sample the entire height of a panorama.
            // Include the wider partial last row and the maximum camera travel.
            let last=plan.frame(plan.count-1,0)
            let tail=canvas.kind(plan.count-1).photo(last)
            target=max(image.width,tail.width,3.08*max(image.height,tail.height))
        } else {target=width}
        let pixels = target * scale
        guard pixels.isFinite, pixels > 0 else { return 1024 }
        return min(4096, max(64, Int(ceil(pixels / 64)) * 64))
    }
    func reconcilePhotoRaster() {
        let width = photoRasterWidth
        guard width != cachedPhotoRasterWidth else { return }
        photoCache.removeAll();tiles.removeAll()
        cachedPhotoRasterWidth = width
    }
    func prunePhotos() {
        reconcilePhotoRaster()
        let keys = photoStyle ? Set(selectedLocations.map { photoKey(for:$0) }) : Set<String>()
        photoCache = photoCache.filter { keys.contains($0.key) }

    }
    func photoDayPart(for index: Int) -> ClockDayPart {
        if let p=photoSlot(for:index)?.artwork ?? previewPart ?? parts[index] {return p}
        let p=locations[index].dayPart(at:now);parts[index]=p;return p
    }
    func skyAnchor(for index:Int) -> CGPoint? {
        let city=photoRegionKeys[index]
        // Both morning variants share the sunrise composition. Do not put
        // a second sun above an existing disc or its reflection.
        if photoSlot(for:index) == .morning && clockSkyPositions[.dawn]?[city] == nil {return nil}
        return clockSkyPositions[photoDayPart(for:index)]?[city]
    }
    func sceneKey(for index:Int)->String {
        let geometry=photoSlot(for:index)?.geometry ?? ClockPhotoPart(photoDayPart(for:index)).rawValue
        return photoRegionKeys[index]+"-"+geometry
    }
    func photoKey(for index: Int) -> String {
        if let slot=photoSlot(for:index) {return photoRegionKeys[index]+"-"+slot.rawValue}
        let part = ClockPhotoPart(photoDayPart(for:index))
        let prefix = photoRegionKeys[index] + "-"
        let key = prefix + part.rawValue
        #if BASIC
        // World photos can have different viewpoints. Keep one raster per card.
        if (part == .morning || part == .dusk) && photoAssets[key] == nil { return prefix + "day" }
        #endif
        return key
    }
    let photoAssets: [String:URL] = {
        guard let root=Bundle.main.resourceURL else { return [:] }
        var assets:[String:URL]=[:]
        for region in photoRegionKeys where ClockSlot.cities.contains(region) {
            for slot in ClockSlot.allCases {
                let key=region+"-"+slot.rawValue
                let url=root.appendingPathComponent("Photos/Eight/"+key+".jpg")
                if FileManager.default.fileExists(atPath:url.path) {assets[key]=url}
            }
        }
        for region in photoRegionKeys where !ClockSlot.cities.contains(region) { for part in ClockPhotoPart.allCases {
            let key=region+"-"+part.rawValue
            #if BASIC
            // Keep originals as a fallback; use reviewed solar-direction edits when available.
            let corrected=root.appendingPathComponent("Photos/SolarCorrected/"+key+".png")
            let original=root.appendingPathComponent("Photos/TimeOfDay/"+key+".png")
            let world=root.appendingPathComponent("Photos/World/"+key+".jpg")
            let high=root.appendingPathComponent("Photos/UHD/"+key+".jpg")
            assets[key] = [high,corrected,corrected.deletingPathExtension().appendingPathExtension("jpg"),original,original.deletingPathExtension().appendingPathExtension("jpg"),world].first { FileManager.default.fileExists(atPath:$0.path) }
            #else
            let url=root.appendingPathComponent("Photos/TimeOfDay/"+key+".jpg")
            if FileManager.default.fileExists(atPath:url.path) {assets[key]=url}
            #endif
        }}
        return assets
    }()
    // Copy the already-visible crop into its own bitmap. CGImage.cropping alone
    // can retain the full source allocation, so use a small independent context.
    func compactCardImage(_ source: CGImage, leadingCrop: CGFloat = 0, whole:Bool=false, bayLights:Bool=false, keepPixels:Bool=false) -> NSImage {
        let size=NSSize(width:source.width,height:source.height)
        // For a variable crop keep both vertical margins until drawing the card.
        let full = whole || freeLayout ? NSRect(origin:.zero,size:size) : clockPhotoCrop(size:size,destination:NSRect(x:0,y:0,width:324,height:94))
        let crop = NSRect(x: full.minX + full.width * leadingCrop, y: full.minY + full.height * leadingCrop / 2,
                          width: full.width * (1 - leadingCrop), height: full.height * (1 - leadingCrop))
        let pixelRect=CGRect(x:crop.minX,y:size.height-crop.maxY,width:crop.width,height:crop.height).integral
        guard let part=source.cropping(to:pixelRect) else {return NSImage(cgImage:source,size:size)}
        let width=keepPixels ? part.width:min(part.width,photoRasterWidth)
        let height=max(1,Int(ceil(Double(part.height)*Double(width)/Double(part.width))))
        func paint(_ context:CGContext) {
            context.interpolationQuality = .high
            context.draw(part,in:CGRect(x:0,y:0,width:width,height:height))
            #if !BASIC
            if bayLights {CityPlate.goldenGate(context)}
            #endif
        }
        #if !BASIC
        if controller?.motion?.allowed == true,let image=WindRaster.make(width,height,paint) {return image}
        #endif
        guard let context=CGContext(data:nil,width:width,height:height,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else {return NSImage(cgImage:source,size:size)}
        paint(context)
        guard let copied=context.makeImage() else {return NSImage(cgImage:source,size:size)}
        return NSImage(cgImage:copied,size:NSSize(width:copied.width,height:copied.height))
    }
    func twilightStrength(for index:Int) -> CGFloat {
        let phase = photoDayPart(for:index)
        let key=photoKey(for:index)
        guard (phase == .dawn || phase == .dusk),key.hasSuffix("-day") else { return 0 }
        if previewPart != nil { return 0.65 }
        let place = locations[index]
        guard let fraction = ClockDayPart.daylightFraction(now,latitude:place.latitude,longitude:place.longitude) else { return 0 }
        let t = CGFloat(max(0,min(1,1 - min(fraction,1-fraction)/0.12)))
        return t*t*(3-2*t)
    }
    func imageCrop(_ size:NSSize,card:NSRect,key:String)->NSRect {
        #if BASIC
        var crop=clockPhotoCrop(size:size,destination:card)
        let city=String(key.split(separator:"-").first ?? "")
        if design.style != .classic {
            let anchor=ClockView.subjects[city] ?? 0.69
            crop.origin.x=max(0,size.width-crop.width)*anchor
        }
        // Short panoramic rows still need a waterline and a treetop. Allow a
        // small mat beneath the time rather than cutting off the whole harbour.
        if ClockView.subjects[city] != nil {
            let exposure:CGFloat
            switch city {
            case "pacific": exposure=0.956
            case "shenzhen": exposure=0.940
            case "newyork": exposure=0.854
            case "brazil": exposure=0.863
            default: exposure=0.927
            }
            if crop.height<exposure*size.height {
                crop.size.height=size.height*exposure
                crop.size.width=crop.size.height*card.width/card.height
                crop.origin.x=size.width-crop.width
            }
        }
        // Distance from the top of the plate, in source pixels. Keep the
        // least sky necessary for each landmark, reserve the rest for water.
        let remaining=max(0,size.height-crop.height)
        let y:CGFloat
        switch city {
        case "newyork","brazil": y=0
        case "pacific": y=min(remaining*0.10,size.height*0.027)
        case "shenzhen": y=min(remaining*0.24,size.height*0.033)
        case "london": y=min(remaining*0.43,size.height*0.080)
        case "auckland": y=min(remaining*0.49,size.height*0.083)
        case "sydney": y=min(remaining*0.69,size.height*0.124)
        case "singapore": y=remaining*0.44
        default:return crop
        }
        crop.origin.y=remaining-y
        return crop
        #else
        let city=String(key.prefix { $0 != "-" })
        let slot=ClockSlot.cities.contains(city) ? ClockSlot(rawValue:String(key.dropFirst(city.count+1))) : nil
        let trim=slot.map {clockSunriseLeadingCrop[city+"-"+$0.geometry] ?? 0} ?? 0
        return ClockPanorama.crop(size,card:card,key:key,trim:trim,text:design.style != .split)
        #endif
    }
    func drawPhotoLight(_ index:Int,kind:CardKind,card:NSRect,imageFrame:NSRect,skyOpacity:CGFloat=1) {
        #if !BASIC
        if photoRegionKeys[index]=="london" {
            ClockTower.draw(now,zone:locations[index].zone,key:photoKey(for:index),photo:imageFrame)
        }
        #endif
        if imageFrame.minX>card.minX+0.01,let bitmap=photoCache[photoKey(for:index)]?.cgImage(forProposedRect:nil,context:nil,hints:nil) {
            drawPhotoMargin(bitmap,card:card,frame:imageFrame)
        }
        let strength = twilightStrength(for:index)
        if strength > 0 {
            // The two-photo cities keep their true skyline. Dawn has
            // cool shadows and low diffuse light, dusk has warm haze.
            let dawn=photoDayPart(for:index) == .dawn
            let shadow=dawn ? NSColor(srgbRed:0.10,green:0.22,blue:0.34,alpha:0.51*strength) : NSColor(srgbRed:0.13,green:0.054,blue:0.16,alpha:0.70*strength)
            let horizon=dawn ? NSColor(srgbRed:1,green:0.72,blue:0.53,alpha:0.42*strength) : NSColor(srgbRed:1,green:0.41,blue:0.10,alpha:0.57*strength)
            let sky=dawn ? NSColor(srgbRed:0.54,green:0.54,blue:0.77,alpha:0.42*strength) : NSColor(srgbRed:0.27,green:0.12,blue:0.24,alpha:0.75*strength)
            NSGradient(colorsAndLocations:(shadow,0),(horizon,0.58),(sky,1))!.draw(in:card,angle:90)
            NSColor.black.withAlphaComponent((dawn ? 0.10:0.29)*strength).setFill()
            card.fill(using:.sourceOver)
        }
        let part = photoDayPart(for: index)
        if let anchor=skyAnchor(for:index) {
            let nyNight = photoRegionKeys[index] == "newyork" && part == .night
            let opacity = nyNight ? ManhattanMoon.opacity(at:now,place:locations[index]) : 1
            if opacity > 0 {
                NSGraphicsContext.saveGraphicsState()
                if nyNight || skyOpacity<1 { NSGraphicsContext.current?.cgContext.setAlpha(opacity*skyOpacity) }
                drawClockSky(anchor,part:part,date:now,south:locations[index].latitude<0,image:imageFrame,card:card)
                NSGraphicsContext.restoreGraphicsState()
            }
        }
        let shade=NSColor(srgbRed:0.01,green:0.04,blue:0.10,alpha:ClockGlass.contrast ? 0.88:0.69)
        if kind == .classic {
            NSGradient(colorsAndLocations:(shade,0),(shade,0.26),(.clear,0.68))!.draw(in:card,angle:0)
        }
    }
    func backgroundPhoto(for index:Int) -> NSImage? {
        let geometry=sceneKey(for:index)
        return photo(photoKey(for:index), seasonAllowed:geometry.hasSuffix("-day") || geometry.hasSuffix("-morning"))
    }
    func photo(_ key:String, seasonAllowed:Bool = true) -> NSImage? {
        reconcilePhotoRaster()
        let city = key.split(separator:"-").first.map(String.init) ?? ""
        let slot=ClockSlot.cities.contains(city) ? ClockSlot(rawValue:String(key.dropFirst(city.count+1))) : nil
        let optics=slot.map { city+"-"+$0.geometry } ?? key
        let place = seasonAllowed && ClockSeasonPhoto.profile(optics) != nil ? photoRegionKeys.firstIndex(of:city) : nil
        let stamp = place.map { ClockSeasonPhoto.month(now,locations[$0].zone) } ?? 0
        if photoLighting[key] != stamp {photoCache.removeValue(forKey:key);photoLighting[key]=stamp}
        func season(_ cg:CGImage,_ url:URL)->CGImage {
            guard let i=place else{return cg}
            if seasonVerified[key]==nil {seasonVerified[key]=ClockSeasonPhoto.trusted(key,url:url)}
            guard seasonVerified[key]==true else{return cg}
            return ClockSeasonPhoto.render(cg,key:optics,month:stamp,south:locations[i].latitude<0)
        }
        if let cached=photoCache[key] {return cached}
        // Budget modest camera headroom, including the enlarged bridge.
        let movingOriginal = city=="brazil" || city=="newyork"
        let budget = movingOriginal ? max(1024,photoRasterWidth*5/4):photoRasterWidth+128
        guard let url=photoAssets[key], let source=CGImageSourceCreateWithURL(url as CFURL,[kCGImageSourceShouldCache:false] as CFDictionary),
              let thumbnail=CGImageSourceCreateThumbnailAtIndex(source,0,[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:min(4096,budget),kCGImageSourceShouldCacheImmediately:true] as CFDictionary) else {return nil}
        #if BASIC
        let leadingCrop = clockSunriseLeadingCrop[optics] ?? 0
        #else
        let leadingCrop = ClockSlot.cities.contains(city) ? (clockSunriseLeadingCrop[optics] ?? 0) : 0
        #endif
        // Keep the Shenzhen ImageIO raster for both AppKit and Metal. A second
        // pass through compactCardImage attenuates thin windows and roof lines.
        if city=="shenzhen",leadingCrop==0 {
            let cg=season(thumbnail,url)
            let image=NSImage(cgImage:cg,size:NSSize(width:cg.width,height:cg.height))
            photoCache[key]=image
            return image
        }
        let image=compactCardImage(season(thumbnail,url), leadingCrop: leadingCrop,whole:true,bayLights:optics=="pacific-night",keepPixels:movingOriginal)
        photoCache[key]=image
        return image
    }
    override var mouseDownCanMoveWindow: Bool { true }
    override var isOpaque: Bool { false }
    override func draw(_ dirtyRect: NSRect) {
        reconcilePhotoRaster()
        let outer = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.7, dy: 0.7), xRadius: 24, yRadius: 24)
        let split=design.style == .split
        let base=split ? (ClockGlass.dark ? NSColor(srgbRed:0.14,green:0.16,blue:0.21,alpha:1):NSColor(white:0.99,alpha:1)) : NSColor(srgbRed:0.045,green:0.09,blue:0.15,alpha:ClockGlass.solid || design.style != .classic ? 1:0.54)
        base.setFill();outer.fill()
        let palette: [(CGFloat,CGFloat,CGFloat)] = [(0.58,0.25,0.16),(0.12,0.42,0.32),(0.43,0.24,0.40),(0.19,0.32,0.55),(0.58,0.30,0.17),(0.40,0.25,0.44),(0.12,0.40,0.52),(0.19,0.39,0.37),(0.18,0.38,0.45),(0.21,0.35,0.51),(0.62,0.34,0.18),(0.14,0.45,0.39),(0.38,0.31,0.53),(0.18,0.43,0.57)]
        let grid = self.grid, canvas = self.canvas
        NSGraphicsContext.saveGraphicsState()
        #if WIDGET_CHECKS
        if !filmFrame && (canvas.overflow>0 || design.style != .classic) {outer.addClip()}
        #else
        if canvas.overflow>0 || design.style != .classic {outer.addClip()}
        #endif
        for (slot, index) in displayedCities.enumerated() {
            let row = grid.row(slot), offset = canvas.offset(slot)
            let dx=offset.x, dy=offset.y
            let top = clockHeight(for:grid.rows) - 10 - CGFloat(row*100)
            let card = canvas.card(top:top,slot:slot)
            guard dirtyRect.intersects(card.offsetBy(dx:dx,dy:dy)) else { continue }
            NSGraphicsContext.saveGraphicsState()
            defer { NSGraphicsContext.restoreGraphicsState() }
            NSGraphicsContext.current?.cgContext.translateBy(x:dx,y:dy)
            let controls=canvas.controlArea(slot,card)
            let kind=canvas.kind(slot)
            func paint() {
                let tile=card
                let card=kind.photo(tile)
                if kind == .tile {
                    NSColor(srgbRed:0.021,green:0.043,blue:0.085,alpha:1).setFill()
                    NSBezierPath(roundedRect:tile,xRadius:10,yRadius:10).fill()
                }
                let path=NSBezierPath(roundedRect:card,xRadius:kind.radius,yRadius:kind.radius)
                let p = palette[index % palette.count]
                let tint = desktopActive ? NSColor(calibratedRed:p.0,green:p.1,blue:p.2,alpha:1) : NSColor(calibratedWhite:0.27,alpha:1)
                NSGraphicsContext.saveGraphicsState();path.addClip()
                if photoStyle, let photo = backgroundPhoto(for:index) {
                    let crop=imageCrop(photo.size,card:card,key:photoKey(for:index))
                    let k=card.width/crop.width
                    let imageFrame=NSRect(x:card.minX-crop.minX*k,y:card.minY-crop.minY*k,width:photo.size.width*k,height:photo.size.height*k)
                    if let ctx=NSGraphicsContext.current?.cgContext,let pixels=photo.cgImage(forProposedRect:nil,context:nil,hints:nil) {
                        ctx.interpolationQuality = draggingSize ? .low:.high
                        ctx.draw(pixels,in:imageFrame)
                    }
                    drawPhotoLight(index,kind:kind,card:card,imageFrame:imageFrame)
                } else {
                    NSGradient(starting: tint.blended(withFraction:0.55,of:.black)!, ending:tint)!.draw(in:path, angle:0)
                    let landmarks = ["shenzhen":0,"rio":1,"tokyo":7,"newyork":2,"pacific":3,"london":4,"sydney":5,"auckland":6,"singapore":8]
                    if let landmark = landmarks[photoRegionKeys[index]] {
                        drawLandmark(landmark, in:NSRect(x:card.maxX-121,y:card.midY-42.5,width:113,height:85), color:NSColor.white.withAlphaComponent(0.25))
                    } else {
                        let part=photoDayPart(for:index)
                        if part == .night { NSColor.black.withAlphaComponent(0.32).setFill(); card.fill() }
                        drawClockSky(CGPoint(x:0.76,y:0.40),part:part,date:now,south:locations[index].latitude<0,image:card,card:card)
                    }
                }
                if kind != .classic {shadeLayout(kind,in:card,city:index)}
                NSGraphicsContext.restoreGraphicsState()
                if kind == .classic {
                    NSColor.white.withAlphaComponent(0.23).setStroke();path.lineWidth=0.8;path.stroke()
                    drawFace(index,in:card,controls:controls,scale:canvas.scale)
                } else {
                    drawLayout(index,kind:kind,in:tile,controls:controls)
                }
            }
            if canvas.overflow>0.01 && !draggingSize && controller != nil,let ctx=NSGraphicsContext.current?.cgContext {
                let k=abs(ctx.ctm.a)
                if let (size,scale,top,image)=tiles[index],size==card.size,scale==k,top==controls {
                    ctx.interpolationQuality = .low;ctx.draw(image,in:card)
                } else if card.width*card.height*k*k<600000,
                    let buffer=CGContext(data:nil,width:Int(ceil(card.width*k)),height:Int(ceil(card.height*k)),bitsPerComponent:8,bytesPerRow:0,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) {
                    NSGraphicsContext.saveGraphicsState()
                    NSGraphicsContext.current=NSGraphicsContext(cgContext:buffer,flipped:false)
                    buffer.scaleBy(x:CGFloat(buffer.width)/card.width,y:CGFloat(buffer.height)/card.height)
                    buffer.translateBy(x:-card.minX,y:-card.minY)
                    paint()
                    NSGraphicsContext.restoreGraphicsState()
                    if let tile=buffer.makeImage() {
                        if tiles.count>=18 {tiles=tiles.filter{photoCache[photoKey(for:$0.key)] != nil}}
                        if tiles.count>=18 {tiles.removeAll()}
                        tiles[index]=(card.size,k,controls,tile)
                        ctx.interpolationQuality = .low;ctx.draw(tile,in:card)
                    }
                } else {paint()}
            } else {paint()}
        }
        NSGraphicsContext.restoreGraphicsState()
        if canvas.overflow > 0 {
            let track=bounds.height-48, thumb=max(18,track*bounds.height/(bounds.height+canvas.overflow))
            let y=bounds.maxY-24-thumb-(track-thumb)*canvas.scroll/canvas.overflow
            (split ? NSColor.labelColor:.white).withAlphaComponent(0.55).setFill()
            NSBezierPath(roundedRect:NSRect(x:bounds.maxX-6,y:y,width:3,height:thumb),xRadius:1.5,yRadius:1.5).fill()
        }
        #if WIDGET_CHECKS
        if filmFrame {return}
        #endif
        NSColor.white.withAlphaComponent(0.16).setStroke();outer.lineWidth=1;outer.stroke()
    }
    override func rightMouseDown(with event: NSEvent) {
        if let menu = controller?.menu() { NSMenu.popUpContextMenu(menu, with: event, for: self) }
    }
}
struct ClockWeatherCache {
    static let url = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Caches/local.brazil.desktop-clock/weather.json")

    // Legacy index 0 held Beijing weather. A city key prevents showing it for Shenzhen.
    static func key(for index:Int) -> String { index == 0 || index >= legacyKeys.count ? photoRegionKeys[index] : String(index) }

    // A malformed city must not discard the rest of a valid cache file.
    private struct Entry: Decodable {
        let value:WeatherReading?
        init(from decoder:Decoder) throws {
            value=try? WeatherReading(from:decoder)
        }
    }
    static func decode(_ data:Data) throws -> [Int:WeatherReading] {
        let stored = try JSONDecoder().decode([String:Entry].self,from:data)
        var readings:[Int:WeatherReading] = [:]
        for index in locations.indices {
            guard let row=stored[key(for:index)]?.value,
                  (0...1).contains(row.isDay), (0...99).contains(row.code),
                  (-100...70).contains(row.temperature) else {continue}
            readings[index]=row
        }
        return readings
    }

    static func encode(_ readings:[Int:WeatherReading]) throws -> Data {
        try JSONEncoder().encode(Dictionary(uniqueKeysWithValues:readings.filter {photoRegionKeys.indices.contains($0.key)}.map {
            (key(for:$0.key),$0.value)
        }))
    }
}

final class ClockPanel: NSPanel {
    override func sendEvent(_ event:NSEvent) {
        if event.type == .rightMouseDown,let owner=delegate as? ClockController,let view=owner.clock {
            NSMenu.popUpContextMenu(owner.menu(),with:event,for:view)
            return
        }
        if event.type == .scrollWheel, let controller=delegate as? ClockController,
           let clock=controller.clock, clock.canvas.overflow > 0 {
            guard !clock.draggingSize else {return}
            // Both axes navigate the same list. Do not add diagonal deltas twice.
            let x=event.scrollingDeltaX, y=event.scrollingDeltaY
            let delta=(abs(x)>abs(y) ? x:y) * (event.hasPreciseScrollingDeltas ? 1 : 18)
            let next=min(clock.canvas.overflow,max(0,clock.scrollPosition-delta/clock.canvas.scale))
            if next==clock.scrollPosition {return}
            controller.scrolling=true
            controller.scrollEnd?.invalidate()
            let end=Timer(timeInterval:0.14,repeats:false){[weak controller] _ in
                controller?.endScrolling();controller?.layoutContent()
            }
            controller.scrollEnd=end;RunLoop.main.add(end,forMode:.common)
            clock.scrollPosition=next
            controller.layoutContent()
            return
        }
        super.sendEvent(event)
    }
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}
final class ClockLocationsButton: GlassButton {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

final class ClockController: NSObject, NSApplicationDelegate, NSWindowDelegate {
    var panel: ClockPanel!
    var clock: ClockView!
    var timer: Timer?
    let settings: UserDefaults
    let agentURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/LaunchAgents/local.brazil.desktop-clock.plist")
    var snapshotPath: String?
    var firstTick: Date?
    var tickCount = 0
    var zoneButtons: [NSButton] = []
    var holidayButtons:[NSButton] = []
    var activePopover:NSPopover?
    var closeButton: NSButton!
    var cityPicker: CityPicker?
    var layoutButton: GlassButton?
    #if WIDGET_CHECKS
    var toolbarMenuCheck:((NSMenu)->Void)?
    #endif
    var locationsButton: ClockLocationsButton!
    var resizeHandle: ResizeHandle!
    let weatherNetwork=NWPathMonitor()
    var weatherOnline=true
    var warningTask:URLSessionDataTask?,warningRequestID:UUID?
    var weatherBusy=false
    var weatherTask:URLSessionDataTask?
    var weatherRequestID:UUID?
    var scrolling=false
    var scrollEnd:Timer?
    func endScrolling() {
        scrollEnd?.invalidate()
        scrollEnd=nil
        scrolling=false
    }
    fileprivate enum ScrollAnchor {
        case bottom, city(Int,CGFloat), reveal(Int)
    }
    private var pendingAnchor:ScrollAnchor?
    fileprivate var dragAnchor:ScrollAnchor?
    func beginResize() {
        endScrolling()
        dragAnchor=currentAnchor()
    }
    private func currentAnchor(keeping cities:Set<Int>?=nil) -> ScrollAnchor? {
        let a=clock.canvas
        guard a.scroll>0 else {return nil}
        if a.overflow-a.scroll<0.5 {return .bottom}
        for (slot,i) in clock.displayedCities.enumerated() {
            if let cities, !cities.contains(i) {continue}
            if slot==0 && a.arrangement?.side==true {continue}
            let card=a.panelCard(slot)
            if card.maxY<=a.size.height+0.01 && card.minY>=0 {
                return .city(i,a.size.height-card.maxY)
            }
        }
        return nil
    }
    private func restoreAnchor(_ anchor:ScrollAnchor) {
        let a=clock.canvas
        var target=a.scroll
        switch anchor {
        case .bottom: target=a.overflow
        case .city(let i,_), .reveal(let i):
            guard let slot=clock.displayedCities.firstIndex(of:i) else {return}
            if slot==0 && a.arrangement?.side==true {return}
            let card=a.panelCard(slot)
            if case .city(_,let gap)=anchor {
                target+=a.size.height-card.maxY-min(gap,max(0,a.size.height-card.height))
            } else if card.maxY>a.size.height {target-=card.maxY-a.size.height}
            else if card.minY<0 {target-=card.minY}
        }
        clock.scrollPosition=min(a.overflow,max(0,target))
    }
    #if !BASIC
    var motion:ClockMotion?
    #endif
    func refreshMotion() {
        #if !BASIC
        motion?.refresh()
        #endif
    }
    var displaySleeping=false
    var sessionSuspended=false
    var sessionLocked=false
    var sessionInactive=false
    var activitySuspended:Bool {displaySleeping || sessionSuspended}
    var panelVisible:Bool {
        guard let panel else{return false}
        return panel.isVisible && panel.isOnActiveSpace && panel.occlusionState.contains(.visible)
    }
    var pickerVisible:Bool {
        guard let picker=cityPicker?.panel else{return false}
        return picker.isVisible && picker.isOnActiveSpace && picker.occlusionState.contains(.visible)
    }
    var contentVisible:Bool {panelVisible || pickerVisible}
    var weatherCacheDirty=false
    var weatherAttempts: [Int:Date] = [:]
    var weatherBatch: [Int] = []
    let weatherCache=ClockWeatherCache.url

    init(settings: UserDefaults = .standard) { self.settings = settings; W.store=settings }

    var preferredWidth: CGFloat {
        let saved = settings.double(forKey: "clockWidth")
        return saved > 0 ? CGFloat(saved) : 336
    }

    private func sizeKey(_ count:Int) -> String {
        "clockPanelSize.\(W.compact ? "compact" : "standard").\(count)"
    }
    func savePanelSize(_ size:NSSize) {
        // A bottom-right drag changes the AppKit origin even when macOS
        // sends only a resize notification. Persist both on mouse-up.
        savePanelOrigin()
        settings.set([Double(size.width),Double(size.height)],forKey:sizeKey(clock.selectedLocations.count))
    }
    func savedPanelSize(count:Int,screen:NSRect) -> NSSize? {
        guard let pair=settings.array(forKey:sizeKey(count)) as? [Double],pair.count==2,
              pair.allSatisfy({$0.isFinite && $0>0}) else {return nil}
        return boundedSize(NSSize(width:pair[0],height:pair[1]),screen:screen)
    }
    private func boundedSize(_ size:NSSize,screen:NSRect) -> NSSize {
        NSSize(width:min(screen.width,max(288,size.width.rounded())),height:min(screen.height,max(288,size.height.rounded())))
    }
    func resizeFreely(to requested:NSSize,anchor:NSRect,save:Bool=true) {
        guard let screen=(panel.screen ?? NSScreen.main)?.visibleFrame else {return}
        let size=boundedSize(requested,screen:screen)
        if pendingAnchor == nil {pendingAnchor=clock.draggingSize ? dragAnchor : currentAnchor()}
        clock.freeLayout=true
        clock.columns=ClockGrid.free(count:clock.selectedLocations.count,size:size).columns
        let x=max(screen.minX,min(anchor.minX,screen.maxX-size.width))
        let y=max(screen.minY,min(anchor.maxY-size.height,screen.maxY-size.height))
        panel.setFrame(NSRect(origin:NSPoint(x:x,y:y),size:size),display:false)
        layoutContent()
        if save { savePanelSize(panel.frame.size) }
    }
    func resize(to requested:CGFloat,anchor:NSRect,saveWidth:Bool = true) {
        guard let screen = (panel.screen ?? NSScreen.main)?.visibleFrame else { return }
        let count=clock.selectedLocations.count
        clock.scrollPosition=0
        if saveWidth { settings.removeObject(forKey:sizeKey(count)) }
        else if let saved=savedPanelSize(count:count,screen:screen) {
            resizeFreely(to:saved,anchor:anchor,save:false)
            return
        }
        clock.freeLayout=false
        let grid = ClockGrid.fitted(count:count,screen:screen)
        clock.columns = grid.columns
        let size = grid.size(preferred:requested,screen:screen)
        let width = size.width, height = size.height
        let x = max(screen.minX, min(anchor.minX, screen.maxX - width))
        let y = max(screen.minY, min(anchor.maxY - height, screen.maxY - height))
        panel.setFrame(NSRect(x:x,y:y,width:width,height:height),display:false)
        layoutContent()
        if saveWidth { settings.set(max(220, min(requested, 520)), forKey: "clockWidth") }
    }
    func layoutContent() {
        guard let root=panel.contentView else {return}
        let grid = clock.grid
        clock.frame=root.bounds
        if let anchor=pendingAnchor {
            pendingAnchor=nil
            restoreAnchor(anchor)
        }
        let canvas=clock.canvas, scale=canvas.scale
        clock.scrollPosition=canvas.scroll
        for view in root.subviews where view is NSVisualEffectView {view.frame=root.bounds;view.layer?.cornerRadius=24*scale}
        let height = clock.layoutHeight
        let ordered = clock.displayedCities
        clock.bounds=NSRect(origin:.zero,size:canvas.size)
        var visible=Set<Int>()
        for (slot,index) in ordered.enumerated() {
            let card=canvas.card(top:height-10-CGFloat(grid.row(slot)*100),slot:slot)
            let offset=canvas.offset(slot)
            guard card.offsetBy(dx:offset.x,dy:offset.y).intersects(clock.bounds) else {continue}
            visible.insert(index)
            let text=clock.face(index)
            let layout=FaceLayout(card,controls:canvas.controlArea(slot,card),scale:scale,text:text,kind:canvas.kind(slot))
            if zoneButtons.indices.contains(index) {
                let button=zoneButtons[index]
                button.frame=canvas.target(layout.city,slot:slot)
                button.isHidden=button.frame.isEmpty
                if !clock.draggingSize && !scrolling {
                    button.setAccessibilityLabel(text.name+" · "+W.t("时区",text.lang))
                    button.toolTip=text.name+text.suffix+" · "+locations[index].offset(at:clock.now)
                }
            }
            if holidayButtons.indices.contains(index) {
                let button=holidayButtons[index]
                button.frame=canvas.target(layout.holiday,slot:slot)
                button.isHidden=button.frame.isEmpty || text.notice==nil || !clock.design.holidays
                if !clock.draggingSize && !scrolling {
                    button.setAccessibilityLabel(text.holiday+" · "+W.t("查看节日详情",text.lang))
                    button.toolTip=text.notice.map{$0.key+"  "+$0.events.map{W.detail($0,text.lang)}.joined(separator:" · ")}
                }
            }
        }
        for button in zoneButtons+holidayButtons where !button.isHidden && !visible.contains(button.tag) {button.isHidden=true}
        if clock.photoCache.count>max(12,visible.count+4) {
            let keep=Set(visible.map{clock.photoKey(for:$0)})
            clock.photoCache=clock.photoCache.filter{keep.contains($0.key)}
        }
        panel.title=W.t("世界时钟")
        clock.setAccessibilityHelp(W.t("每分钟更新，拖动可移动时钟。"))
        locationsButton?.setAccessibilityLabel(W.t("选择时区"));locationsButton?.toolTip=W.t("搜索、重命名与排序城市")
        closeButton?.setAccessibilityLabel(W.t("关闭"));closeButton?.toolTip=W.t("关闭")
        resizeHandle?.setAccessibilityLabel(W.t("拖动右下角调整大小"))
        #if !BASIC
        layoutButton?.toolTip=W.t("布局与动效")+" · "+clock.design.style.title+" · "+motionModeLabel
        layoutButton?.setAccessibilityLabel(W.t("布局与动效"))
        #else
        layoutButton?.toolTip=W.t("桌面布局")+" · "+clock.design.style.title
        layoutButton?.setAccessibilityLabel(W.t("桌面布局"))
        #endif
        (root as? ClockPanelContent)?.refreshControls()
        resizeHandle?.frame=NSRect(x:root.bounds.width-32,y:2,width:30,height:30)
        clock.needsDisplay=true
        #if !BASIC
        if scrolling || clock.draggingSize {motion?.layoutDuringInteraction()} else {motion?.refresh()}
        #endif
        // Scrolling, resizing, and changing cities/design reveal new visible cards.
        // Once settled, request only those cards, never the hidden list.
        if !scrolling && !clock.draggingSize {weatherTargetsChanged()}
    }
    func windowDidBecomeKey(_ notification:Notification) {
        (panel?.contentView as? ClockPanelContent)?.refreshControls()
    }
    func windowDidResignKey(_ notification:Notification) {
        (panel?.contentView as? ClockPanelContent)?.refreshControls()
    }
    func visibleWeatherCities() -> Set<Int> {
        let needsWeather=clock.design.weather
        #if !BASIC
        let dynamicOnly=dynamicWeather && clock.photoStyle
        guard needsWeather || dynamicOnly else{return []}
        #else
        guard needsWeather else{return []}
        #endif
        let canvas=clock.canvas,grid=clock.grid
        return Set(clock.displayedCities.enumerated().compactMap { slot,i in
            #if !BASIC
            guard needsWeather || (dynamicOnly && motionEnabled(i)) else{return nil}
            #else
            guard needsWeather else{return nil}
            #endif
            let card=canvas.card(top:clock.layoutHeight-10-CGFloat(grid.row(slot)*100),slot:slot)
            let offset=canvas.offset(slot)
            return card.offsetBy(dx:offset.x,dy:offset.y).intersects(clock.bounds) ? i:nil
        })
    }
    func nextWeatherBatch(at now:Date,targets:Set<Int>?=nil) -> [Int] {
        let requested=targets ?? clock.selectedLocations
        let due = requested.intersection(clock.selectedLocations).sorted().filter { i in
            let last = max(weatherAttempts[i] ?? .distantPast, clock.confirmedWeather[i] ?? .distantPast)
            let retry:TimeInterval = clock.confirmedWeather[i] == nil && requested.count<=10 ? 180 : 600
            return now.timeIntervalSince(last) >= retry || last > now
        }
        return Array(due.prefix(10))
    }
    // A separate city picker can remain visible while the weather-bearing
    // panel is hidden. Cancel both owned requests when their target disappears.
    func weatherTargetsChanged() {
        guard panelVisible,!activitySuspended else {
            if weatherBusy || warningRequestID != nil || clock?.warning != nil {cancelWeather()}
            else {flushWeatherCache()}
            return
        }
        let targets=visibleWeatherCities()
        if weatherBusy && targets.isDisjoint(with:weatherBatch) {cancelWeather(keepWarning:true)}
        #if !BASIC
        if (warningRequestID != nil || clock.warning != nil) && !warningEligible {resetWarning()}
        #endif
        fetchWeather(targets:targets)
    }
    func fetchWeather(targets:Set<Int>?=nil) {
        guard !weatherBusy else{return}
        guard weatherOnline,!activitySuspended,panelVisible,!scrolling,!clock.draggingSize else {flushWeatherCache();return}
        let now=Date()
        let batch=nextWeatherBatch(at:now,targets:targets ?? visibleWeatherCities())
        guard !batch.isEmpty else {flushWeatherCache();return}
        weatherBusy = true
        weatherBatch = batch
        for i in batch { weatherAttempts[i] = now }
        let requestID=UUID();weatherRequestID=requestID
        var request=URLRequest(url:clockWeatherURL(batch));request.timeoutInterval=25;request.cachePolicy = .reloadIgnoringLocalCacheData
        weatherTask=URLSession.shared.dataTask(with:request) { [weak self] data,response,error in
            var values:[Int:WeatherReading]=[:]
            if let http=response as? HTTPURLResponse,http.statusCode==200,let data=data,
               let payload=try? JSONSerialization.jsonObject(with:data) {
                let now=Date()
                values = decodeWeather(payload, batch:batch).filter { $0.value.displayable(at:now) }
            }
            let readings=values
            DispatchQueue.main.async {
                self?.completeWeather(requestID:requestID,readings:readings)
            }
        }
        weatherTask?.resume()
    }
    func completeWeather(requestID:UUID,readings:[Int:WeatherReading]) {
        guard weatherRequestID==requestID,!activitySuspended else{return}
        let batch=weatherBatch
        let continueFetching = !batch.isEmpty
        weatherBatch = []
        defer { if continueFetching { fetchWeather() } }
        weatherRequestID=nil;weatherTask=nil;weatherBusy=false
        for index in batch {clock.confirmedWeather[index]=readings[index]?.fetched}
        defer {
            if batch.contains(0) {fetchWarning()}
            if !batch.isEmpty && panelVisible {clock.needsDisplay=true;refreshMotion()}
        }
        if !readings.isEmpty {
            clock.weather.merge(readings) {_,new in new};weatherCacheDirty=true
            if panelVisible {clock.needsDisplay=true}
            if let path=snapshotPath {capture(path)}
        }
    }
    func flushWeatherCache() {
        guard weatherCacheDirty,let clock else{return}
        do {
            try FileManager.default.createDirectory(at:weatherCache.deletingLastPathComponent(),withIntermediateDirectories:true)
            let data=try ClockWeatherCache.encode(clock.weather)
            try data.write(to:weatherCache,options:.atomic);weatherCacheDirty=false
        } catch { /* Keep dirty for the next settled refresh. */ }
    }
    func cancelWeather(keepWarning:Bool=false) {
        flushWeatherCache()
        if !keepWarning {resetWarning()}
        for i in weatherBatch { weatherAttempts[i] = nil }
        weatherBatch = []
        weatherRequestID=nil;weatherTask?.cancel();weatherTask=nil;weatherBusy=false
    }
    func applicationWillTerminate(_ notification:Notification) {
        timer?.invalidate();timer=nil;cancelWeather();weatherNetwork.cancel()
    }
    // Shared by normal startup and the isolated native toolbar regression fixture.
    func installToolbar(in root:ClockPanelContent) {
        root.addSubview(root.toolbarPlate)
        let close = GlassButton(frame:.zero)
        close.onPhoto=true;close.imagePosition = .imageOnly
        close.image = NSImage(systemSymbolName: "xmark", accessibilityDescription: "关闭巴西时钟")
        close.imageScaling = .scaleProportionallyDown; close.isBordered = false; close.bezelStyle = .inline
        close.contentTintColor = .white.withAlphaComponent(0.75); close.target = self; close.action = #selector(quit)
        close.setAccessibilityLabel("关闭巴西时钟"); root.addSubview(close)
        closeButton=close
        let picker = ClockLocationsButton(frame: .zero)
        picker.onPhoto=true;picker.imagePosition = .imageOnly
        picker.image = NSImage(systemSymbolName: "globe", accessibilityDescription: "选择时区")
        picker.imageScaling = .scaleProportionallyDown; picker.isBordered = false; picker.bezelStyle = .inline
        picker.contentTintColor = .white.withAlphaComponent(0.9)
        picker.target = self; picker.action = #selector(showLocationsMenu(_:))
        picker.setAccessibilityLabel("选择时区"); picker.toolTip = "搜索、重命名与排序城市"
        root.addSubview(picker); locationsButton = picker
        let styles=GlassButton(image:NSImage(systemSymbolName:"slider.horizontal.3",accessibilityDescription:nil)!,target:self,action:#selector(openDesign(_:)))
        styles.onPhoto=true;styles.isBordered=false;styles.imagePosition = .imageOnly
        layoutButton=styles;root.addSubview(styles)
        root.refreshControls()
    }
    func applicationDidFinishLaunching(_ notification: Notification) {
        if NSRunningApplication.runningApplications(withBundleIdentifier: "local.brazil.desktop-clock").count > 1 { NSApp.terminate(nil); return }
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--snapshot"), args.count > i+1 { snapshotPath = args[i+1] }
        #if !WIDGET_CHECKS && !BASIC
        if snapshotPath == nil { AppUpdater.shared.start() }
        #endif
        if snapshotPath == nil && settings.object(forKey:pacificModeKey) == nil &&
            settings.object(forKey:clockLocationSettingsKey) == nil && settings.object(forKey:"x") == nil {
            settings.set(true,forKey:pacificModeKey)
        }
        locations[4] = pacificLocation(automatic:settings.bool(forKey:pacificModeKey))
        let selected = savedClockLocations(in: settings)
        let savedOrigin = NSPoint(x:settings.double(forKey:"x"),y:settings.double(forKey:"y"))
        let savedScreen = settings.object(forKey:"x") == nil ? nil : NSScreen.screens.first { $0.visibleFrame.contains(savedOrigin) }
        let screen = (savedScreen ?? NSScreen.main)?.visibleFrame ?? NSRect(x:0,y:0,width:1000,height:1000)
        let restored=savedPanelSize(count:selected.count,screen:screen)
        let grid=restored.map { ClockGrid.free(count:selected.count,size:$0) } ?? ClockGrid.fitted(count:selected.count,screen:screen)
        let size=restored ?? grid.size(preferred:preferredWidth,screen:screen)
        panel = ClockPanel(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.title = "巴西桌面时钟"; panel.isOpaque = false; panel.backgroundColor = .clear; panel.hasShadow = true
        panel.hidesOnDeactivate = false; panel.isMovableByWindowBackground = true; panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]; panel.delegate = self
        let root = ClockPanelContent(frame: NSRect(origin: .zero, size: size))
        root.owner=self
        let glass = NSVisualEffectView(frame: root.bounds)
        glass.material = .hudWindow; glass.blendingMode = .behindWindow; glass.state = .active; glass.appearance = NSAppearance(named: .darkAqua)
        glass.wantsLayer = true; glass.layer?.cornerRadius = 24 * 336 / 340; glass.layer?.masksToBounds = true
        root.addSubview(glass)
        clock = ClockView(frame: root.bounds); clock.selectedLocations = selected; clock.columns = grid.columns
        clock.freeLayout = restored != nil
        clock.restoreOrder(settings)
        clock.applyDesign(settings)
        clock.controller = self; clock.photoStyle = settings.string(forKey: "backgroundStyle") == "photo"
        clock.setAccessibilityElement(true); clock.setAccessibilityRole(.group)
        clock.setAccessibilityHelp("每分钟更新，拖动调整位置，右上角可选择时区。")
        root.addSubview(clock)
        func hitButton(_ index:Int,action:Selector)->NSButton {
            let hit=NSButton(frame:.zero)
            hit.title="";hit.isBordered=false;hit.tag=index
            hit.target=self;hit.action=action;root.addSubview(hit)
            return hit
        }
        zoneButtons=locations.indices.map { index in
            let hit=hitButton(index,action:#selector(showZoneInfo(_:)))
            hit.setAccessibilityLabel(locations[index].title + "，点击解释时区")
            hit.toolTip = "点击解释时区、夏令时和深圳时间差"
            return hit
        }
        holidayButtons=locations.indices.map {hitButton($0,action:#selector(showHolidayInfo(_:)))}
        installToolbar(in:root)
        resizeHandle=ResizeHandle(frame:NSRect(x:size.width-32,y:6,width:24,height:24));resizeHandle.controller=self
        resizeHandle.setAccessibilityElement(true);resizeHandle.setAccessibilityLabel("拖动右下角调整大小")
        root.addSubview(resizeHandle)
        panel.contentView = root
        // A widget updated during sleep never received the original sleep
        // notification. Draw one still from cache, then wait for screen wake.
        let screens=NSScreen.screens.compactMap { $0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber }
        displaySleeping = !screens.isEmpty && screens.allSatisfy{CGDisplayIsAsleep($0.uint32Value) != 0}
        layoutContent()
        if let data=try? Data(contentsOf:weatherCache),let cached=try? ClockWeatherCache.decode(data) {clock.weather=cached}
        sessionLocked=((CGSessionCopyCurrentDictionary() as? [String:Any])?["CGSSessionScreenIsLocked"] as? NSNumber)?.boolValue ?? false
        sessionSuspended=sessionLocked
        watchConnection()
        #if !BASIC
        motion=ClockMotion(self)
        #endif
        position(); applyLevel(); panel.orderFrontRegardless(); tick()
        scheduleMinuteTick()
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(woke), name: NSWorkspace.didWakeNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(displaySlept), name: NSWorkspace.willSleepNotification, object: nil)
        let workspace=NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.sessionDidResignActiveNotification,NSWorkspace.sessionDidBecomeActiveNotification] {
            workspace.addObserver(self,selector:#selector(sessionChanged(_:)),name:name,object:nil)
        }
        for name in ["com.apple.screenIsLocked","com.apple.screenIsUnlocked"] {
            DistributedNotificationCenter.default().addObserver(self,selector:#selector(lockChanged(_:)),name:Notification.Name(name),object:nil)
        }
        NotificationCenter.default.addObserver(self,selector:#selector(contentVisibilityChanged),name:NSWindow.didChangeOcclusionStateNotification,object:panel)
        workspace.addObserver(self,selector:#selector(contentVisibilityChanged),name:NSWorkspace.activeSpaceDidChangeNotification,object:nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(displaySlept), name: NSWorkspace.screensDidSleepNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(woke), name: NSWorkspace.screensDidWakeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(refitScreen), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self,selector:#selector(accessibilityChanged),name:NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,object:nil)
        if args.contains("--verify-resize"),let path=snapshotPath {
            DispatchQueue.main.asyncAfter(deadline:.now()+3) {
                self.resize(to:260,anchor:self.panel.frame)
                precondition(abs(self.clock.bounds.width-self.clock.canvas.size.width)<0.1)
                precondition(!self.zoneButtons[0].frame.isEmpty)
                self.capture(URL(fileURLWithPath:path).deletingLastPathComponent().appendingPathComponent("缩放验证.png").path)
                self.resize(to:336,anchor:self.panel.frame)
                self.capture(path)
            }
        }
        if let path = snapshotPath {
            DispatchQueue.main.asyncAfter(deadline: .now()+0.3) { self.capture(path) }
            DispatchQueue.main.asyncAfter(deadline: .now()+1.6) { self.capture(path) }
        }
    }
    @objc func showHolidayInfo(_ sender:NSButton) {
        guard let notice = HolidayCatalog.notice(for:sender.tag,at:clock.now) else {return}
        let events = notice.events
        activePopover?.close()
        let popover=NSPopover();popover.behavior = .transient;popover.animates = !ClockGlass.still
        let controller=NSViewController();controller.view=holidayInfoView(events:events,index:sender.tag,headingText:notice.key + " · "+W.t("节日详情",W.lang(sender.tag)))
        popover.contentViewController=controller;activePopover=popover
        popover.show(relativeTo:sender.bounds,of:sender,preferredEdge:.maxY)
    }
    @objc func showZoneInfo(_ sender: NSButton) {
        let location = locations[sender.tag]
        activePopover?.close()
        let popover = NSPopover(); popover.behavior = .transient;popover.animates = !ClockGlass.still
        let controller = NSViewController()
        let content = NSView(frame: NSRect(x: 0, y: 0, width: 350, height: 460))
        let i=sender.tag, l=W.lang(i)
        let heading=NSTextField(labelWithString:W.city(i,l)+" · "+location.abbreviation(at:clock.now))
        heading.font = .systemFont(ofSize:16,weight:.semibold)
        heading.frame=NSRect(x:16,y:424,width:318,height:24)
        let notice = HolidayCatalog.notice(for:i,at:clock.now)
        let eventText = notice.map { $0.key+"\n"+$0.events.map{W.detail($0,l)}.joined(separator:"\n") } ?? ""
        let note = W.t("节庆和促销不代表放假，银行安排以当地公告为准。",l)+"\n2025–2030"
        let body=NSTextField(wrappingLabelWithString:location.offset(at:clock.now)+" · "+W.zone(i,clock.now,l)+"\n\n"+eventText+"\n\n"+note)
        body.font = .systemFont(ofSize:13);body.isSelectable=true
        let canLead=clock.design.style != .classic
        let extra:CGFloat=canLead ? 34:0
        let h=max(196,body.sizeThatFits(NSSize(width:318,height:1000)).height+84)+extra
        content.setFrameSize(NSSize(width:350,height:h))
        heading.frame.origin.y=h-36
        body.frame=NSRect(x:16,y:16+extra,width:318,height:h-60-extra)
        if canLead {
            let toggle=NSButton(checkboxWithTitle:W.t("主城"),target:self,action:#selector(togglePrimary(_:)))
            toggle.tag=i;toggle.frame=NSRect(x:16,y:12,width:318,height:26)
            toggle.state=clock.design.primary==photoRegionKeys[i] ? .on:.off
            content.addSubview(toggle)
        }
        content.addSubview(heading); content.addSubview(body); controller.view = content
        popover.contentViewController = controller; activePopover = popover
        popover.show(relativeTo: sender.bounds, of: sender, preferredEdge: .maxX)
    }
    @objc func togglePrimary(_ sender:NSButton) {
        worldChoose(worldItem("",clock.design.style.prefix+"primary",sender.state == .on ? photoRegionKeys[sender.tag]:"auto"))
    }
    static func nextTickInterval(now:Date,visible:Bool,warmCachePending:Bool)->TimeInterval {
        // Visible supported zones change their HH:mm on this boundary.
        if visible {return 60-now.timeIntervalSince1970.truncatingRemainder(dividingBy:60)+0.05}
        // One minute to age out the warm cache, then a coarse visibility
        // fallback only. AppKit/space notifications resume immediately.
        return warmCachePending ? 60 : 300
    }
    private var warmCachePending:Bool {
        #if !BASIC
        return motion?.defersDrawing != true
        #else
        return false
        #endif
    }
    func scheduleMinuteTick() {
        timer?.invalidate();timer=nil
        guard !activitySuspended else{return}
        let visible=contentVisible || snapshotPath != nil
        let delay=Self.nextTickInterval(now:Date(),visible:visible,warmCachePending:warmCachePending)
        let next=Timer(timeInterval:delay,repeats:false) { [weak self] _ in self?.tick() }
        next.tolerance = visible ? 1.0 : min(5,delay/10);RunLoop.main.add(next,forMode:.common);timer=next
    }
    @objc func tick() {
        guard !activitySuspended else{return}
        let mainVisible=panelVisible || snapshotPath != nil
        if !mainVisible {
            // Never relayout hidden clock cards just for the independent picker.
            refreshMotion()
            if pickerVisible,let picker=cityPicker {
                clock.now=Date()
                if picker.panel.firstResponder as? NSTextView == nil || picker.search.currentEditor() != nil {picker.refreshTimes()}
            }
            scheduleMinuteTick();return
        }
        scheduleMinuteTick()
        let instant=Date()
        #if !BASIC
        // Animate a visible, ordinary minute crossing only. A wake or hidden
        // panel should jump directly to the correct scene without old frames.
        if clock.photoStyle, !scrolling, !clock.draggingSize, panel.isVisible,
           panel.occlusionState.contains(.visible), (0...90).contains(instant.timeIntervalSince(clock.now)),
           clock.displayedCities.contains(where:{ i in
               guard motion?.scenes[i] != nil,let current=clock.photoSlot(for:i) else {return false}
               let place=locations[i]
               return current != ClockSlot.at(instant,latitude:place.latitude,longitude:place.longitude)
           }), !ClockGlass.still, !ProcessInfo.processInfo.isLowPowerModeEnabled {
            let dissolve=CATransition()
            dissolve.type = .fade
            dissolve.duration=0.36
            clock.layer?.add(dissolve,forKey:"solarChange")
            motion?.transitionPlate(dissolve)
        }
        #endif
        clock.now = instant; clock.prunePhotos(); clock.needsDisplay = true
        firstTick = firstTick ?? clock.now; tickCount += 1
        layoutContent()
        if let picker = cityPicker, pickerVisible, picker.panel.firstResponder as? NSTextView == nil || picker.search.currentEditor() != nil {
            picker.refreshTimes()
        }
        updateClockAccessibility()
    }
    func updateClockAccessibility() {
        clock.setAccessibilityLabel(W.t("世界时钟")+" · "+String(clock.selectedLocations.count)+" · "+W.t(clock.manual ? "手动拖动":"当地时间"))
        clock.setAccessibilityValue(clock.displayedCities.map { index in
            let l=W.lang(index)
            let events=HolidayCatalog.notice(for:index,at:clock.now).map{W.title($0,l)} ?? ""
            let part=W.t(locations[index].season(at:clock.now),l)
            return [clock.label(index),part,W.dateLine(index,clock.now,l),W.time(index,clock.now,l),events].joined(separator:" ")
        }.joined(separator:"；"))
    }
    @objc func accessibilityChanged() {
        clock.faces.removeAll()
        layoutContent()
        cityPicker?.panel.contentView?.needsDisplay=true
        cityPicker?.refresh()
    }
    @objc func displaySlept(){
        displaySleeping=true;suspendContent()
    }
    private func suspendContent() {
        clock?.confirmedWeather.removeAll();weatherAttempts.removeAll();timer?.invalidate();timer=nil
        cancelWeather();refreshMotion()
        clock?.discardRasters();clock?.faces.removeAll()
    }
    @objc func woke(){
        let screens=NSScreen.screens.compactMap { $0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber }
        displaySleeping = !screens.isEmpty && screens.allSatisfy{CGDisplayIsAsleep($0.uint32Value) != 0}
        if !activitySuspended {tick()}
    }
    @objc private func sessionChanged(_ n:Notification) {
        sessionInactive=n.name==NSWorkspace.sessionDidResignActiveNotification
        updateSessionSuspension()
    }
    @objc private func lockChanged(_ n:Notification) {
        sessionLocked=n.name.rawValue=="com.apple.screenIsLocked"
        updateSessionSuspension()
    }
    private func updateSessionSuspension() {
        let next=sessionInactive || sessionLocked
        guard next != sessionSuspended else{return}
        sessionSuspended=next
        if next {suspendContent()} else if !activitySuspended {tick()}
    }
    @objc func contentVisibilityChanged() {
        guard !activitySuspended else{return}
        if !panelVisible {weatherTargetsChanged()}
        if contentVisible {tick()}
        else {
            refreshMotion()
            // Do not keep resetting a pending short maintenance timer on each
            // duplicate occlusion notification; shorten a coarse timer only
            // when a newly hidden panel has something to age out.
            if timer?.isValid != true || (warmCachePending && (timer?.fireDate.timeIntervalSinceNow ?? 0)>60) {scheduleMinuteTick()}
        }
    }
    @objc func refitScreen() { resize(to:preferredWidth,anchor:panel.frame,saveWidth:false) }
    @objc func position() {
        guard panel != nil else { return }
        let visible = NSScreen.screens.map { $0.visibleFrame }
        if settings.object(forKey: "x") != nil {
            let origin = NSPoint(x: settings.double(forKey: "x"), y: settings.double(forKey: "y"))
            let rect = NSRect(origin: origin, size: panel.frame.size)
            if let screen = visible.first(where: { $0.intersection(rect).width > 140 && $0.intersection(rect).height > 80 }) {
                panel.setFrameOrigin(NSPoint(x: max(screen.minX, min(origin.x, screen.maxX-panel.frame.width)), y: max(screen.minY, min(origin.y, screen.maxY-panel.frame.height))))
                return
            }
        }
        guard let screen = NSScreen.main?.visibleFrame ?? visible.first else { return }
        var origin = NSPoint(x: screen.minX+30, y: screen.maxY-panel.frame.height-235)
        if !visible.contains(where: { $0.contains(NSRect(origin:origin,size:panel.frame.size)) }) {
            origin.x=max(screen.minX,min(origin.x,screen.maxX-panel.frame.width))
            origin.y=max(screen.minY,min(origin.y,screen.maxY-panel.frame.height))
        }
        panel.setFrameOrigin(origin)
    }
    private func savePanelOrigin() {
        settings.set(panel.frame.minX, forKey: "x")
        settings.set(panel.frame.minY, forKey: "y")
    }
    func windowDidMove(_ notification: Notification) { savePanelOrigin() }
    func applyLevel() { panel.level = settings.bool(forKey: "float") ? .floating : NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow))+1) }
    func locationsMenu() -> NSMenu {
        let menu = NSMenu(title: W.t("选择时区"))
        menu.autoenablesItems = false
        let selected = clock.selectedLocations
        let all = NSMenuItem(title:W.t("全选"),action:#selector(selectAllLocations),keyEquivalent:"")
        all.target=self; all.isEnabled = selected.count < locations.count; menu.addItem(all)
        let reset = NSMenuItem(title:W.t("恢复默认六地"),action:#selector(resetLocations),keyEquivalent:"")
        reset.target=self; reset.isEnabled = selected != defaultClockLocations; menu.addItem(reset)
        menu.addItem(.separator())
        for index in Places.ordered(W.ui) {
            let item = NSMenuItem(title: W.label(index,W.ui), action: #selector(toggleLocation(_:)), keyEquivalent: "")
            item.target = self; item.tag = index
            item.state = selected.contains(index) ? .on : .off
            item.isEnabled = selected.count > 1 || !selected.contains(index)
            menu.addItem(item)
        }
        menu.addItem(.separator())
        let mode = NSMenuItem(title: W.t("太平洋时间模式"), action:nil, keyEquivalent:"")
        let options = NSMenu()
        for (tag,title) in [W.t("固定 PST")+" (UTC−8)",W.t("跟随加州夏令时")+" (PST / PDT)"].enumerated() {
            let item = NSMenuItem(title:title,action:#selector(changePacific(_:)),keyEquivalent:"")
            item.target=self; item.tag=tag
            item.state = settings.bool(forKey:pacificModeKey) == (tag == 1) ? .on : .off
            options.addItem(item)
        }
        mode.submenu=options; menu.addItem(mode)
        return menu
    }
    @objc func showLocationsMenu(_ sender: NSButton) {
        activePopover?.close()
        if cityPicker == nil {
            let picker=CityPicker(self);cityPicker=picker
            NotificationCenter.default.addObserver(self,selector:#selector(contentVisibilityChanged),name:NSWindow.didChangeOcclusionStateNotification,object:picker.panel)
        }
        cityPicker?.present()
    }
    @objc func toggleLocation(_ sender: NSMenuItem) {
        var selected = clock.selectedLocations
        if selected.remove(sender.tag) == nil { selected.insert(sender.tag) }
        setLocations(selected)
    }
    @objc func changePacific(_ item:NSMenuItem) {
        let automatic = item.tag == 1
        settings.set(automatic,forKey:pacificModeKey)
        locations[4] = pacificLocation(automatic:automatic)
        activePopover?.close()
        zoneButtons[4].setAccessibilityLabel("旧金山 · " + locations[4].title + "，点击解释时区")
        clock.now = Date()
        layoutContent()
        updateClockAccessibility()
        if cityPicker?.panel.isVisible == true { cityPicker?.refresh() }
    }
    @objc func selectAllLocations() { setLocations(Set(locations.indices)) }
    @objc func resetLocations() { setLocations(defaultClockLocations) }
    func setLocations(_ selected: Set<Int>) {
        guard !selected.isEmpty, selected.isSubset(of:locations.indices), selected != clock.selectedLocations else { return }
        activePopover?.close()
        let added=selected.subtracting(clock.selectedLocations)
        endScrolling()
        if added.count==1,let i=added.first {pendingAnchor = .reveal(i)}
        else if added.isEmpty {pendingAnchor=currentAnchor(keeping:selected)}
        let kept = clock.manualOrder.filter { selected.contains($0) }
        clock.manualOrder = kept + selected.subtracting(kept).sorted()
        settings.set(clock.manualOrder.map { photoRegionKeys[$0] },forKey:"clockOrder")
        clock.selectedLocations = selected
        clock.now = Date()
        clock.prunePhotos()
        settings.set(selected.sorted().map { photoRegionKeys[$0] }, forKey: clockLocationSettingsKey)
        resize(to: preferredWidth, anchor: panel.frame, saveWidth: false)
        updateClockAccessibility()
        if cityPicker?.panel.isVisible == true { cityPicker?.refresh() }
    }
    func menu() -> NSMenu {
        let menu = NSMenu()
        let about = NSMenuItem(title: ClockAbout.menuTitle, action: #selector(showClockAbout), keyEquivalent: "")
        about.target = self
        about.image = NSImage(systemSymbolName:"info.circle",accessibilityDescription:nil)
        menu.addItem(about)
        let updates = NSMenuItem(title: ClockAbout.checkTitle, action: #selector(checkForUpdates), keyEquivalent: "")
        updates.target = self
        updates.image = NSImage(systemSymbolName:"arrow.triangle.2.circlepath",accessibilityDescription:nil)
        menu.addItem(updates)
        menu.addItem(.separator())
        let picker = NSMenuItem(title: W.t("选择时区"), action: nil, keyEquivalent: "")
        picker.submenu = locationsMenu(); menu.addItem(picker); menu.addItem(.separator())
        func add(_ title: String, action: Selector, checked: Bool? = nil) {
            let item = NSMenuItem(title: W.t(title), action: action, keyEquivalent: ""); item.target = self
            if let checked = checked { item.state = checked ? .on : .off }; menu.addItem(item)
        }
        menu.sub(W.t("桌面布局"),designMenu())
        menu.sub(W.t("界面语言"),languageMenu(interface:true))
        menu.sub(W.t("卡片语言"),languageMenu())
        #if !BASIC
        if W.hasTools {add("时钟工具",action:#selector(launchTools))}
        if W.enabled("formats") {menu.sub(W.t("时间与温度"),formatMenu())}
        menu.sub(W.t("增强功能"),extrasMenu())
        addMotionControls(to:menu)
        #endif
        menu.addItem(.separator())
        add("彩色风 · 地标剪影", action: #selector(useColorStyle), checked: !clock.photoStyle)
        add("写实风 · 自动昼夜", action: #selector(usePhotoStyle), checked: clock.photoStyle)
        menu.addItem(.separator())
        add("置于所有窗口上方", action: #selector(toggleFloat), checked: settings.bool(forKey: "float"))
        add("登录时自动启动", action: #selector(toggleLogin), checked: FileManager.default.fileExists(atPath: agentURL.path))
        add(W.t("天气来源")+" · Open-Meteo", action: #selector(weatherSource))
        add("节日来源与说明", action: #selector(holidaySource))
        #if !BASIC
        add("城市摄影与许可", action: #selector(photoCredits))
        #endif
        add("更新日志", action: #selector(showReleaseNotes))
        add("恢复默认大小", action: #selector(resetSize))
        add("恢复默认位置", action: #selector(resetPosition)); menu.addItem(.separator()); add("退出世界时钟", action: #selector(quit))
        return menu
    }
    @objc func holidaySource() {
        if let url=Bundle.main.url(forResource:"节日来源与说明",withExtension:"txt") { NSWorkspace.shared.open(url) }
    }
    @objc func weatherSource() { NSWorkspace.shared.open(URL(string:"https://open-meteo.com/")!) }
    @objc func photoCredits() {
        if let url=Bundle.main.url(forResource:"城市摄影与许可",withExtension:"txt") { NSWorkspace.shared.open(url) }
    }
    @MainActor @objc func checkForUpdates() {
        showClockAbout()
        AppUpdater.shared.check()
    }
    @objc func resetSize() {resize(to:336,anchor:panel.frame)}
    @objc func useColorStyle() { settings.set("color",forKey:"backgroundStyle");clock.photoStyle=false;clock.prunePhotos();clock.needsDisplay=true;refreshMotion() }
    @objc func usePhotoStyle() { settings.set("photo",forKey:"backgroundStyle");clock.photoStyle=true;clock.needsDisplay=true;refreshMotion() }
    @objc func toggleFloat() { settings.set(!settings.bool(forKey: "float"), forKey: "float"); applyLevel(); panel.orderFrontRegardless() }
    @objc func resetPosition() { settings.removeObject(forKey: "x"); settings.removeObject(forKey: "y"); position(); panel.orderFrontRegardless() }
    @objc func toggleLogin() {
        do {
            if FileManager.default.fileExists(atPath: agentURL.path) { try FileManager.default.removeItem(at: agentURL) }
            else {
                let plist: [String: Any] = ["Label": "local.brazil.desktop-clock", "ProgramArguments": ["/usr/bin/open", "-g", Bundle.main.bundleURL.path], "RunAtLoad": true]
                try FileManager.default.createDirectory(at: agentURL.deletingLastPathComponent(), withIntermediateDirectories: true)
                try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0).write(to: agentURL, options: .atomic)
            }
        } catch { let a = NSAlert(); a.messageText = W.t("登录时自动启动"); a.informativeText = error.localizedDescription; a.runModal() }
    }
    @objc func quit() { NSApp.terminate(nil) }
    func capture(_ path: String) {
        guard let content = panel.contentView, let bitmap = content.bitmapImageRepForCachingDisplay(in: content.bounds) else { return }
        content.cacheDisplay(in: content.bounds, to: bitmap)
        if let data = bitmap.representation(using: .png, properties: [:]) { try? data.write(to: URL(fileURLWithPath: path)) }
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        let report: [String: Any] = ["layoutVersion":version,"holidayDataLoaded":HolidayCatalog.shared != nil,"holidayLabels":Dictionary(uniqueKeysWithValues:locations.indices.map { (String($0),HolidayCatalog.notice(for:$0,at:clock.now)?.title ?? "") }),"weatherLoaded":clock.weather.count,"weatherCelsius":Dictionary(uniqueKeysWithValues:clock.weather.map{(String($0.key),$0.value.temperature)}),"backgroundStyle":clock.photoStyle ? "photo" : "color", "photoBackgroundAssets": clock.photoAssets.count, "currentDayParts":locations.indices.map{clock.photoSlot(for:$0)?.rawValue ?? clock.photoDayPart(for:$0).rawValue}, "desktopActive": clock.desktopActive, "locations": clock.orderedLocations.map { locations[$0] }.map { ["title": $0.title, "season":$0.season(at:clock.now), "zone": $0.zone.identifier, "utc": $0.offset(at: clock.now), "relativeToShenzhen": $0.relative(at: clock.now), "abbreviation": $0.abbreviation(at: clock.now), "time": $0.time.string(from: clock.now), "date": $0.date.string(from: clock.now)] }, "visible": panel.isVisible, "firstBrazilTime": firstTick.map { brazilTime.string(from: $0) } ?? "", "currentBrazilTime": brazilTime.string(from: clock.now), "elapsedSeconds": clock.now.timeIntervalSince(firstTick ?? clock.now), "tickCount": tickCount, "x": panel.frame.minX, "y": panel.frame.minY, "width": panel.frame.width, "height": panel.frame.height]
        if let data = try? JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]) {
            try? data.write(to: URL(fileURLWithPath: path).deletingPathExtension().appendingPathExtension("json"))
        }
    }
}
#if WIDGET_CHECKS
runClockCommandLineChecks()
#endif
let app = NSApplication.shared; app.setActivationPolicy(.accessory)
let controller = ClockController(); app.delegate = controller; app.run()
