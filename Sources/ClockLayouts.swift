import Cocoa

enum ClockStyle:String, CaseIterable {
    case panorama, split, gallery, classic
    var title:String {
        switch self {
        case .panorama:return "A · "+W.t("全景")
        case .split:return "B · "+W.t("分栏")
        case .gallery:return "C · "+W.t("画廊")
        case .classic:return W.t("经典")
        }
    }
    var prefix:String {"world.layout."+rawValue+"."}
}

struct ClockDesign {
    var style:ClockStyle = .classic
    var primary:String?
    var season=true, weather=true, holidays=true, contrast=false
    init() {}
    init(_ prefs:UserDefaults) {
        style=ClockStyle(rawValue:prefs.string(forKey:"world.layout") ?? "") ?? .panorama
        primary=prefs.string(forKey:style.prefix+"primary") ?? (style == .gallery ? "shenzhen":nil)
        func option(_ name:String,_ fallback:Bool=true)->Bool {
            prefs.object(forKey:style.prefix+name) as? Bool ?? fallback
        }
        season=option("season");weather=option("weather");holidays=option("holidays")
        contrast=option("contrast",false)
    }
}

// All three renderers (photo, motion, hit testing) consume this same geometry.
// In the landscape gallery the lead photo remains visible as the other cities scroll.
struct ClockArrangement {
    let style:ClockStyle
    let size:CGSize
    let count,cols,rows:Int
    let side:Bool
    let hero,row,overflow:CGFloat
    init(_ style:ClockStyle,_ size:CGSize,_ count:Int,compact:Bool) {
        self.style=style;self.size=size;self.count=count
        let w=size.width,h=size.height,n=max(0,count-1)
        if style == .gallery {
            side=w>=630 && w/h>=1.37 && n>=2
            cols=min(max(1,n),side ? max(2,Int((w-208)/140)) : max(1,Int((w-7)/140)))
            rows=max(1,(n+cols-1)/cols)
            hero=n==0 ? h-12 : (side ? h-12 : max(152,min(300,h*0.265)))
            let above=side || n==0 ? 0:hero+5
            row=max(compact ? 141:165,(h-12-above+5)/CGFloat(rows)-5)
            overflow=n==0 ? 0:max(0,above+CGFloat(rows)*(row+5)+7-h)
        } else {
            side=false;hero=0
            cols=min(max(1,count),max(1,Int(w/288)))
            rows=max(1,(count+cols-1)/cols)
            row=max(compact ? 94:108,h/CGFloat(rows))
            overflow=max(0,row*CGFloat(rows)-h)
        }
    }
    func frame(_ slot:Int,_ scroll:CGFloat)->CGRect {
        let w=size.width,h=size.height
        if style != .gallery {
            let y=slot/cols, first=y*cols
            let width=w/CGFloat(min(cols,count-first))
            return CGRect(x:CGFloat(slot-first)*width,y:h-CGFloat(y+1)*row+scroll,width:width,height:row)
        }
        let mainWidth=side ? max(185,(w-12-5*CGFloat(cols))*1.38/(CGFloat(cols)+1.38)) : w-12
        if slot==0 {return CGRect(x:6,y:h-6-hero+(side ? 0:scroll),width:mainWidth,height:hero)}
        let y=(slot-1)/cols, first=1+y*cols
        let left:CGFloat=side ? mainWidth+11:6
        let width=(w-left-1)/CGFloat(min(cols,count-first))-5
        let top=h-6-(side ? 0:hero+5)-CGFloat(y)*(row+5)+scroll
        return CGRect(x:left+CGFloat(slot-first)*(width+5),y:top-row,width:width,height:row)
    }
}

enum CardKind {
    case classic, panorama, split, hero, tile
    var radius:CGFloat {
        switch self {case .classic:return 15;case .panorama:return 0;case .split:return 13;case .hero:return 17;case .tile:return 10}
    }
    func photo(_ card:NSRect)->NSRect {
        switch self {
        case .split:
            let left=max(158,card.width*0.49)
            return CGRect(x:card.minX+left,y:card.minY+9,width:max(1,card.width-left-11),height:card.height-18)
        case .tile:
            let h=card.height-59
            return CGRect(x:card.minX,y:card.maxY-h,width:card.width,height:h)
        default:return card
        }
    }
}

