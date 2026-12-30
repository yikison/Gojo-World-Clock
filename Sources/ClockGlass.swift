import Cocoa

enum ClockGlass {
    static var solid: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency }
    static var still: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    static var contrast: Bool { NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast }
    static var dark: Bool { NSAppearance.currentDrawing().bestMatch(from:[.darkAqua,.aqua]) == .darkAqua }
    static var ink: NSColor { dark ? .white : NSColor(srgbRed:0.07,green:0.13,blue:0.21,alpha:1) }
    static var blue: NSColor { dark ? NSColor(srgbRed:0.4,green:0.8,blue:1,alpha:1) : NSColor(srgbRed:0.01,green:0.32,blue:0.69,alpha:1) }
    static let ocean=NSColor(srgbRed:0.01,green:0.36,blue:0.79,alpha:1)
    static func lens(_ rect:NSRect, radius:CGFloat, tint:NSColor?=nil, active:Bool=false) {
        let p=NSBezierPath(roundedRect:rect.insetBy(dx:0.5,dy:0.5),xRadius:radius,yRadius:radius)
        let fill=tint ?? (dark ? NSColor.white.withAlphaComponent(0.095):NSColor.white.withAlphaComponent(0.69))
        if solid {
            (dark ? NSColor(white:0.18,alpha:1):NSColor.white).setFill();p.fill()
        }
        fill.setFill();p.fill()
        let highlight=NSColor.white.withAlphaComponent(active ? 0.23:0.10)
        NSGradient(starting:highlight,ending:.clear)?.draw(in:p,angle:90)
        (contrast ? NSColor.labelColor : (dark || active ? NSColor.white.withAlphaComponent(0.19):NSColor.black.withAlphaComponent(0.12))).setStroke()
        p.lineWidth=contrast ? 1.3:0.75;p.stroke()
    }
}

class GlassPlate:NSView {
    var tint:NSColor?
    var radius:CGFloat=18
    override func draw(_ dirtyRect:NSRect){ ClockGlass.lens(bounds,radius:radius,tint:tint) }
}

class GlassButton:NSButton {
    var accent:NSColor?
    var prominent=false
    var selected=false {didSet {needsDisplay=true;setAccessibilitySelected(selected)}}
    var quiet=false
    var onPhoto=false
    private var hover=false
    private var tracking:NSTrackingArea?
    override func updateTrackingAreas(){
        super.updateTrackingAreas()
        if let tracking {removeTrackingArea(tracking)}
        let area=NSTrackingArea(rect:.zero,options:[.mouseEnteredAndExited,.activeAlways,.inVisibleRect],owner:self,userInfo:nil)
        addTrackingArea(area);tracking=area
    }
    override func mouseEntered(with event:NSEvent){hover=true;needsDisplay=true}
    override func mouseExited(with event:NSEvent){hover=false;needsDisplay=true}
    override func acceptsFirstMouse(for event:NSEvent?) -> Bool {true}
    override func draw(_ dirtyRect:NSRect) {
        let down=isHighlighted && isEnabled, hot=hover && isEnabled
        let r=bounds.insetBy(dx:down && !ClockGlass.still ? 1.5:0,dy:down && !ClockGlass.still ? 1.5:0)
        let filled=(prominent || selected) && isEnabled
        let color=filled || onPhoto ? NSColor.white : ClockGlass.ink
        if filled || !quiet || hot || down {
            let tint:NSColor? = filled ? ClockGlass.ocean : (onPhoto ? NSColor(white:0.06,alpha:ClockGlass.solid ? 1:0.60):nil)
            ClockGlass.lens(r,radius:r.height/2,tint:tint,active:filled || onPhoto)
            if hot || down {
                (down ? NSColor.black:NSColor.systemBlue).withAlphaComponent(down ? 0.20:0.14).setFill()
                NSBezierPath(roundedRect:r,xRadius:r.height/2,yRadius:r.height/2).fill()
            }
        }
        let text=imagePosition == .imageOnly ? "" : title
        let alpha:CGFloat=isEnabled ? 1:0.50
        let icon=imagePosition == .noImage ? nil:image
        let iconSpace:CGFloat=icon == nil ? 0: (text.isEmpty ? 0:22)
        var f=font ?? .systemFont(ofSize:12,weight:.medium)
        let maxText=max(1,r.width-iconSpace-12)
        while f.pointSize>10 && (text as NSString).size(withAttributes:[.font:f]).width>maxText {
            f = .systemFont(ofSize:f.pointSize-0.5,weight:.medium)
        }
        let style=NSMutableParagraphStyle();style.lineBreakMode = .byTruncatingTail;style.alignment = .center
        let attr:[NSAttributedString.Key:Any]=[.font:f,.foregroundColor:color.withAlphaComponent(alpha),.paragraphStyle:style]
        let size=(text as NSString).size(withAttributes:attr)
        let width=min(ceil(size.width)+1,maxText)
        let x=r.midX-(width+iconSpace)/2
        if let icon {
            let fg=filled || onPhoto ? color:(accent ?? contentTintColor ?? ClockGlass.blue)
            let config=NSImage.SymbolConfiguration(pointSize:onPhoto ? 11.5:13,weight:.semibold).applying(.init(paletteColors:[fg]))
            let img=icon.withSymbolConfiguration(config) ?? icon
            let scale=min(1,18/max(img.size.width,img.size.height))
            let w=img.size.width*scale,h=img.size.height*scale
            img.draw(in:NSRect(x:(text.isEmpty ? r.midX:x+8)-w/2,y:r.midY-h/2,width:w,height:h),from:.zero,operation:.sourceOver,fraction:alpha,respectFlipped:true,hints:nil)
        }
        if !text.isEmpty {
            (text as NSString).draw(in:NSRect(x:x+iconSpace,y:floor(r.midY-size.height/2),width:width,height:ceil(size.height)+1),withAttributes:attr)
        }
        if window?.firstResponder === self && window?.isKeyWindow == true {
            NSColor.keyboardFocusIndicatorColor.setStroke()
            let ring=NSBezierPath(roundedRect:bounds.insetBy(dx:1,dy:1),xRadius:r.height/2,yRadius:r.height/2)
            ring.lineWidth=2;ring.stroke()
        }
    }
}

final class GlassSegments:NSSegmentedControl {
    override func draw(_ dirtyRect:NSRect) {
        guard segmentCount>0 else{return}
        ClockGlass.lens(bounds,radius:bounds.height/2,tint:NSColor.gray.withAlphaComponent(0.14))
        let w=bounds.width/CGFloat(segmentCount)
        for i in 0..<segmentCount {
            let r=NSRect(x:w*CGFloat(i),y:0,width:w,height:bounds.height).insetBy(dx:2,dy:2)
            let on=i==selectedSegment
            if on {ClockGlass.lens(r,radius:r.height/2,tint:ClockGlass.ocean,active:true)}
            let str=(label(forSegment:i) ?? "") as NSString
            var sz:CGFloat=12
            while sz>9.5 && str.size(withAttributes:[.font:NSFont.systemFont(ofSize:sz,weight:.semibold)]).width>r.width-6 {sz-=0.5}
            let attrs:[NSAttributedString.Key:Any]=[.font:NSFont.systemFont(ofSize:sz,weight:on ? .semibold:.regular),.foregroundColor:on ? NSColor.white:ClockGlass.ink]
            let s=str.size(withAttributes:attrs)
            str.draw(at:NSPoint(x:r.midX-s.width/2,y:floor(r.midY-s.height/2)),withAttributes:attrs)
        }
    }
}
