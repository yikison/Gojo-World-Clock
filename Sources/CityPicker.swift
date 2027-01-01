import Cocoa

private final class PickerSurface:NSView {
    override func draw(_ dirtyRect:NSRect) {
        let split = floor(bounds.width * 0.41)
        NSColor.windowBackgroundColor.setFill()
        bounds.fill()
        NSColor.controlBackgroundColor.setFill()
        NSRect(x:split,y:0,width:bounds.width-split,height:bounds.height).fill()
        NSColor.separatorColor.setFill()
        NSRect(x:split,y:0,width:1,height:bounds.height).fill()
        for y in [CGFloat(52),bounds.height-54] {
            NSRect(x:0,y:y,width:bounds.width,height:0.5).fill()
        }
    }
}

private final class ScenePreview:NSImageView {
    override func hitTest(_ point:NSPoint)->NSView? {nil}
}

private final class CityRow:NSTableCellView {
    var onPick:(()->Void)?
    private var pressed=false
    override func acceptsFirstMouse(for event:NSEvent?) -> Bool {true}
    override func mouseDown(with event:NSEvent) { pressed=true }
    override func mouseUp(with event:NSEvent) {
        defer {pressed=false}
        if pressed && bounds.contains(convert(event.locationInWindow,from:nil)) {onPick?()}
    }
    // Leave the handle, thumbnail and labels to the table for dragging.
    override func hitTest(_ point:NSPoint) -> NSView? {
        let view = super.hitTest(point)
        if view is NSButton || (view as? NSTextField)?.isEditable == true { return view }
        return view != nil && onPick != nil ? self : nil
    }
    let hover=ClockRowHover()
    override func viewDidMoveToWindow() {super.viewDidMoveToWindow();hover.attach(self)}
    var picked=false
    override func draw(_ dirtyRect:NSRect) {
        if hover.inside {
            NSColor.labelColor.withAlphaComponent(0.065).setFill()
            NSBezierPath(roundedRect:bounds.insetBy(dx:2,dy:2),xRadius:10,yRadius:10).fill()
        }
        if !picked && !hover.inside {
            NSColor.separatorColor.setFill()
            NSRect(x:34,y:0,width:bounds.width-42,height:0.5).fill()
        }
        if picked {
            NSColor.systemBlue.withAlphaComponent(ClockGlass.dark ? 0.14:0.08).setFill()
            NSBezierPath(roundedRect:bounds.insetBy(dx:2,dy:2),xRadius:12,yRadius:12).fill()
        }
    }
}

private final class PickerPanel: NSPanel {
    override func cancelOperation(_ sender: Any?) {
        if let picker = delegate as? CityPicker {
            if picker.sheet != nil { picker.closeSheet(); return }
            if !picker.groupName.isHidden { picker.cancelGroup(); return }
        }
        super.cancelOperation(sender)
    }
}

final class CityPicker: NSObject, NSTableViewDataSource, NSTableViewDelegate, NSSearchFieldDelegate, NSWindowDelegate {
    unowned let owner: ClockController
    private var clock: ClockView { owner.clock }
    let panel: NSPanel
    let scope=GlassSegments(labels:["",""],trackingMode:.selectOne,target:nil,action:nil)
    let search = NSSearchField()
    let available = NSTableView(), chosen = NSTableView()
    let sort = GlassSegments(labels:["当地时间 ↑","手动拖动"], trackingMode:.selectOne, target:nil, action:nil)
    let count = NSTextField(labelWithString:"")
    let results = NSTextField(labelWithString:"")
    let aboutButton = GlassButton()
    let pacific = NSButton(checkboxWithTitle:"旧金山跟随加州夏令时",target:nil,action:nil)
    private var matches = [Int](), selected = [Int]()
    private let dragType = NSPasteboard.PasteboardType("local.brazil.clock.city")

    let interfaceButton=GlassButton(), more=GlassButton(), tool=GlassButton()
    let selectAll=GlassButton(), resetButton=GlassButton(), done=GlassButton(), groups=GlassButton()
    let hint=NSTextField(labelWithString:"")
    let groupName=NSTextField(), save=GlassButton(), cancel=GlassButton()
    var sheet:GlassPlate?
    var sheetKey=""
    var favoritesOnly=false
    var favorites:Set<String> {Set(owner.settings.stringArray(forKey:"world.stars") ?? [])}
    var savedGroups:[String:[String]] {owner.settings.dictionary(forKey:"world.groups") as? [String:[String]] ?? [:]}

