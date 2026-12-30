import Cocoa

private final class FeatureRow:NSView {
    weak var toggle:NSSwitch?
    private let hover=ClockRowHover()
    override func viewDidMoveToWindow() {super.viewDidMoveToWindow();hover.attach(self)}
    override func draw(_ dirtyRect:NSRect) {
        if hover.inside && toggle?.isEnabled==true {
            NSColor.labelColor.withAlphaComponent(0.065).setFill()
            NSBezierPath(roundedRect:bounds,xRadius:8,yRadius:8).fill()
        } else {
            NSColor.separatorColor.setFill()
            NSRect(x:38,y:0,width:bounds.width-44,height:0.5).fill()
        }
    }
    override func hitTest(_ point:NSPoint) -> NSView? {
        guard let hit = super.hitTest(point) else { return nil }
        return hit === toggle ? hit : self
    }
    override func acceptsFirstMouse(for event:NSEvent?) -> Bool { true }
    override func mouseUp(with event:NSEvent) {
        guard bounds.contains(convert(event.locationInWindow,from:nil)), let toggle, toggle.isEnabled else {return}
        toggle.state = toggle.state == .on ? .off : .on
        toggle.sendAction(toggle.action,to:toggle.target)
    }
    override func mouseDown(with event:NSEvent) {}
}

extension CityPicker {
    @objc func closeSheet() {
        sheet?.removeFromSuperview();sheet=nil;sheetKey=""
        for b in [interfaceButton,cardsButton,more] {b.selected=false}
    }