extension ClockCanvas {
    func kind(_ slot:Int)->CardKind {
        switch arrangement?.style {
        case .panorama:return .panorama
        case .split:return .split
        case .gallery:return slot==0 ? .hero:.tile
        default:return .classic
        }
    }
    func controlArea(_ slot:Int,_ card:NSRect)->Bool {
        let d=offset(slot)
        return card.maxX+d.x>size.width-70/scale && card.maxY+d.y>size.height-42/scale
    }
}

extension ClockView {
    var displayedCities:[Int] {
        let order=orderedLocations
        guard let key=design.primary, let i=order.first(where:{photoRegionKeys[$0]==key}),i != order.first else{return order}
        return [i]+order.filter{$0 != i}
    }
    func applyDesign(_ prefs:UserDefaults) {
        let previous=design
        design=ClockDesign(prefs)
        if previous.style != design.style || previous.primary != design.primary {scrollPosition=0}
        faces.removeAll()
    }
}

extension ClockController {
    func designMenu()->NSMenu {
        let m=NSMenu()
        let design=clock.design
        for type in ClockStyle.allCases {
            m.addItem(worldItem(type.title,"world.layout",type.rawValue,type==design.style))
        }
        if design.style != .classic {
            m.addItem(.separator())
            let cities=NSMenu()
            let key=design.style.prefix+"primary"
            cities.addItem(worldItem(W.t("自动"),key,"auto",design.primary==nil || design.primary=="auto" || !clock.selectedLocations.contains(where:{photoRegionKeys[$0]==design.primary})))
            for i in Places.ordered(W.ui) where clock.selectedLocations.contains(i) {
                let name=clock.aliases[photoRegionKeys[i]] ?? W.city(i,W.ui)
                cities.addItem(worldItem(clockCities[i].flag+"  "+name,key,photoRegionKeys[i],design.primary==photoRegionKeys[i]))
            }
            m.sub(W.t("主城"),cities)
            for (k,label,on) in [("weather","天气",design.weather),("season","季节",design.season),("holidays","节日",design.holidays),("contrast","增强对比度",design.contrast)] {
                m.addItem(worldItem(W.t(label),design.style.prefix+k,on ? "off":"on",on))
            }
        }
        return m
    }
    @objc func openDesign(_ button:NSButton) {
        designMenu().popUp(positioning:nil,at:NSPoint(x:0,y:button.bounds.minY-3),in:button)
    }
}

// Track the panel instead of each card, so the controls don't flicker when
// the pointer crosses a label or the animation surface.
final class ClockPanelContent:NSView {
    let toolbarPlate=PhotoToolbar()
    weak var owner:ClockController?
    private var area:NSTrackingArea?
    private var hovering=false
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let area {removeTrackingArea(area)}
        let next=NSTrackingArea(rect:.zero,options:[.inVisibleRect,.activeAlways,.mouseEnteredAndExited],owner:self,userInfo:nil)
        addTrackingArea(next);area=next
        if let window {
            hovering=bounds.contains(convert(window.mouseLocationOutsideOfEventStream,from:nil))
            refreshControls()
        }
    }
    override func mouseEntered(with event:NSEvent){hovering=true;refreshControls()}
    override func mouseExited(with event:NSEvent){hovering=false;refreshControls()}
    func refreshControls() {
        guard let owner,let view=owner.clock else{return}
        let classic=view.design.style == .classic
        let show=classic || hovering || window?.isKeyWindow==true || NSWorkspace.shared.isVoiceOverEnabled
        // Keep the capsule clear of the scaled corner, including in classic mode.
        let inset=max(7,ceil((24*view.canvas.scale-12)*0.293)+3)
        let right=bounds.maxX-inset, bottom=bounds.maxY-inset-24
        let width:CGFloat=classic ? 55:82
        toolbarPlate.frame=NSRect(x:right-width,y:bottom,width:width,height:24)
        func buttonFrame(_ slot:CGFloat)->NSRect {
            NSRect(x:right-26-slot*27,y:bottom,width:24,height:24)
        }
        owner.closeButton?.frame=buttonFrame(0)
        owner.locationsButton?.frame=buttonFrame(1)
        owner.layoutButton?.frame=buttonFrame(2)
        toolbarPlate.isHidden = !show
        owner.locationsButton?.isHidden = !show
        owner.layoutButton?.isHidden = !show || classic
        owner.closeButton?.isHidden = !show
    }
}
