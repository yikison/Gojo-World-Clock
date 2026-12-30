import Cocoa

extension ClockController {
    func makeClockTools(_ index: Int) -> NSViewController {
        ClockToolsController(index: index, cities: clock.orderedLocations, now: clock.now)
    }

    func showClockTools(_ index: Int) {
        activePopover?.close()
        let content = makeClockTools(index)
        let popover = NSPopover()
        popover.behavior = .transient;popover.animates = !ClockGlass.still
        popover.contentViewController = content
        activePopover = popover
        let anchor = zoneButtons.indices.contains(index) && !zoneButtons[index].isHidden
            && zoneButtons[index].window != nil ? zoneButtons[index] : clock!
        popover.show(relativeTo: anchor.bounds, of: anchor, preferredEdge: .maxX)
    }
}

private enum ToolsCopy {
    static let strings: [String:[String:String]] = {
        guard let url = Bundle.main.url(forResource: "ClockTools", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [:] }
        return (try? JSONDecoder().decode([String:[String:String]].self, from: data)) ?? [:]
    }()
    static func text(_ key: String) -> String {
        strings[W.ui]?[key] ?? strings["en"]?[key] ?? key
    }
}

private func trTool(_ key: String) -> String { ToolsCopy.text(key) }

enum ClockToolsTime {
    static func calendar(_ i: Int) -> Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = locations[i].zone
        return cal
    }

    static func difference(_ i: Int, _ ref: Int, _ instant: Date) -> String {
        let m = (locations[i].zone.secondsFromGMT(for: instant)
                 - locations[ref].zone.secondsFromGMT(for: instant)) / 60
        let sign = m == 0 ? "" : m < 0 ? "−" : "+"
        return sign + String(format: "%d:%02d", abs(m)/60, abs(m)%60)
    }

    // Intersect actual dates instead of offsets. A local working day may lie on
    // a different date, and a zone can switch offsets within the search week.
    static func overlap(_ cities: [Int], from now: Date) -> DateInterval? {
        let until = now.addingTimeInterval(7 * 86400)
        var candidates = [DateInterval(start: now.addingTimeInterval(-86400), end: until.addingTimeInterval(86400))]
        guard !cities.isEmpty else { return nil }
        for i in cities {
            let cal = calendar(i)
            let start = cal.startOfDay(for: now)
            var matches = [DateInterval]()
            for n in 0...7 {
                guard let day = cal.date(byAdding: .day, value: n, to: start),
                      (2...6).contains(cal.component(.weekday, from: day)),
                      let a = cal.date(bySettingHour: 9, minute: 0, second: 0, of: day),
                      let b = cal.date(bySettingHour: 18, minute: 0, second: 0, of: day),
                      b > now, a < until else { continue }
                for window in candidates {
                    let left = max(a, window.start), right = min(b, window.end)
                    if left < right && right > now && left < until {
                        matches.append(DateInterval(start: left, end: right))
                    }
                }
            }
            if matches.isEmpty { return nil }
            candidates = matches
        }
        return candidates.first
    }

    // Use the same apparent horizon as the day/night artwork. Search the local
    // day, including 23/25-hour days, then refine each crossing to one second.
    static func sunlight(_ i: Int, on date: Date) -> (rise: Date?, set: Date?) {
        guard let day = calendar(i).dateInterval(of: .day, for: date) else { return (nil, nil) }
        let place = locations[i]
        func light(_ t: Date) -> Bool {
            ClockDayPart.daylightFraction(t, latitude: place.latitude, longitude: place.longitude) != nil
        }
        var rise: Date?, set: Date?
        var t = day.start, wasLight = light(t)
        while t < day.end {
            let next = min(day.end, t.addingTimeInterval(900))
            let isLight = light(next)
            if isLight != wasLight {
                var lo = t, hi = next
                while hi.timeIntervalSince(lo) > 1 {
                    let mid = lo.addingTimeInterval(hi.timeIntervalSince(lo) / 2)
                    if light(mid) == wasLight { lo = mid } else { hi = mid }
                }
                if isLight { rise = hi } else { set = hi }
            }
            t = next
            wasLight = isLight
        }
        return (rise, set)
    }

    static func nextChange(_ i: Int, after date: Date) -> Date? {
        let zone = locations[i].zone
        var cursor = date
        while let change = zone.nextDaylightSavingTimeTransition(after: cursor), change > cursor,
              change.timeIntervalSince(date) <= 366 * 86400 {
            if zone.secondsFromGMT(for: change.addingTimeInterval(-1)) != zone.secondsFromGMT(for: change) {
                return change
            }
            cursor = change
        }
        return nil
    }
}

