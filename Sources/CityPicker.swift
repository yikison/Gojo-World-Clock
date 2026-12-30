import Cocoa

private final class PickerSurface:NSView {
    override func draw(_ dirtyRect:NSRect) {
        let dark=ClockGlass.dark
        let a=dark ? NSColor(srgbRed:0.08,green:0.18,blue:0.25,alpha:1):NSColor(srgbRed:0.84,green:0.92,blue:1,alpha:1)
        let b=dark ? NSColor(white:0.105,alpha:1):NSColor(white:0.95,alpha:1)
        let opacity:CGFloat=ClockGlass.solid ? 1:0.73
        NSGradient(starting:a.withAlphaComponent(opacity),ending:b.withAlphaComponent(opacity))?.draw(in:bounds,angle:-55)
    }
}

private final class CityRow:NSTableCellView {
    var picked=false
    override func draw(_ dirtyRect:NSRect) {
        if picked {
            NSColor.systemBlue.withAlphaComponent(0.14).setFill()
            NSBezierPath(roundedRect:bounds.insetBy(dx:2,dy:2),xRadius:12,yRadius:12).fill()
        }
    }
}

final class CityPicker: NSObject, NSTableViewDataSource, NSTableViewDelegate, NSSearchFieldDelegate, NSWindowDelegate {
    unowned let owner: ClockController
    private var clock: ClockView { owner.clock }
    let panel: NSPanel
    let search = NSSearchField()
    let available = NSTableView(), chosen = NSTableView()
    let sort = GlassSegments(labels:["当地时间 ↑","手动拖动"], trackingMode:.selectOne, target:nil, action:nil)
    let count = NSTextField(labelWithString:"")
    let results = NSTextField(labelWithString:"")
    let pacific = NSButton(checkboxWithTitle:"旧金山跟随加州夏令时",target:nil,action:nil)
    private var matches = [Int](), selected = [Int]()
    private let dragType = NSPasteboard.PasteboardType("local.brazil.clock.city")

    let interfaceButton=GlassButton(), cardsButton=GlassButton(), more=GlassButton(), tool=GlassButton()
    let selectAll=GlassButton(), resetButton=GlassButton(), done=GlassButton(), stars=GlassButton(), groups=GlassButton()
    let hint=NSTextField(labelWithString:"")
    let groupName=NSTextField(), save=GlassButton(), cancel=GlassButton()
    var sheet:GlassPlate?
    var sheetKey=""
    var favoritesOnly=false
    var favorites:Set<String> {Set(owner.settings.stringArray(forKey:"world.stars") ?? [])}
    var savedGroups:[String:[String]] {owner.settings.dictionary(forKey:"world.groups") as? [String:[String]] ?? [:]}