    func showSheet(_ key:String, keepPosition:Bool=false) {
        let same=sheetKey==key
        let oldScroll=sheet?.subviews.compactMap{$0 as? NSScrollView}.first
        let oldTop=max(0,(oldScroll?.documentView?.frame.height ?? 0) - (oldScroll?.contentView.bounds.maxY ?? 0))
        closeSheet()
        if same && !keepPosition {return}
        guard let root=search.superview else{return}
        sheetKey=key
        let options=key=="settings", interface=key=="world.interface", display=key=="world.display"
        let split=floor(root.bounds.width*0.41)+1
        let w=root.bounds.width-split,h=root.bounds.height-108
        let surface=GlassPlate(frame:NSRect(x:split,y:53,width:w,height:h))
        surface.radius=0;surface.tint = .controlBackgroundColor
        sheet=surface;root.addSubview(surface)
        interfaceButton.selected=interface;cardsButton.selected=display;more.selected=options
        let title=options ? W.t("增强功能") : W.t(interface ? "界面语言":"卡片语言")
        let city=photoRegionKeys.firstIndex(where:{"world.lang."+$0==key})
        let heading=NSTextField(labelWithString:city.map{W.city($0,W.ui)+" · "+title} ?? title)
        heading.font = .systemFont(ofSize:18,weight:.semibold)
        heading.frame=NSRect(x:18,y:h-41,width:w-80,height:24)
        surface.addSubview(heading)
        let back=GlassButton(image:NSImage(systemSymbolName:"checkmark",accessibilityDescription:W.t("完成"))!,target:self,action:#selector(closeSheet))
        back.isBordered=false;back.prominent=true;back.imagePosition = .imageOnly
        back.frame=NSRect(x:w-48,y:h-44,width:32,height:32);surface.addSubview(back)
        let scroll=NSScrollView(frame:NSRect(x:10,y:12,width:w-20,height:h-68))
        scroll.hasVerticalScroller=true;scroll.drawsBackground=false;surface.addSubview(scroll)
        let width=scroll.contentSize.width-10
        let doc=NSView()
        var rows=[NSView]()
        func line(_ label:String,_ height:CGFloat=36)->NSTextField {
            let field=NSTextField(labelWithString:label)
            field.font = .systemFont(ofSize:12,weight:.medium)
            field.textColor = ClockGlass.detailInk
            field.frame=NSRect(x:10,y:0,width:width-16,height:height)
            field.lineBreakMode = .byTruncatingTail;field.toolTip=label
            rows.append(field);return field
        }
        if options {
            let enabled = !owner.settings.bool(forKey:"world.disable")
            func toggle(_ key:String,_ title:String,_ value:Bool,_ icon:String) {
                let row=FeatureRow(frame:NSRect(x:0,y:0,width:width,height:38))
                let symbol=NSImageView(image:NSImage(systemSymbolName:icon,accessibilityDescription:nil)!)
                symbol.frame=NSRect(x:6,y:8,width:24,height:22);symbol.contentTintColor=value ? ClockGlass.accentInk:.secondaryLabelColor
                let label=NSTextField(labelWithString:W.t(title))
                label.frame=NSRect(x:38,y:8,width:width-94,height:21);label.font = .systemFont(ofSize:13,weight:.medium)
                label.toolTip=label.stringValue
                if value {
                    let tick=NSImageView(image:NSImage(systemSymbolName:"checkmark",accessibilityDescription:nil)!)
                    tick.frame=NSRect(x:width-65,y:11,width:14,height:16)
                    tick.contentTintColor=ClockGlass.accentInk
                    tick.setAccessibilityElement(false);row.addSubview(tick)
                    label.frame.size.width-=16;label.lineBreakMode = .byTruncatingTail
                }
                let control=NSSwitch(frame:NSRect(x:width-44,y:7,width:42,height:24))
                control.identifier=NSUserInterfaceItemIdentifier(key);control.state=value ? .on:.off
                control.setAccessibilityLabel(label.stringValue);control.target=self;control.action = #selector(changeFeature(_:))
                row.toggle=control;row.addSubview(symbol);row.addSubview(label);row.addSubview(control);rows.append(row)
            }
            let layouts=NSPopUpButton(frame:NSRect(x:6,y:0,width:width-12,height:32),pullsDown:false)
            layouts.setAccessibilityLabel(W.t("桌面布局"))
            for type in ClockStyle.allCases {layouts.addItem(withTitle:W.t("桌面布局")+" · "+type.title)}
            layouts.selectItem(at:ClockStyle.allCases.firstIndex(of:owner.clock.design.style) ?? 0)
            layouts.target=self;layouts.action = #selector(changeLayout(_:));rows.append(layouts)
            toggle("world.disable","启用增强功能",enabled,"sparkles")
            if enabled {
                #if !BASIC
                _ = line(W.t("城市动效"),22)
                let modes=GlassSegments(labels:motionChoices.map{W.t($0.1)},trackingMode:.selectOne,target:self,action:#selector(changeMotion(_:)))
                modes.setAccessibilityLabel(W.t("城市动效"));modes.segmentDistribution = .fillEqually
                modes.selectedSegment=motionChoices.firstIndex{$0.0==owner.motionMode} ?? 0
                modes.frame=NSRect(x:3,y:0,width:width-6,height:34)
                rows.append(modes)
                #endif
                if W.enabled("formats") {
                    let row=NSView(frame:NSRect(x:0,y:0,width:width,height:44))
                    for (i,key) in ["world.12","world.f"].enumerated() {
                        let segment=GlassSegments(labels:i==0 ? ["24 h","12 h"]:["°C","°F"],trackingMode:.selectOne,target:self,action:#selector(changeUnit(_:)))
                        segment.segmentDistribution = .fillEqually
                        segment.identifier=NSUserInterfaceItemIdentifier(key)
                        segment.selectedSegment=owner.settings.bool(forKey:key) ? 1:0
                        segment.frame=NSRect(x:CGFloat(i)*width/2+3,y:5,width:width/2-6,height:34)
                        row.addSubview(segment)
                    }
                    rows.append(row)
                }
                let icons=["slider.horizontal.3","person.2.fill","clock","calendar","building.columns.fill","clock.arrow.circlepath","sun.max.fill","star.fill","thermometer.medium","rectangle.compress.vertical"]
                for ((k,name),icon) in zip(W.tools,icons) {toggle("world.feature."+k,name,W.enabled(k),icon)}
            }
        } else {
            let current=city.map{W.lang($0)} ?? (interface ? W.ui:W.mode)
            var pair:NSView?
            func choice(_ value:String,_ label:String,wide:Bool=false) {
                let b=GlassButton(title:label,target:self,action:#selector(chooseLanguage(_:)))
                b.identifier=NSUserInterfaceItemIdentifier(value);b.toolTip=label
                b.isBordered=false;b.font = .systemFont(ofSize:13,weight:.medium)
                b.quiet=true;b.selected=value==current
                if b.selected {b.image=NSImage(systemSymbolName:"checkmark",accessibilityDescription:nil);b.imagePosition = .imageLeading}
                b.frame=NSRect(x:2,y:0,width:width-4,height:33)
                if wide {rows.append(b);return}
                let itemWidth=(width-8)/2
                b.frame.size.width=itemWidth
                if let row=pair {
                    b.frame.origin.x=itemWidth+6;row.addSubview(b);pair=nil
                } else {
                    let row=NSView(frame:NSRect(x:0,y:0,width:width,height:33))
                    row.addSubview(b);rows.append(row);pair=row
                }
            }
            if display {
                for (v,t) in [("same","跟随界面"),("local","当地语言"),("custom","按城市设置")] {choice(v,W.t(t),wide:true)}
            }
            for l in W.core {choice(l,W.languageName(l))}
            _ = line(W.t("仅地名与日期，其他内容为英语"),24)
            for l in Places.languages.dropFirst(12) {choice(l,W.languageName(l))}
            let b=GlassButton(title:W.t("系统语言 · 日期和部分地名")+"  ▾",target:self,action:#selector(extendedLanguages(_:)))
            b.frame=NSRect(x:2,y:0,width:width-4,height:34);b.isBordered=false;rows.append(b)
        }
        // The document is unflipped. A short sheet needs a full viewport to keep its top edge fixed.
        var y=max(scroll.contentSize.height,rows.reduce(CGFloat(0)){$0+$1.frame.height+4})
        doc.frame=NSRect(x:0,y:0,width:width,height:y)
        for row in rows {y-=row.frame.height+4;row.frame.origin.y=y;doc.addSubview(row)}
        scroll.documentView=doc
        let end=max(0,doc.frame.height-scroll.contentSize.height)
        scroll.contentView.scroll(to:NSPoint(x:0,y:keepPosition ? max(0,min(end,end-oldTop)):end))
        scroll.reflectScrolledClipView(scroll.contentView)
    }

    @objc func changeLayout(_ sender:NSPopUpButton) {
        guard ClockStyle.allCases.indices.contains(sender.indexOfSelectedItem) else {return}
        owner.worldChoose(owner.worldItem("","world.layout",ClockStyle.allCases[sender.indexOfSelectedItem].rawValue))
    }
    @objc func extendedLanguages(_ b:NSButton) {
        let m=NSMenu();m.identifier=NSUserInterfaceItemIdentifier(sheetKey)
        m.addItem(withTitle:"",action:nil,keyEquivalent:"")
        owner.menuNeedsUpdate(m);popup(m,b);closeSheet()
    }
    @objc func chooseLanguage(_ b:NSButton) {
        guard let value=b.identifier?.rawValue else{return}
        owner.worldChoose(owner.worldItem(b.title,sheetKey,value));closeSheet()
    }
    @objc func changeFeature(_ b:NSSwitch) {
        guard let key=b.identifier?.rawValue else{return}
        let on=(b.state == .on) != (key=="world.disable")
        owner.worldChoose(owner.worldItem("",key,on ? "on":"off"))
        showSheet("settings",keepPosition:true)
    }
    #if !BASIC
    @objc func changeMotion(_ b:NSSegmentedControl) {
        guard motionChoices.indices.contains(b.selectedSegment) else{return}
        owner.worldChoose(owner.worldItem("","world.motion",motionChoices[b.selectedSegment].0))
    }
    #endif
    @objc func changeUnit(_ s:NSSegmentedControl) {
        guard let key=s.identifier?.rawValue else{return}
        owner.worldChoose(owner.worldItem("",key,s.selectedSegment==1 ? "on":"off"))
    }
}