private final class ToolsSurface: NSView {
    var header:CGFloat=0
    var referenceRow:NSRect?
    override func draw(_ dirtyRect:NSRect) {
        if let referenceRow {
            ClockGlass.accentInk.withAlphaComponent(ClockGlass.dark ? 0.14:0.08).setFill()
            NSBezierPath(roundedRect:referenceRow,xRadius:7,yRadius:7).fill()
        }
        guard header>0 else{return}
        let tint=NSColor.controlBackgroundColor
        let opacity:CGFloat=ClockGlass.solid ? 1:0.87
        NSGradient(starting:tint.withAlphaComponent(opacity),ending:NSColor.windowBackgroundColor.withAlphaComponent(opacity))?.draw(in:bounds,angle:90)
        ClockGlass.lens(NSRect(x:8,y:6,width:bounds.width-16,height:header-14),radius:17)
    }
    override var isFlipped: Bool { true }

    @discardableResult func put<T: NSView>(_ v: T, _ x: CGFloat, _ y: CGFloat,
                                           _ width: CGFloat, _ height: CGFloat) -> T {
        v.frame = NSRect(x: x, y: y, width: width, height: height)
        addSubview(v)
        return v
    }

    @discardableResult func label(_ text: String, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat,
                                  size: CGFloat = 13, bold: Bool = false, subtle: Bool = false,
                                  align: NSTextAlignment = .left, digits: Bool = false) -> NSTextField {
        let field = NSTextField(labelWithString: text)
        field.font = digits ? .monospacedDigitSystemFont(ofSize: size, weight: bold ? .medium : .regular)
                            : .systemFont(ofSize: size, weight: bold ? .semibold : .regular)
        field.textColor = subtle ? ClockGlass.detailInk : .labelColor
        field.alignment = align
        field.lineBreakMode = .byTruncatingTail
        field.usesSingleLineMode = true
        if field.intrinsicContentSize.width > w { field.toolTip = text }
        return put(field, x, y, w, ceil(size * 1.4) + 3)
    }

    func line(_ y: CGFloat) {
        let rule = NSBox()
        rule.boxType = .separator
        put(rule, 0, y, bounds.width, 1)
    }

    @discardableResult func note(_ text: String, at y: CGFloat, size: CGFloat = 13, subtle: Bool = false) -> CGFloat {
        let field = NSTextField(wrappingLabelWithString: text)
        field.font = .systemFont(ofSize: size)
        field.textColor = subtle ? ClockGlass.detailInk : .labelColor
        let h = ceil(field.cell!.cellSize(forBounds: NSRect(x: 0, y: 0, width: bounds.width, height: 2000)).height) + 2
        put(field, 0, y, bounds.width, h)
        return y + h
    }

    func list(y: CGFloat, height: CGFloat) -> ToolsSurface {
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        put(scroll, 0, y, bounds.width, height)
        let doc = ToolsSurface(frame: NSRect(x: 0, y: 0, width: bounds.width - 16, height: height))
        scroll.documentView = doc
        return doc
    }
}

private final class ToolDay: NSButton {
    var chosen = false
    var marked = false
    override func draw(_ dirtyRect: NSRect) {
        if chosen || isHighlighted {
            ClockGlass.lens(bounds.insetBy(dx:4,dy:1),radius:15,tint:chosen ? ClockGlass.ocean:.quaternaryLabelColor,active:chosen)
        }
        let color = chosen ? NSColor.white : .labelColor
        let attrs: [NSAttributedString.Key: Any] = [.foregroundColor: color,
            .font: NSFont.monospacedDigitSystemFont(ofSize: 13, weight: marked || chosen ? .semibold : .regular)]
        let s = title as NSString, size = s.size(withAttributes: attrs)
        s.draw(at: NSPoint(x: floor(bounds.midX - size.width/2), y: floor(bounds.midY - size.height/2) - 2),
               withAttributes: attrs)
        if marked {
            (chosen ? color : NSColor.systemOrange).setFill()
            NSBezierPath(ovalIn: NSRect(x: bounds.midX - 2, y: bounds.height - 8, width: 4, height: 4)).fill()
        }
    }
}