    private weak var hovered:CityRow?
    private let preview=ScenePreview()
    private var generation=0
    @objc private func previewScrolled(_ note:Notification) {hidePreview()}
    private func hidePreview() {
        generation += 1
        hovered=nil
        preview.removeFromSuperview()
        preview.image=nil
    }
    private func showPreview(_ row:CityRow, _ i:Int) {
        hidePreview()
        hovered=row
        let token=generation
        DispatchQueue.main.asyncAfter(deadline:.now()+0.30) { [weak self,weak row] in
            guard let self,let row,self.generation==token,self.panel.isVisible,
                  self.sheet==nil,row.window===self.panel,!row.visibleRect.isEmpty,
                  let url=self.clock.photoAssets[self.clock.photoKey(for:i)] else {return}
            DispatchQueue.global(qos:.userInitiated).async {
                guard let source=CGImageSourceCreateWithURL(url as CFURL,nil),
                      let image=CGImageSourceCreateThumbnailAtIndex(source,0,[
                        kCGImageSourceCreateThumbnailFromImageAlways:true,
                        kCGImageSourceThumbnailMaxPixelSize:960,
                        kCGImageSourceShouldCacheImmediately:true] as CFDictionary) else {return}
                DispatchQueue.main.async { [weak self,weak row] in
                    guard let self,let row,self.generation==token,self.sheet==nil,
                          row.window===self.panel,let root=self.panel.contentView else {return}
                    guard let scroll=self.chosen.enclosingScrollView else {return}
                    let area=scroll.convert(scroll.bounds,to:root).insetBy(dx:10,dy:6)
                    let factor=min(area.width/CGFloat(image.width),area.height/CGFloat(image.height))
                    let w=CGFloat(image.width)*factor,h=CGFloat(image.height)*factor
                    let y=max(area.minY,min(area.maxY-h,row.convert(row.bounds,to:root).midY-h/2))
                    let view=self.preview
                    view.frame=NSRect(x:area.midX-w/2,y:y,width:w,height:h).integral
                    view.wantsLayer=true
                    view.layer?.cornerRadius=14
                    view.layer?.masksToBounds=true
                    view.image=NSImage(cgImage:image,size:view.bounds.size)
                    view.subviews.forEach {$0.removeFromSuperview()}
                    let label=NSTextField(labelWithString:"  "+W.city(i,W.ui)+"  ·  "+W.time(i,self.clock.now,W.lang(i))+"  ")
                    label.font = .systemFont(ofSize:13,weight:.medium)
                    label.textColor = .white
                    label.sizeToFit()
                    label.frame=NSRect(x:12,y:12,width:min(w-24,label.frame.width),height:20)
                    label.wantsLayer=true
                    label.layer?.backgroundColor=NSColor.black.withAlphaComponent(0.62).cgColor
                    label.layer?.cornerRadius=9
                    label.layer?.masksToBounds=true
                    view.addSubview(label)
                    root.addSubview(view)
                }
            }
        }
    }
    #if WIDGET_CHECKS
    func testHover(_ index:Int, _ inside:Bool) {
        (available.view(atColumn:0,row:index,makeIfNecessary:true) as? CityRow)?.hover.changed?(inside)
    }
    var previewActive:Bool {preview.superview != nil}
    #endif
    init(_ owner:ClockController) {
        self.owner=owner
        let screen=(owner.panel?.screen ?? NSScreen.main)?.visibleFrame.size ?? NSSize(width:860,height:700)
        let w=min(screen.width-16,880),h=min(screen.height-54,618)
        panel=PickerPanel(contentRect:NSRect(x:0,y:0,width:w,height:h),styleMask:[.titled,.closable],backing:.buffered,defer:true)
        super.init()
        panel.isReleasedWhenClosed=false
        panel.becomesKeyOnlyIfNeeded = false
        panel.isFloatingPanel=true
        panel.hidesOnDeactivate=false
        panel.delegate=self
        let root=PickerSurface(frame:panel.contentView!.bounds)
        panel.isOpaque=true
        panel.backgroundColor = .windowBackgroundColor
        panel.contentView=root
        let split=floor(w*0.41), width=split-32, right=split+22, detail=w-right-22
        func put(_ view:NSView,_ x:CGFloat,_ y:CGFloat,_ width:CGFloat,_ height:CGFloat) {
            view.frame=NSRect(x:x,y:y,width:width,height:height)
            root.addSubview(view)
        }
        func button(_ b:NSButton,_ icon:String,_ a:Selector,_ x:CGFloat,_ y:CGFloat,_ length:CGFloat) {
            (b as? GlassButton)?.quiet=true
            (b as? GlassButton)?.accent = ClockGlass.pickerIcon
            b.isBordered=false
            b.target=self;b.action=a
            b.image=NSImage(systemSymbolName:icon,accessibilityDescription:nil)
            b.imagePosition = .imageLeading
            b.imageScaling = .scaleProportionallyDown
            b.font = .systemFont(ofSize:12,weight:.medium)
            b.lineBreakMode = .byTruncatingTail
            put(b,x+3,y-1,length-6,34)
        }
        button(interfaceButton,"globe",#selector(language(_:)),8,h-44,40)
        interfaceButton.imagePosition = .imageOnly
        button(groups,"folder",#selector(groupMenu(_:)),right-8,h-46,detail*0.43)
        button(tool,"clock",#selector(openTools),right-8+detail*0.43,h-46,detail*0.43)
        button(more,"slider.horizontal.3",#selector(options(_:)),w-59,h-46,46)
        more.imagePosition = .imageOnly
        done.prominent=true;save.prominent=true
        done.fillOverride = .systemBlue
        scope.selectionColor = .systemBlue
        sort.selectionColor = .systemBlue
        search.controlSize = .large
        search.font = .systemFont(ofSize:13)
        search.delegate=self;search.sendsSearchStringImmediately=true
        put(search,52,h-42,width-36,30)
        scope.target=self;scope.action = #selector(toggleFilter)
        scope.segmentDistribution = .fillEqually
        put(scope,15,h-104,width+2,30)
        count.font = .systemFont(ofSize:19,weight:.semibold)
        put(count,right,h-103,detail*0.34,26)
        sort.target=self;sort.action = #selector(changeSort)
        sort.segmentStyle = .rounded
        sort.segmentDistribution = .fillEqually
        sort.font = .systemFont(ofSize:11.5)
        put(sort,right+detail*0.35,h-104,detail*0.65,30)
        for (field,x) in [(results,CGFloat(17)),(hint,right)] {
            field.textColor = .secondaryLabelColor
            field.font = .systemFont(ofSize:11.5)
            field.lineBreakMode = .byTruncatingTail
            put(field,x,h-132,x == right ? detail : width,19)
        }
        for table in [available,chosen] {
            let scroll=NSScrollView()
            scroll.hasVerticalScroller=true;scroll.autohidesScrollers=true
            scroll.borderType = .noBorder
            scroll.drawsBackground=false
            put(scroll,table === available ? 10 : right-6,58,table === available ? width+12 : detail+12,h-196)
            table.headerView=nil;table.rowHeight=table === chosen ? 62 : 52;table.intercellSpacing = .zero
            table.selectionHighlightStyle = .none
            table.backgroundColor = .clear
            table.style = .plain
            let col=NSTableColumn(identifier:NSUserInterfaceItemIdentifier("city"))
            col.width=scroll.contentSize.width;table.addTableColumn(col)
            table.columnAutoresizingStyle = .lastColumnOnlyAutoresizingStyle
            table.delegate=self;table.dataSource=self;scroll.documentView=table;table.sizeLastColumnToFit()
        }
        if let clip=available.enclosingScrollView?.contentView {
            clip.postsBoundsChangedNotifications=true
            NotificationCenter.default.addObserver(self,selector:#selector(previewScrolled(_:)),name:NSView.boundsDidChangeNotification,object:clip)
        }
        chosen.setDraggingSourceOperationMask(.move,forLocal:true)
        chosen.registerForDraggedTypes([dragType])


        button(selectAll,"checkmark.circle",#selector(all),10,8,width*0.42)
        button(resetButton,"arrow.counterclockwise",#selector(reset),10+width*0.42,8,width*0.60)
        pacific.target=self;pacific.action = #selector(mode)
        pacific.font = .systemFont(ofSize:12)
        put(pacific,right,13,detail-201,24)
        button(aboutButton,"info.circle",#selector(ClockController.showClockAbout),w-204,8,96)
        aboutButton.target=owner
        aboutButton.quiet=true
        aboutButton.title=ClockAbout.version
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
    func languageOptions() -> NSMenu {
        let menu=NSMenu()
        menu.sub(W.t("界面语言")+" · "+W.languageName(W.ui),owner.languageMenu(interface:true))
        let modes=["local":"当地语言","custom":"按城市设置","same":"跟随界面"]
        let current=modes[W.mode].map { W.t($0) } ?? W.languageName(W.mode)
        menu.sub(W.t("卡片语言")+" · "+current,owner.languageMenu())
        return menu
    }
    @objc func language(_ b:NSButton) {
        closeSheet()
        popup(languageOptions(),b)
    }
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
        let caption=owner.motionMode=="static" ? W.t("单城动效 · 保存偏好") : W.t("单城动效")
        m.addItem(owner.cityMotionItem(b.tag,title:caption))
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
        filter()
    }
    @objc func toggleFilter(){
        favoritesOnly=scope.selectedSegment==1
        filter()
        if !matches.isEmpty { available.scrollRowToVisible(0) }
    }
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
        closeSheet()
        owner.setLocations(Set(order))
        let manual = owner.settings.bool(forKey:"world.manual."+item.title)
        // Automatic groups sort by local time. Preserve the user's independent manual order.
        let keepOrder = !manual && (clock.manual || owner.settings.bool(forKey:"clockHasManualOrder"))
            && clock.manualOrder.count == order.count && Set(clock.manualOrder) == Set(order)
        owner.saveOrder(keepOrder ? clock.manualOrder : order,manual:manual)
        refresh()
    }
    @objc func removeGroup(_ item:NSMenuItem) {
        var sets=savedGroups;sets.removeValue(forKey:item.title)
        owner.settings.set(sets,forKey:"world.groups")
        owner.settings.removeObject(forKey:"world.manual."+item.title)
    }
    func present() {
        closeSheet()
        clock.now=Date() // The main clock may have been hidden for several minutes.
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
        owner.scheduleMinuteTick()
    }

    private func suspendGroupEditing() {
        guard !groupName.isHidden else { return }
        let draft = groupName.stringValue
        cancelGroup()
        groupName.stringValue = draft
    }
    func windowWillClose(_ notification:Notification) {
        closeSheet()
        suspendGroupEditing()
        hidePreview()
        clock.thumbnails.removeAll()
    }
    func windowShouldClose(_ sender:NSWindow) -> Bool { sender.makeFirstResponder(nil) }
    // A DST transition can change the search results and both columns'
    // offsets even when selected cities retain the same sort order.
    private var zoneOffsets=[Int]()
    private func currentOffsets() -> [Int] {
        locations.map { $0.zone.secondsFromGMT(for:clock.now) }
    }
    func refreshTimes() {
        guard selected == clock.orderedLocations, zoneOffsets == currentOffsets() else { refresh(); return }
        for (row,i) in selected.enumerated() {
            let cell = chosen.view(atColumn:0,row:row,makeIfNecessary:false)
            let label = cell?.subviews.first { $0.identifier?.rawValue == "localTime" } as? NSTextField
            label?.stringValue = W.time(i,clock.now,W.lang(i))
        }
    }
    func refresh() {
        zoneOffsets=currentOffsets()
        selected = clock.orderedLocations
        panel.title=W.t("世界时钟")
        search.placeholderString=W.t("城市、国家或时区")
        interfaceButton.toolTip=W.t("界面语言")+" · "+W.t("卡片语言")
        tool.isHidden = !W.hasTools
        groups.isHidden = !W.enabled("groups")
        if groups.isHidden {favoritesOnly=false;suspendGroupEditing()}
        #if BASIC
        more.isHidden=true
        #endif
        more.toolTip=W.t("增强功能");tool.title=" "+W.t("时钟工具");groups.title=" "+W.t("城市分组")+"  ▾"
        scope.selectedSegment=favoritesOnly ? 1:0
        groupName.placeholderString=W.t("分组名称");save.toolTip=W.t("保存");cancel.toolTip=W.t("取消")
        count.stringValue=W.t("已选")+"  "+String(selected.count)
        hint.stringValue=W.t("点击名称可改名，清空恢复原名")
        sort.setLabel(W.t("当地时间")+" ↑",forSegment:0)
        sort.setLabel(W.t("手动拖动"),forSegment:1)
        selectAll.title=W.t("全选");resetButton.title=W.t("恢复默认六地")
        pacific.title=W.t("旧金山跟随加州夏令时")
        aboutButton.toolTip=ClockAbout.menuTitle
        aboutButton.setAccessibilityLabel(ClockAbout.menuTitle)
        done.title=W.t("完成")
        for b in [interfaceButton,groups,tool,selectAll,resetButton,pacific,done] {
            var size:CGFloat=12
            while size>10 && (b.title as NSString).size(withAttributes:[.font:NSFont.systemFont(ofSize:size)]).width>b.frame.width-(b.image==nil ? 22:43) {size-=0.5}
            b.font = .systemFont(ofSize:size,weight:.medium)
        }
        for b in [interfaceButton,more,save,cancel] { b.setAccessibilityLabel(b.toolTip ?? b.title) }
        sort.selectedSegment = clock.manual ? 1 : 0
        sort.needsDisplay = true
        pacific.state = owner.settings.bool(forKey:pacificModeKey) ? .on : .off
        chosen.reloadData()
        chosen.layoutSubtreeIfNeeded()
        filter()
    }
    func filter() {
        matches = clock.matches(search.stringValue)
        if favoritesOnly {let f=favorites;matches=matches.filter{f.contains(photoRegionKeys[$0])}}
        scope.setLabel(W.t("全部城市")+"  "+String(locations.count),forSegment:0)
        let favoriteTitle=["zh-Hans":"收藏","zh-Hant":"收藏","pt-BR":"Favoritos","es":"Favoritos","fr":"Favoris","de":"Favoriten","it":"Preferiti","ja":"お気に入り","ko":"즐겨찾기","ru":"Избранное","ar":"المفضلة"][W.ui] ?? "Favorites"
        scope.setLabel(favoriteTitle+"  "+String(favorites.count),forSegment:1)
        results.isHidden = !matches.isEmpty && search.stringValue.isEmpty && !groups.isHidden
        scope.needsDisplay=true
        scope.isHidden=groups.isHidden
        results.frame.origin.y=scope.frame.minY+(groups.isHidden ? 4 : -28)
        if let list=available.enclosingScrollView {
            list.frame.size.height=panel.contentView!.bounds.height - (results.isHidden || groups.isHidden ? 170 : 196)
        }
        let emptyFavorite=W.ui=="zh-Hans" ? "在「全部城市」点 ☆ 收藏城市" : "☆  "+favoriteTitle+"  0"
        results.stringValue=matches.isEmpty ? (favoritesOnly && favorites.isEmpty ? emptyFavorite : W.t("未找到匹配城市")) : W.t("城市")+"  "+String(matches.count)

        selectAll.isEnabled = !matches.isEmpty && !clock.selectedLocations.isSuperset(of:matches)
        selectAll.alphaValue=selectAll.isEnabled ? 1:0.55
        selectAll.title=W.t("全选")+(matches.count == locations.count ? "" : " ("+String(matches.count)+")")
        hidePreview()
        available.reloadData()
        available.layoutSubtreeIfNeeded()
    }
    func controlTextDidChange(_ obj:Notification) {
        filter()
        if !matches.isEmpty { available.scrollRowToVisible(0) }
    }
    @objc func changeSort() {
        let manual = sort.selectedSegment == 1
        guard manual != clock.manual else { return }
        let previous = clock.manualOrder
        let restore = owner.settings.bool(forKey:"clockHasManualOrder") && Set(previous) == clock.selectedLocations
        owner.saveOrder(manual && restore ? previous : clock.orderedLocations, manual:manual)
        refresh()
    }
    @objc func mode() {
        let item = NSMenuItem()
        item.tag = pacific.state == .on ? 1 : 0
        owner.changePacific(item)
    }
    @objc func all() {
        closeSheet()
        owner.setLocations(clock.selectedLocations.union(matches))
    }
    @objc func reset() { closeSheet(); owner.resetLocations() }
    @objc func toggle(_ sender:NSButton) { toggleIndex(sender.tag) }
    private func toggleIndex(_ index:Int) {
        var indices = clock.selectedLocations
        if indices.remove(index) == nil { indices.insert(index) }
        guard !indices.isEmpty else {return}
        owner.setLocations(indices)
        if !panel.isVisible {refresh()}
        if sheet != nil { closeSheet() }
        if let row = selected.firstIndex(of:index) { chosen.scrollRowToVisible(row) }
    }
    private func nameHint(_ index:Int) -> String {
        let place = W.label(index,W.ui)
        guard let alias = clock.aliases[photoRegionKeys[index]], !alias.isEmpty else { return place }
        return alias + "\n" + place
    }
    @objc func rename(_ field:NSTextField) {
        owner.rename(field.tag,to:field.stringValue)
        field.toolTip = nameHint(field.tag)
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
        let cell = CityRow(frame:NSRect(x:0,y:0,width:w,height:editing ? 62:52))
        let active = clock.selectedLocations.contains(i)
        cell.picked=active && !editing
        if !editing { cell.onPick = { [weak self] in self?.toggleIndex(i) } }
        let title = W.city(i,W.ui)
        let prefix = editing ? (clock.manual ? "≡" : city?.flag ?? "") : (row==0 || Places.initial(matches[row-1],W.ui) != Places.initial(i,W.ui) ? Places.initial(i,W.ui) : "")
        let marker=NSTextField(labelWithString:prefix)
        marker.font = .systemFont(ofSize:editing ? 15 : 12,weight:.semibold)
        marker.textColor = .secondaryLabelColor
        marker.alignment = .center
        marker.frame=NSRect(x:0,y:editing ? 20:14,width:editing ? 24:19,height:21)
        cell.addSubview(marker)
        let left:CGFloat=editing ? 100:81
        if !editing {
            cell.hover.changed={ [weak self,weak cell] inside in
                guard let self,let cell else {return}
                if inside {self.showPreview(cell,i)}
                else if self.hovered===cell {self.hidePreview()}
            }
        }
        if let img=clock.cityThumbnail(i) {
            let photo=NSImageView(frame:editing ? NSRect(x:26,y:10,width:64,height:42) : NSRect(x:20,y:9,width:53,height:34))
            photo.wantsLayer=true;photo.layer?.cornerRadius=9;photo.layer?.masksToBounds=true
            photo.image=img;photo.imageScaling = .scaleProportionallyUpOrDown
            photo.layer?.contentsGravity = .resizeAspectFill
            cell.addSubview(photo)
            if editing && !clock.manual {marker.isHidden=true}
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
        name.font = .systemFont(ofSize:editing ? 15:13,weight:editing ? .semibold:.medium)
        name.usesSingleLineMode = true
        name.lineBreakMode = .byTruncatingTail
        name.frame = NSRect(x:left,y:editing ? 32:26,width:w-left-(editing ? 163:77),height:19)
        name.autoresizingMask = .width
        cell.addSubview(name)
        let zone = i==4 && pacific.state == .off ? W.t("固定 PST") : place.offset(at:clock.now)
        let original = Places.country(i,W.ui)
        let localName=W.city(i,W.lang(i))
        let secondary=localName==title && name.stringValue.isEmpty ? original : localName
        let detail = editing ? zone+"  ·  "+secondary : (city?.flag ?? "")+"  "+original+"  ·  "+zone
        name.toolTip = editing ? nameHint(i) : W.label(i,W.ui)
        let line = NSTextField(labelWithString:detail)
        line.font = .systemFont(ofSize:12)
        line.textColor = .secondaryLabelColor
        line.frame = NSRect(x:left,y:editing ? 12:7,width:w-left-(editing ? 158:77),height:17)
        line.lineBreakMode = editing ? .byTruncatingTail : .byTruncatingMiddle
        line.toolTip = detail
        line.autoresizingMask = .width
        cell.addSubview(line)
        if editing {
            let time=NSTextField(labelWithString:W.time(i,clock.now,W.lang(i)))
            time.identifier = NSUserInterfaceItemIdentifier("localTime")
            time.frame=NSRect(x:w-162,y:20,width:86,height:22)
            time.alignment = .right;time.font = .monospacedDigitSystemFont(ofSize:W.option("world.12",i) ? 13:16,weight:.semibold)
            time.autoresizingMask = .minXMargin
            cell.addSubview(time)
        }
        let button = GlassButton(image:NSImage(systemSymbolName:editing ? "minus.circle" : (active ? "checkmark" : "plus"),accessibilityDescription:nil)!,target:self,action:#selector(toggle(_:)))
        button.isBordered = false;button.quiet=true
        button.tag = i
        button.imagePosition = .imageOnly
        button.accent = editing ? ClockGlass.pickerIcon : NSColor.systemBlue
        button.isEnabled = !active || selected.count > 1
        button.toolTip = W.t(active ? "移除" : "添加")+" "+title
        button.setAccessibilityLabel(W.t(active ? "移除" : "添加")+" "+title)
        button.frame = NSRect(x:w-37,y:editing ? 16:11,width:30,height:30)
        button.autoresizingMask = .minXMargin
        cell.addSubview(button)
        if editing || W.enabled("groups") {
            let favorite=favorites.contains(photoRegionKeys[i])
            let icon=editing ? "ellipsis" : (favorite ? "star.fill" : "star")
            let b=GlassButton(image:NSImage(systemSymbolName:icon,accessibilityDescription:nil)!,target:self,action:editing ? #selector(cityOptions(_:)) : #selector(star(_:)))
            b.tag=i;b.isBordered=false;b.imagePosition = .imageOnly;b.quiet=true
            b.accent = !editing && favorite ? .systemBlue : ClockGlass.pickerIcon
            b.toolTip=W.t(editing ? "按城市设置" : (favorite ? "取消收藏":"收藏"))
            b.setAccessibilityLabel((b.toolTip ?? "")+" "+title)
            b.frame=NSRect(x:w-66,y:editing ? 16:11,width:29,height:30)
            b.autoresizingMask = .minXMargin
            cell.addSubview(b)
        }
        return cell
    }
    func tableView(_ tableView:NSTableView, pasteboardWriterForRow row:Int) -> NSPasteboardWriting? {
        guard tableView === chosen, clock.manual else { return nil }
        let item = NSPasteboardItem()
        guard selected.indices.contains(row) else { return nil }
        item.setString(photoRegionKeys[selected[row]],forType:dragType)
        return item
    }
    func tableView(_ tableView:NSTableView, validateDrop info:NSDraggingInfo, proposedRow row:Int, proposedDropOperation op:NSTableView.DropOperation) -> NSDragOperation {
        guard clock.manual, info.draggingSource as? NSTableView === chosen else { return [] }
        guard row >= 0, row <= selected.count else { return [] }
        tableView.setDropRow(row,dropOperation:.above)
        return .move
    }
    func tableView(_ tableView:NSTableView, acceptDrop info:NSDraggingInfo, row:Int, dropOperation:NSTableView.DropOperation) -> Bool {
        guard info.draggingSource as? NSTableView === chosen, let value = info.draggingPasteboard.string(forType:dragType), let from = selected.firstIndex(where:{photoRegionKeys[$0] == value}) else { return false }
        return move(from:from,to:row)
    }
    func move(from:Int,to:Int) -> Bool {
        guard clock.manual, selected.indices.contains(from), (0...selected.count).contains(to) else { return false }
        let i = selected.remove(at:from)
        let destination = to > from ? to-1 : to
        selected.insert(i,at:destination)
        owner.saveOrder(selected,manual:true)
        refresh()
        chosen.scrollRowToVisible(destination)
        return true
    }
}