    init(_ owner:ClockController) {
        self.owner=owner
        let screen=(owner.panel?.screen ?? NSScreen.main)?.visibleFrame.size ?? NSSize(width:860,height:700)
        let w=min(screen.width-16,880),h=min(screen.height-54,618)
        panel=NSPanel(contentRect:NSRect(x:0,y:0,width:w,height:h),styleMask:[.titled,.closable],backing:.buffered,defer:true)
        super.init()
        panel.isReleasedWhenClosed=false
        panel.isFloatingPanel=true
        panel.hidesOnDeactivate=false
        panel.delegate=self
        let root=PickerSurface(frame:panel.contentView!.bounds)
        panel.isOpaque=false
        panel.backgroundColor = .clear
        panel.titlebarAppearsTransparent=true
        let material=NSVisualEffectView(frame:root.bounds)
        material.blendingMode = .behindWindow;material.material = .sidebar;material.state = .active
        panel.contentView=material
        material.addSubview(root)
        for x in [CGFloat(10),w/2+4] {
            let plate=GlassPlate(frame:NSRect(x:x,y:56,width:w/2-14,height:h-120))
            root.addSubview(plate)
        }
        let width=(w-52)/2,right=width+36
        func put(_ view:NSView,_ x:CGFloat,_ y:CGFloat,_ width:CGFloat,_ height:CGFloat) {
            view.frame=NSRect(x:x,y:y,width:width,height:height)
            root.addSubview(view)
        }
        func button(_ b:NSButton,_ icon:String,_ a:Selector,_ x:CGFloat,_ y:CGFloat,_ length:CGFloat) {
            b.isBordered=false
            b.target=self;b.action=a
            b.image=NSImage(systemSymbolName:icon,accessibilityDescription:nil)
            b.imagePosition = .imageLeading
            b.imageScaling = .scaleProportionallyDown
            b.font = .systemFont(ofSize:12,weight:.medium)
            b.lineBreakMode = .byTruncatingTail
            put(b,x+3,y-1,length-6,34)
        }
        button(interfaceButton,"globe.americas.fill",#selector(language(_:)),12,h-46,width*0.47)
        button(cardsButton,"rectangle.stack.fill",#selector(language(_:)),12+width*0.47,h-46,width*0.55)
        button(groups,"folder.fill",#selector(groupMenu(_:)),right-5,h-46,width*0.41)
        button(tool,"clock.fill",#selector(openTools),right-5+width*0.41,h-46,width*0.47)
        button(more,"slider.horizontal.3",#selector(options(_:)),w-59,h-46,46)
        more.imagePosition = .imageOnly
        done.prominent=true;save.prominent=true
        groups.accent = .systemOrange;tool.accent = .systemTeal;cardsButton.accent = .systemIndigo
        interfaceButton.accent = .systemBlue
        search.controlSize = .large
        search.font = .systemFont(ofSize:13)
        search.delegate=self;search.sendsSearchStringImmediately=true
        put(search,22,h-107,width-50,32)
        button(stars,"star",#selector(toggleFilter),width-22,h-106,38)
        stars.isBordered=false;stars.imagePosition = .imageOnly
        count.font = .systemFont(ofSize:14,weight:.semibold)
        put(count,right+5,h-105,width*0.32,24)
        sort.target=self;sort.action = #selector(changeSort)
        sort.segmentStyle = .rounded
        sort.segmentDistribution = .fillEqually
        sort.font = .systemFont(ofSize:11.5)
        put(sort,right+width*0.31,h-107,width*0.68,32)
        for (field,x) in [(results,CGFloat(17)),(hint,right)] {
            field.textColor = .labelColor.withAlphaComponent(0.78)
            field.font = .systemFont(ofSize:11.5)
            field.lineBreakMode = .byTruncatingTail
            put(field,x+6,h-133,width-12,19)
        }
        for table in [available,chosen] {
            let scroll=NSScrollView()
            scroll.hasVerticalScroller=true
            scroll.borderType = .noBorder
            scroll.drawsBackground=false
            put(scroll,table === available ? 16 : right,62,width,h-198)
            table.headerView=nil;table.rowHeight=52;table.intercellSpacing = .zero
            table.selectionHighlightStyle = .none
            table.backgroundColor = .clear
            table.style = .plain
            let col=NSTableColumn(identifier:NSUserInterfaceItemIdentifier("city"))
            col.width=scroll.contentSize.width;table.addTableColumn(col)
            table.columnAutoresizingStyle = .lastColumnOnlyAutoresizingStyle
            table.delegate=self;table.dataSource=self;scroll.documentView=table;table.sizeLastColumnToFit()
        }
        chosen.registerForDraggedTypes([dragType])
        chosen.setDraggingSourceOperationMask(.move,forLocal:true)

        button(selectAll,"checkmark.circle",#selector(all),10,8,width*0.42)
        button(resetButton,"arrow.counterclockwise",#selector(reset),10+width*0.42,8,width*0.60)
        pacific.target=self;pacific.action = #selector(mode)
        pacific.font = .systemFont(ofSize:11)
        put(pacific,right,13,width-105,24)
        button(done,"",#selector(finish),w-108,8,96)
        done.image=nil;done.imagePosition = .noImage
        put(groupName,16,12,width-155,25)
        button(save,"checkmark",#selector(saveGroup),width-132,8,72)
        button(cancel,"xmark",#selector(cancelGroup),width-60,8,70)
        for b in [save,cancel] {b.imagePosition = .imageOnly}
        cancelGroup()
        refresh()
    }

    @objc func finish() { panel.performClose(nil) }
    func popup(_ m:NSMenu,_ b:NSButton) {m.popUp(positioning:nil,at:NSPoint(x:0,y:b.bounds.minY-3),in:b)}
    @objc func language(_ b:NSButton) {showSheet(b === interfaceButton ? "world.interface":"world.display")}
    @objc func openTools(){panel.orderOut(nil);owner.launchTools()}
    @objc func options(_ b:NSButton) {
        showSheet("settings")
    }
    @objc func cityOptions(_ b:NSButton) {
        let m=NSMenu()
        if owner.clock.design.style != .classic {
            m.addItem(owner.worldItem(W.t("主城"),owner.clock.design.style.prefix+"primary",photoRegionKeys[b.tag],owner.clock.design.primary==photoRegionKeys[b.tag]))
        }
        let languages=m.addItem(withTitle:W.t("卡片语言"),action:#selector(cityLanguage(_:)),keyEquivalent:"")
        languages.target=self;languages.tag=b.tag
        if W.enabled("formats"){m.sub(W.t("时间与温度"),owner.formatMenu(b.tag))}
        #if !BASIC
        if W.enabled("motion") {
            let opt=m.addItem(withTitle:W.t("城市动效"),action:#selector(ClockController.toggleMotionCity(_:)),keyEquivalent:"")
            opt.target=owner;opt.tag=b.tag;opt.state=owner.motionEnabled(b.tag) ? .on:.off
        }
        #endif
        if W.hasTools {
            let item=m.addItem(withTitle:W.t("时钟工具"),action:#selector(cityTool(_:)),keyEquivalent:"")
            item.target=self;item.tag=b.tag
        }
        popup(m,b)
    }
    @objc func cityLanguage(_ item:NSMenuItem) { showSheet("world.lang."+photoRegionKeys[item.tag]) }
    @objc func cityTool(_ item:NSMenuItem) {
        #if !BASIC
        panel.orderOut(nil);owner.showClockTools(item.tag)
        #endif
    }
    @objc func star(_ b:NSButton) {
        var set=favorites;let key=photoRegionKeys[b.tag]
        if set.remove(key)==nil {set.insert(key)}
        owner.settings.set(set.sorted(),forKey:"world.stars")
        refresh()
    }
    @objc func toggleFilter(){favoritesOnly.toggle();refresh()}
    @objc func groupMenu(_ b:NSButton) {
        let m=NSMenu()
        let item=m.addItem(withTitle:W.t("保存当前分组"),action:#selector(startGroup),keyEquivalent:"")
        item.target=self
        if !savedGroups.isEmpty {
            m.addItem(.separator())
            let remove=NSMenu()
            for name in savedGroups.keys.sorted() {
                let pick=m.addItem(withTitle:name,action:#selector(applyGroup(_:)),keyEquivalent:"")
                pick.target=self
                let del=remove.addItem(withTitle:name,action:#selector(removeGroup(_:)),keyEquivalent:"")
                del.target=self
            }
            m.sub(W.t("移除分组"),remove)
        }
        popup(m,b)
    }
    @objc func startGroup() {
        for v:NSView in [groupName,save,cancel] {v.isHidden=false}
        selectAll.isHidden=true;resetButton.isHidden=true
        groupName.target=self;groupName.action = #selector(saveGroup)
        panel.makeFirstResponder(groupName)
    }
    @objc func cancelGroup() {
        for v:NSView in [groupName,save,cancel] {v.isHidden=true}
        selectAll.isHidden=false;resetButton.isHidden=false;groupName.stringValue=""
    }
    @objc func saveGroup() {
        let name=String(groupName.stringValue.trimmingCharacters(in:.whitespacesAndNewlines).prefix(32))
        guard !name.isEmpty else{return}
        var sets=savedGroups
        var unique=name, n=1
        while sets[unique] != nil {n+=1;unique=name+" (\(n))"}
        sets[unique]=clock.orderedLocations.map{photoRegionKeys[$0]}
        owner.settings.set(sets,forKey:"world.groups")
        owner.settings.set(clock.manual,forKey:"world.manual."+unique)
        cancelGroup()
    }
    @objc func applyGroup(_ item:NSMenuItem) {
        guard let keys=savedGroups[item.title] else{return}
        let order=keys.compactMap{photoRegionKeys.firstIndex(of:$0)}
        guard !order.isEmpty else{return}
        owner.setLocations(Set(order))
        owner.saveOrder(order,manual:owner.settings.bool(forKey:"world.manual."+item.title))
        refresh()
    }
    @objc func removeGroup(_ item:NSMenuItem) {
        var sets=savedGroups;sets.removeValue(forKey:item.title)
        owner.settings.set(sets,forKey:"world.groups")
        owner.settings.removeObject(forKey:"world.manual."+item.title)
    }
    func present() {
        closeSheet()
        refresh()
        if !panel.isVisible, let screen = owner.panel.screen?.visibleFrame {
            let anchor = owner.panel.frame
            panel.setFrameOrigin(NSPoint(x:max(screen.minX,min(anchor.maxX-panel.frame.width,screen.maxX-panel.frame.width)),
                                         y:max(screen.minY,min(anchor.maxY-panel.frame.height,screen.maxY-panel.frame.height))))
        }
        NSApp.activate()
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(search)
        search.selectText(nil)
    }

    func windowWillClose(_ notification:Notification) {closeSheet();clock.thumbnails.removeAll()}
    func windowShouldClose(_ sender:NSWindow) -> Bool { sender.makeFirstResponder(nil) }
    func refresh() {
        selected = clock.orderedLocations
        panel.title=W.t("世界时钟")
        search.placeholderString=W.t("城市、国家或时区")
        let mode=["local":"当地语言","custom":"按城市设置","same":"跟随界面"][W.mode]
        interfaceButton.title=" "+W.languageName(W.ui)+"  ▾"
        interfaceButton.toolTip=W.t("界面语言")
        cardsButton.title=" "+(mode.map{W.t($0)} ?? W.languageName(W.mode))+"  ▾"
        cardsButton.toolTip=W.t("卡片语言")
        tool.isHidden = !W.hasTools
        groups.isHidden = !W.enabled("groups");stars.isHidden=groups.isHidden
        if groups.isHidden {favoritesOnly=false;cancelGroup()}
        #if BASIC
        more.isHidden=true
        #endif
        more.toolTip=W.t("增强功能");tool.title=" "+W.t("时钟工具");groups.title=" "+W.t("城市分组")+"  ▾"
        stars.image=NSImage(systemSymbolName:favoritesOnly ? "star.fill" : "star",accessibilityDescription:nil)
        stars.selected=favoritesOnly
        stars.contentTintColor=favoritesOnly ? .systemOrange : .labelColor.withAlphaComponent(0.78)
        stars.toolTip=W.t(favoritesOnly ? "全部城市" : "仅看收藏")
        groupName.placeholderString=W.t("分组名称");save.toolTip=W.t("保存");cancel.toolTip=W.t("取消")
        count.stringValue=W.t("已选")+"  "+String(selected.count)
        hint.stringValue=W.t("点击名称可改名，清空恢复原名")
        sort.setLabel(W.t("当地时间")+" ↑",forSegment:0)
        sort.setLabel(W.t("手动拖动"),forSegment:1)
        selectAll.title=W.t("全选");resetButton.title=W.t("恢复默认四地")
        pacific.title=W.t("旧金山跟随加州夏令时")
        done.title=W.t("完成")
        for b in [interfaceButton,cardsButton,groups,tool,selectAll,resetButton,pacific,done] {
            var size:CGFloat=12
            while size>10 && (b.title as NSString).size(withAttributes:[.font:NSFont.systemFont(ofSize:size)]).width>b.frame.width-(b.image==nil ? 22:43) {size-=0.5}
            b.font = .systemFont(ofSize:size,weight:.medium)
        }
        for b in [interfaceButton,cardsButton,more,stars,save,cancel] { b.setAccessibilityLabel(b.toolTip ?? b.title) }
        sort.selectedSegment = clock.manual ? 1 : 0
        pacific.state = owner.settings.bool(forKey:pacificModeKey) ? .on : .off
        chosen.reloadData()
        filter()
    }
    func filter() {
        matches = clock.matches(search.stringValue)
        if favoritesOnly {let f=favorites;matches=matches.filter{f.contains(photoRegionKeys[$0])}}
        results.stringValue=matches.isEmpty ? W.t("未找到匹配城市") : W.t(favoritesOnly ? "收藏" : "城市")+"  "+String(matches.count)
        available.reloadData()
    }
    func controlTextDidChange(_ obj:Notification) {
        filter()
        if !matches.isEmpty { available.scrollRowToVisible(0) }
    }
    @objc func changeSort() {
        owner.saveOrder(selected,manual:sort.selectedSegment == 1)
        refresh()
    }
    @objc func mode() {
        let item = NSMenuItem()
        item.tag = pacific.state == .on ? 1 : 0
        owner.changePacific(item)
    }
    @objc func all() { owner.selectAllLocations() }
    @objc func reset() { owner.resetLocations() }
    @objc func toggle(_ sender:NSButton) {
        var indices = clock.selectedLocations
        if indices.remove(sender.tag) == nil { indices.insert(sender.tag) }
        owner.setLocations(indices)
        if !panel.isVisible {refresh()}
        if let row = selected.firstIndex(of:sender.tag) { chosen.scrollRowToVisible(row) }
    }
    @objc func rename(_ field:NSTextField) {
        owner.rename(field.tag,to:field.stringValue)
        field.stringValue = clock.aliases[photoRegionKeys[field.tag]] ?? ""
        filter()
        owner.layoutContent()
    }
    func numberOfRows(in tableView:NSTableView) -> Int { tableView === chosen ? selected.count : matches.count }
    func tableView(_ tableView:NSTableView, viewFor tableColumn:NSTableColumn?, row:Int) -> NSView? {
        let editing = tableView === chosen
        let i = editing ? selected[row] : matches[row]
        let place = locations[i], city = clockCities.isEmpty ? nil : clockCities[i]
        let w = tableColumn?.width ?? 300
        let cell = CityRow(frame:NSRect(x:0,y:0,width:w,height:52))
        let active = clock.selectedLocations.contains(i)
        cell.picked=active && !editing
        let title = W.city(i,W.ui)
        let prefix = editing ? (clock.manual ? "≡" : city?.flag ?? "") : (row==0 || Places.initial(matches[row-1],W.ui) != Places.initial(i,W.ui) ? Places.initial(i,W.ui) : "")
        let marker=NSTextField(labelWithString:prefix)
        marker.font = .systemFont(ofSize:editing ? 15 : 12,weight:.semibold)
        marker.textColor = .controlAccentColor
        marker.alignment = .center
        marker.frame=NSRect(x:0,y:14,width:32,height:21)
        cell.addSubview(marker)
        let left:CGFloat=editing ? 73:34
        if editing, let img=clock.cityThumbnail(i) {
            let photo=NSImageView(frame:NSRect(x:clock.manual ? 22:7,y:7,width:clock.manual ? 44:59,height:38))
            photo.wantsLayer=true;photo.layer?.cornerRadius=9;photo.layer?.masksToBounds=true
            photo.image=img;photo.imageScaling = .scaleProportionallyUpOrDown
            cell.addSubview(photo)
            if !clock.manual {marker.isHidden=true}
        }
        let name = editing ? NSTextField() : NSTextField(labelWithString:title)
        if editing {
            name.isBordered = false
            name.drawsBackground = false
            name.placeholderAttributedString = NSAttributedString(string:title,attributes:[.foregroundColor:NSColor.labelColor])
            name.stringValue = clock.aliases[photoRegionKeys[i]] ?? ""
            name.tag = i
            name.target = self
            name.action = #selector(rename(_:))
            name.cell?.sendsActionOnEndEditing = true
            name.setAccessibilityLabel(W.t("重命名")+" "+title)
        }
        name.font = .systemFont(ofSize:13,weight:.medium)
        name.usesSingleLineMode = true
        name.lineBreakMode = .byTruncatingTail
        name.frame = NSRect(x:left,y:26,width:w-left-(editing ? 163:77),height:19)
        name.autoresizingMask = .width
        cell.addSubview(name)
        let zone = i==4 && pacific.state == .off ? W.t("固定 PST") : place.offset(at:clock.now)
        let original = Places.country(i,W.ui)
        let localName=W.city(i,W.lang(i))
        let secondary=localName==title && name.stringValue.isEmpty ? original : localName
        let detail = editing ? zone+"  ·  "+secondary : (city?.flag ?? "")+"  "+original+"  ·  "+zone
        name.toolTip = W.label(i,W.ui)
        let line = NSTextField(labelWithString:detail)
        line.font = .systemFont(ofSize:11)
        line.textColor = .labelColor.withAlphaComponent(0.78)
        line.frame = NSRect(x:left,y:7,width:w-left-(editing ? 158:77),height:17)
        line.lineBreakMode = .byTruncatingTail
        line.autoresizingMask = .width
        cell.addSubview(line)
        if editing {
            let time=NSTextField(labelWithString:W.time(i,clock.now,W.lang(i)))
            time.frame=NSRect(x:w-162,y:15,width:86,height:22)
            time.alignment = .right;time.font = .monospacedDigitSystemFont(ofSize:W.option("world.12",i) ? 13:16,weight:.semibold)
            time.autoresizingMask = .minXMargin
            cell.addSubview(time)
        }
        let button = GlassButton(image:NSImage(systemSymbolName:editing ? "minus" : (active ? "checkmark" : "plus"),accessibilityDescription:nil)!,target:self,action:#selector(toggle(_:)))
        button.isBordered = false
        button.tag = i
        button.contentTintColor = editing ? .labelColor.withAlphaComponent(0.78) : .systemTeal
        button.imagePosition = .imageOnly
        button.selected = !editing && active
        button.isEnabled = !active || selected.count > 1
        button.setAccessibilityLabel(W.t(active ? "移除" : "添加")+" "+title)
        button.frame = NSRect(x:w-37,y:9,width:30,height:30)
        button.autoresizingMask = .minXMargin
        cell.addSubview(button)
        if editing || W.enabled("groups") {
            let favorite=favorites.contains(photoRegionKeys[i])
            let icon=editing ? "ellipsis" : (favorite ? "star.fill" : "star")
            let b=GlassButton(image:NSImage(systemSymbolName:icon,accessibilityDescription:nil)!,target:self,action:editing ? #selector(cityOptions(_:)) : #selector(star(_:)))
            b.tag=i;b.isBordered=false;b.imagePosition = .imageOnly;b.quiet=true
            b.contentTintColor = !editing && favorite ? .systemOrange : .labelColor.withAlphaComponent(0.78)
            b.toolTip=W.t(editing ? "按城市设置" : (favorite ? "取消收藏":"收藏"))
            b.setAccessibilityLabel((b.toolTip ?? "")+" "+title)
            b.frame=NSRect(x:w-66,y:9,width:29,height:30)
            b.autoresizingMask = .minXMargin
            cell.addSubview(b)
        }
        return cell
    }
    func tableView(_ tableView:NSTableView, pasteboardWriterForRow row:Int) -> NSPasteboardWriting? {
        guard tableView === chosen, clock.manual else { return nil }
        let item = NSPasteboardItem()
        item.setString(String(row),forType:dragType)
        return item
    }
    func tableView(_ tableView:NSTableView, validateDrop info:NSDraggingInfo, proposedRow row:Int, proposedDropOperation op:NSTableView.DropOperation) -> NSDragOperation {
        guard clock.manual, info.draggingSource as? NSTableView === chosen else { return [] }
        tableView.setDropRow(row,dropOperation:.above)
        return .move
    }
    func tableView(_ tableView:NSTableView, acceptDrop info:NSDraggingInfo, row:Int, dropOperation:NSTableView.DropOperation) -> Bool {
        guard info.draggingSource as? NSTableView === chosen, let value = info.draggingPasteboard.string(forType:dragType), let from = Int(value) else { return false }
        return move(from:from,to:row)
    }
    func move(from:Int,to:Int) -> Bool {
        guard clock.manual, selected.indices.contains(from), (0...selected.count).contains(to) else { return false }
        let i = selected.remove(at:from)
        selected.insert(i,at:to > from ? to-1 : to)
        owner.saveOrder(selected,manual:true)
        refresh()
        return true
    }
}