final class ClockToolsController: NSViewController {
    private let cities: [Int]
    private var reference: Int
    private var bankCity: Int
    private var peer = -1
    private var base: Date
    private var preview: Date?
    private var date: Date { preview ?? base }
    private var selectedDay: Date?
    private var renderedDay: Date?
    private var calendar: Calendar { ClockToolsTime.calendar(reference) }
    private let root = ToolsSurface(frame: NSRect(x: 0, y: 0, width: 472, height: 572))
    private let body = ToolsSurface(frame: .zero)
    private let tabs = GlassSegments()
    private var pages = [String]()
    private var refDate = NSTextField(), refTime = NSTextField(), shift = NSTextField()
    private let slider = NSSlider()
    private var reset = NSButton()
    private var timer: Timer?
    private var rows: [(Int, NSTextField, NSTextField, NSTextField?)] = []
    private var workResult: NSTextField?
    private var allCities: [Int] { cities + Places.ordered(W.ui).filter { !cities.contains($0) } }
    private let brazil = ["brazil", "rio", "brasilia"].compactMap { photoRegionKeys.firstIndex(of: $0) }
    private var page: String { pages.indices.contains(tabs.selectedSegment) ? pages[tabs.selectedSegment] : "" }

    init(index: Int, cities: [Int], now: Date) {
        self.cities = cities
        reference = locations.indices.contains(index) ? index : (cities.first ?? 0)
        bankCity = brazil.contains(index) ? index : (brazil.first ?? 1)
        base = now
        super.init(nibName: nil, bundle: nil)
        if ["timeline", "offset", "overlap"].contains(where: { W.enabled($0) }) { pages.append("compare") }
        if W.enabled("calendar") { pages.append("calendar") }
        if ["sun", "dst", "bank"].contains(where: { W.enabled($0) }) { pages.append("details") }
        loadContent()
    }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidAppear() {
        super.viewDidAppear()
        schedule()
    }
    override func viewDidDisappear() {
        timer?.invalidate()
        timer = nil
        super.viewDidDisappear()
    }

    private func schedule() {
        timer?.invalidate()
        guard preview == nil, view.window != nil, !pages.isEmpty else { return }
        let delay = 60.05 - Date().timeIntervalSince1970.truncatingRemainder(dividingBy: 60)
        timer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            guard let self = self else { return }
            self.base = Date()
            self.update()
            self.schedule()
        }
    }

    private func menu(_ indices: [Int], selection: Int, label: String, action: Selector) -> NSPopUpButton {
        let button = NSPopUpButton(frame: .zero, pullsDown: false)
        button.isBordered=false
        button.font = .systemFont(ofSize:14,weight:.semibold)
        button.contentTintColor = .labelColor
        button.setAccessibilityLabel(trTool(label))
        for i in indices {
            let item = NSMenuItem(title: i < 0 ? trTool("all") : W.city(i, W.ui), action: nil, keyEquivalent: "")
            item.tag = i
            button.menu?.addItem(item)
        }
        button.selectItem(withTag: selection)
        button.target = self
        button.action = action
        return button
    }

    private func loadContent() {
        view = root
        guard !pages.isEmpty else {
            root.setFrameSize(NSSize(width: 320, height: 64))
            root.label(trTool("off"), 12, 22, 296, align: .center)
            return
        }
        root.label(trTool("reference"), 24, 15, 217, size: 12, subtle: true)
        root.put(menu(allCities, selection: reference, label: "reference", action: #selector(changeReference)),
                 20, 34, 218, 28)
        refDate = root.label("", 238, 15, 212, size: 12, subtle: true, align: .right)
        refTime = root.label("", 236, 30, 212, size: 27, bold: true, align: .right, digits: true)
        var y: CGFloat = 74
        refTime.textColor = .labelColor
        if W.enabled("timeline") {
            slider.minValue = -96
            slider.maxValue = 96
            slider.doubleValue = 0
            slider.isContinuous = true
            slider.target = self
            slider.action = #selector(scrub)
            slider.setAccessibilityLabel(trTool("shift"))
            slider.trackFillColor = .controlAccentColor
            root.put(slider, 22, y, 311, 24)
            reset = GlassButton(title: trTool("now"), target: self, action: #selector(now))
            reset.isBordered=false;reset.font = .systemFont(ofSize:12,weight:.semibold)
            root.put(reset, 340, y - 2, 114, 31)
            root.label("−24:00", 18, y + 24, 74, size: 11, subtle: true, digits: true)
            shift = root.label("", 88, y + 24, 178, size: 11, bold: true, align: .center, digits: true)
            root.label("+24:00", 268, y + 24, 70, size: 11, subtle: true, align: .right, digits: true)
            y += 56
        }
        root.header=y
        tabs.segmentDistribution = .fillEqually
        tabs.segmentCount = pages.count
        tabs.trackingMode = .selectOne
        tabs.target = self
        tabs.action = #selector(switchPage)
        for (i, key) in pages.enumerated() {
            tabs.setLabel(trTool(key), forSegment: i)
            tabs.setToolTip(trTool(key),forSegment:i)
        }
        tabs.selectedSegment = 0
        if pages.count > 1 {
            root.put(tabs, 14, y, 444, 35)
            y += 50
        } else {
            root.line(y)
            y += 12
        }
        if pages == ["details"] {
            let rows = (W.enabled("bank") ? 184 : 0) + (W.enabled("dst") ? 96 : 0) + (W.enabled("sun") ? 73 : 0)
            root.setFrameSize(NSSize(width: 472, height: min(572, y + CGFloat(rows) + 14)))
        }
        root.put(body, 18, y, 436, root.bounds.height - y - 14)
        switchPage()
    }

    @objc private func changeReference(_ sender: NSPopUpButton) {
        reference = sender.selectedTag()
        if brazil.contains(reference) { bankCity = reference }
        if peer == reference { peer = -1 }
        selectedDay = nil
        switchPage()
    }

    @objc private func switchPage() {
        rows.removeAll()
        workResult = nil
        renderedDay = nil
        body.subviews.forEach { $0.removeFromSuperview() }
        if page == "compare" { buildComparison() }
        update()
    }

    @objc private func scrub() {
        let steps = Int(slider.doubleValue.rounded())
        guard steps != 0 else { now(); return }
        let quarter = floor(base.timeIntervalSince1970 / 900)
        let step = Double(steps) + (steps < 0 && base.timeIntervalSince1970 > quarter * 900 ? 1 : 0)
        let target = abs(steps) == 96 ? base.addingTimeInterval(Double(steps) * 900)
                                    : Date(timeIntervalSince1970: (quarter + step) * 900)
        guard target != preview else { return }
        timer?.invalidate()
        preview = target
        selectedDay = nil
        update()
    }

    @objc private func now() {
        slider.doubleValue = 0
        base = Date()
        preview = nil
        selectedDay = nil
        update()
        schedule()
    }

    private func update() {
        let zone = locations[reference].zone
        refDate.stringValue = formatter("yyyy-MM-dd", zone: zone).string(from: date)
            + "  ·  " + locations[reference].offset(at: date)
        if reference == 4 && zone.identifier != "America/Los_Angeles" { refDate.stringValue += " PST" }
        refTime.stringValue = W.time(reference, date, W.lang(reference))
        if W.enabled("timeline") {
            reset.isEnabled = preview != nil || selectedDay != nil
            let minutes = Int(floor(date.timeIntervalSince1970 / 60) - floor(base.timeIntervalSince1970 / 60))
            let delta = (minutes < 0 ? "−" : "+") + String(format: "%d:%02d", abs(minutes)/60, abs(minutes)%60)
            shift.stringValue = preview == nil ? trTool("shift") : trTool("preview") + "  " + delta
            slider.setAccessibilityValue(shift.stringValue)
        }
        switch page {
        case "compare":
            for (i, day, time, offset) in rows {
                let pattern = ["pt-BR", "es", "it", "fr", "ru", "de", "ar"].contains(W.ui) ? "dd/MM" : "MM/dd"
                day.stringValue = formatter(pattern, zone: locations[i].zone).string(from: date)
                time.stringValue = W.time(i, date, W.lang(i))
                offset?.stringValue = ClockToolsTime.difference(i, reference, date)
            }
            updateWork()
        case "calendar":
            let day = selectedDay ?? date
            if renderedDay.map({ calendar.isDate($0, inSameDayAs: day) }) != true {
                renderedDay = day
                buildCalendar()
            }
        case "details":
            if renderedDay.map({calendar.isDate($0,inSameDayAs:date) && ClockToolsTime.calendar(bankCity).isDate($0,inSameDayAs:date)}) != true {
                renderedDay=date;buildDetails()
            }
        default: break
        }
    }

    private func buildComparison() {
        var top: CGFloat = 0
        let others = cities.filter { $0 != reference }
        if W.enabled("overlap") {
            let icon=NSImageView(image:NSImage(systemSymbolName:"person.2.fill",accessibilityDescription:nil)!)
            icon.contentTintColor = ClockGlass.accentInk
            body.put(icon,0,3,22,20)
            body.label(trTool("overlap"), 26, 4, 191, size: 13, bold: true)
            let menu = menu([-1] + others, selection: peer, label: "overlap", action: #selector(changePeer))
            menu.isEnabled = !others.isEmpty
            body.put(menu, 219, 0, 217, 27)
            workResult = body.label("", 0, 33, 434, size: 14, bold: true, digits: true)
            top = max(86, body.note(trTool("work"), at: 59, size: 12, subtle: true) + 10)
            body.line(top)
            top += 12
        }
        let offset = W.enabled("offset")
        let timeX: CGFloat = offset ? 200 : 290
        body.label(trTool("city"), 0, top, 106, size: 12, subtle: true)
        body.label(trTool("local"), timeX - 51, top, 180, size: 12, subtle: true, align: .right)
        if offset {
            body.label(trTool("offset"), 331, top, 90, size: 12, subtle: true, align: .right)
        }
        top += 23
        let list = body.list(y: top, height: body.bounds.height - top)
        let order = cities.contains(reference) ? cities : [reference] + cities
        let rowHeight: CGFloat = 37
        for (j, i) in order.enumerated() {
            let y = CGFloat(j) * rowHeight
            let current = i == reference
            let pst = i == 4 && locations[i].zone.identifier != "America/Los_Angeles" ? " · PST" : ""
            let city = list.label((clockCities.isEmpty ? "":clockCities[i].flag+"  ")+W.city(i, W.lang(i)) + pst, 0, y + 6, timeX - 59, bold: current)
            let day = list.label("", timeX - 56, y + 7, 56, size: 12, subtle: true, align: .right, digits: true)
            let hour = list.label("", timeX, y + 4, 129, size: 16, bold: true, align: .right, digits: true)
            let diff = offset ? list.label("", 334, y + 6, 87, align: .right, digits: true) : nil
            if current {
                list.referenceRow=NSRect(x:0,y:y,width:list.bounds.width,height:rowHeight-2)
                city.textColor = ClockGlass.accentInk
                hour.textColor = ClockGlass.accentInk
                city.setAccessibilityHelp(trTool("reference"))
            }
            if j > 0 { list.line(y - 2) }
            rows.append((i, day, hour, diff))
        }
        list.setFrameSize(NSSize(width: list.bounds.width, height: rowHeight * CGFloat(order.count)))
        if let row = order.firstIndex(of: reference) {
            list.scrollToVisible(NSRect(x: 0, y: CGFloat(row) * rowHeight, width: list.bounds.width, height: rowHeight))
        }
    }

    @objc private func changePeer(_ sender: NSPopUpButton) {
        peer = sender.selectedTag()
        updateWork()
    }

    private func updateWork() {
        guard let result = workResult else { return }
        let indices = [reference] + (peer < 0 ? cities.filter { $0 != reference } : [peer])
        if indices.count < 2 {
            result.stringValue = trTool("one")
        } else if let match = ClockToolsTime.overlap(indices, from: date) {
            let zone = locations[reference].zone
            let stamp = formatter("yyyy-MM-dd", zone: zone).string(from: match.start)
            result.stringValue = stamp + "   " + W.time(reference, match.start, W.lang(reference))
                + " – " + W.time(reference, match.end, W.lang(reference))
        } else {
            result.stringValue = trTool("none")
        }
    }

    private func buildCalendar() {
        body.subviews.forEach { $0.removeFromSuperview() }
        let day = selectedDay ?? date
        let cal = calendar
        guard let month = cal.dateInterval(of: .month, for: day),
              let count = cal.range(of: .day, in: .month, for: day)?.count else { return }
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: ToolsCopy.strings[W.ui] != nil ? W.ui : "en")
        fmt.calendar = cal
        fmt.timeZone = cal.timeZone
        fmt.setLocalizedDateFormatFromTemplate("yMMMM")
        body.label(fmt.string(from: day), 58, 2, 320, size: 15, bold: true, align: .center)
        for delta in [-1, 1] {
            let title = trTool(delta < 0 ? "previous" : "next")
            let button = GlassButton(image: NSImage(systemSymbolName: delta < 0 ? "chevron.left" : "chevron.right",
                                                 accessibilityDescription: title)!,
                                  target: self, action: #selector(monthShift))
            button.tag = delta
            button.isBordered=false;button.imagePosition = .imageOnly
            button.toolTip = title
            body.put(button, delta < 0 ? 0 : 396, 0, 40, 26)
        }
        let width: CGFloat = 62
        let symbols = fmt.shortStandaloneWeekdaySymbols ?? []
        let first = (cal.component(.weekday, from: month.start) + 5) % 7
        let events = HolidayCatalog.shared?.regions[photoRegionKeys[reference]]
        let stamp = formatter("yyyy-MM-dd", zone: cal.timeZone)
        for col in 0..<7 where symbols.count == 7 {
            body.label(symbols[(col+1)%7], CGFloat(col) * width, 31, width, size: 12, subtle: true, align: .center)
        }
        let weeks = (first + count + 6) / 7
        let height: CGFloat = weeks == 6 ? 31 : 35
        for n in 0..<count {
            guard let local = cal.date(byAdding: .day, value: n, to: month.start) else { continue }
            let key = stamp.string(from: local)
            let entries = events?[key] ?? []
            let dayButton = ToolDay(title: String(n+1), target: self, action: #selector(pickDay))
            dayButton.tag = n
            dayButton.chosen = cal.isDate(local, inSameDayAs: day)
            dayButton.marked = !entries.isEmpty
            dayButton.isBordered = false
            let hint = ([key] + entries.map { W.event($0, W.ui) }).joined(separator: " · ")
            dayButton.toolTip = hint
            dayButton.setAccessibilityLabel(hint)
            dayButton.setAccessibilitySelected(dayButton.chosen)
            body.put(dayButton, CGFloat((first+n)%7)*width, 50+CGFloat((first+n)/7)*height, width, height)
        }
        let top = 56 + height * CGFloat(weeks)
        body.line(top)
        let doc = body.list(y: top + 8, height: body.bounds.height - top - 8)
        let key = stamp.string(from: day)
        let year = cal.component(.year, from: day)
        let covered = HolidayCatalog.shared.map { ($0.startYear...$0.endYear).contains(year) } ?? false
        let names = (events?[key] ?? []).map { W.event($0, W.ui) }
        let title = names.isEmpty ? trTool(covered && events != nil ? "noEvents" : "unknown") : names.joined(separator: " · ")
        var bottom = doc.note(key + "   " + title, at: 0)
        if brazil.contains(reference) && W.enabled("bank") {
            let entries = events?[key] ?? []
            let prefix = entries.contains { $0.bank != nil } ? "" : trTool("bank") + " · "
            bottom = doc.note(prefix + bankText(entries), at: bottom + 3, size: 12)
        }
        bottom = doc.note(trTool("dots"), at: bottom + 4, size: 12, subtle: true)
        if !W.enabled("timeline") {
            let button = NSButton(title: trTool("now"), target: self, action: #selector(now))
            doc.put(button, 0, bottom + 6, 116, 28)
            bottom += 36
        }
        doc.setFrameSize(NSSize(width: doc.bounds.width, height: bottom))
    }

    @objc private func pickDay(_ sender: NSButton) {
        guard let month = calendar.dateInterval(of: .month, for: selectedDay ?? date) else { return }
        selectedDay = calendar.date(byAdding: .day, value: sender.tag, to: month.start)
        update()
    }

    @objc private func monthShift(_ sender: NSButton) {
        guard let month = calendar.dateInterval(of: .month, for: selectedDay ?? date) else { return }
        selectedDay = calendar.date(byAdding: .month, value: sender.tag, to: month.start)
        update()
    }

    private func bankText(_ entries: [ClockHoliday]) -> String {
        let bank = entries.filter { $0.bank != nil }
        var notes = bank.map { W.bank($0, W.ui) }.filter { !$0.isEmpty }
        let confirmed = bank.contains { !$0.estimated && ($0.bank == "银行休业" || $0.bank == "银行提前关门") }
        if notes.isEmpty || !confirmed { notes.append(trTool("branch")) }
        return notes.joined(separator: " · ")
    }

    private func buildDetails() {
        body.subviews.forEach { $0.removeFromSuperview() }
        let doc = body.list(y: 0, height: body.bounds.height)
        let zone = locations[reference].zone
        var y: CGFloat = 0
        if W.enabled("sun") {
            doc.label(trTool("sun"), 0, y, 417, size: 13, bold: true)
            let solar = ClockToolsTime.sunlight(reference, on: date)
            for (symbol, instant, x) in [("sunrise.fill", solar.rise, CGFloat(0)), ("sunset.fill", solar.set, CGFloat(215))] {
                let icon = NSImageView(image: NSImage(systemSymbolName: symbol, accessibilityDescription: nil)!)
                icon.contentTintColor = .systemOrange
                icon.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 19, weight: .medium)
                doc.put(icon, x, y + 22, 29, 27)
                let text = instant.map { W.time(reference, $0.addingTimeInterval(30), W.lang(reference)) } ?? "—"
                doc.label(text, x + 37, y + 22, 165, size: 18, bold: true, digits: true)
            }
            y += 61
            doc.line(y)
            y += 12
        }
        if W.enabled("dst") {
            doc.label(trTool("dst") + "   ·   " + zone.identifier, 0, y, 420, size: 13, bold: true)
            y += 24
            if let change = ClockToolsTime.nextChange(reference, after: date) {
                let before = change.addingTimeInterval(-60)
                let key = formatter("yyyy-MM-dd", zone: zone).string(from: change)
                let times = W.time(reference, before, W.lang(reference)) + " → " + W.time(reference, change, W.lang(reference))
                let offsets = locations[reference].offset(at: before) + " → " + locations[reference].offset(at: change)
                y = doc.note(key + "   " + times + "   ·   " + offsets, at: y)
            } else {
                y = doc.note(trTool("fixed"), at: y)
            }
            y += 11
            doc.line(y)
            y += 12
        }
        if W.enabled("bank") {
            doc.label(trTool("bank"), 0, y + 3, 221, size: 13, bold: true)
            doc.put(menu(brazil, selection: bankCity, label: "bank", action: #selector(changeBank)), 223, y, 196, 28)
            let key = formatter("yyyy-MM-dd", zone: locations[bankCity].zone).string(from: date)
            let region = photoRegionKeys[bankCity]
            let days = HolidayCatalog.shared?.regions[region] ?? [:]
            y = doc.note(key + "   " + bankText(days[key] ?? []), at: y + 34)
            if let next = HolidayCatalog.dates[region]?.first(where: {
                $0 > key && days[$0]?.contains(where: { $0.bank != nil }) == true
            }), let records = days[next] {
                y = doc.note(trTool("upcoming") + "   ·   " + next, at: y + 12, size: 12, subtle: true)
                let names = records.filter { $0.bank != nil }.map { W.event($0, W.ui) }
                y = doc.note(names.joined(separator: " · ") + "   " + bankText(records), at: y + 2)
            }
        }
        doc.setFrameSize(NSSize(width: doc.bounds.width, height: y + 8))
    }

    @objc private func changeBank(_ sender: NSPopUpButton) {
        bankCity = sender.selectedTag()
        buildDetails()
    }
}
