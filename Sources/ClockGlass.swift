import Cocoa

enum ClockGlass {
    static let pickerIcon=NSColor(name:nil) { appearance in
        let dark=appearance.bestMatch(from:[.darkAqua,.aqua]) == .darkAqua
        return NSColor(white:dark ? 0.74:0.35,alpha:1)
    }
    static var solid: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency }
    static var still: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    static var contrast: Bool { NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast }
    static var dark: Bool { NSAppearance.currentDrawing().bestMatch(from:[.darkAqua,.aqua]) == .darkAqua }
    static var ink: NSColor { dark ? .white : NSColor(srgbRed:0.07,green:0.13,blue:0.21,alpha:1) }
    static var blue: NSColor { dark ? NSColor(srgbRed:0.4,green:0.8,blue:1,alpha:1) : NSColor(srgbRed:0.01,green:0.32,blue:0.69,alpha:1) }
    // Resolve when drawn so a visible panel follows system appearance changes.
    static let accentInk = NSColor(name:nil) { appearance in
        appearance.bestMatch(from:[.darkAqua,.aqua]) == .darkAqua
            ? NSColor(srgbRed:0.49,green:0.82,blue:1,alpha:1)
            : NSColor(srgbRed:0.015,green:0.27,blue:0.59,alpha:1)
    }
    static let detailInk = NSColor(name:nil) { appearance in
        if contrast {return .labelColor}
        return NSColor(white:appearance.bestMatch(from:[.darkAqua,.aqua]) == .darkAqua ? 0.81:0.32,alpha:1)
    }
    static var selectionFill:NSColor {
        dark ? NSColor(srgbRed:0.015,green:0.23,blue:0.55,alpha:1) : ocean
    }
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

final class PhotoToolbar:NSView {
    override func hitTest(_ point:NSPoint)->NSView? { nil }
    override func draw(_ dirtyRect:NSRect) {
        let shape=NSBezierPath(roundedRect:bounds,xRadius:12,yRadius:12)
        let opaque=ClockGlass.solid || ClockGlass.contrast
        NSColor(srgbRed:0.045,green:0.077,blue:0.125,alpha:opaque ? 1:0.62).setFill()
        shape.fill()
        NSColor.white.withAlphaComponent(ClockGlass.contrast ? 0.7:0.26).setFill()
        NSRect(x:bounds.width-29,y:6,width:0.5,height:12).fill()
    }
}

class GlassButton:NSButton {
    var accent:NSColor?
    var fillOverride:NSColor?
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
        if onPhoto {
            if hot || down {
                NSColor.white.withAlphaComponent(down ? 0.30:0.15).setFill()
                NSBezierPath(roundedRect:bounds.insetBy(dx:1,dy:2),xRadius:10,yRadius:10).fill()
            }
        } else if quiet {
            if filled || hot || down {
                let tint = filled ? ClockGlass.selectionFill : NSColor.labelColor.withAlphaComponent(down ? 0.16 : 0.075)
                tint.setFill()
                NSBezierPath(roundedRect:r.insetBy(dx:1,dy:2),xRadius:9,yRadius:9).fill()
            }
        } else if filled || !quiet || hot || down {
            let tint:NSColor? = filled ? (fillOverride ?? ClockGlass.ocean) : nil
            ClockGlass.lens(r,radius:r.height/2,tint:tint,active:filled)
            if hot || down {
                (down ? NSColor.black:NSColor.systemBlue).withAlphaComponent(down ? 0.20:0.14).setFill()
                NSBezierPath(roundedRect:r,xRadius:r.height/2,yRadius:r.height/2).fill()
            }
        }
        let text=imagePosition == .imageOnly ? "" : title
        let alpha:CGFloat=isEnabled ? 1:0.42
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
            let config=NSImage.SymbolConfiguration(pointSize:onPhoto ? 11:13,weight:onPhoto ? .medium:.semibold).applying(.init(paletteColors:[fg]))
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
    var selectionColor:NSColor?
    override func acceptsFirstMouse(for event:NSEvent?) -> Bool { true }

    // Match the equal-width artwork, including its top and bottom padding.
    func segment(at point:NSPoint) -> Int? {
        guard isEnabled, segmentCount > 0, bounds.width > 0, bounds.contains(point) else { return nil }
        let index = Int((point.x - bounds.minX) / bounds.width * CGFloat(segmentCount))
        return index < segmentCount && isEnabled(forSegment:index) ? index : nil
    }

    private var hotSegment:Int? { didSet { if oldValue != hotSegment { needsDisplay=true } } }
    private var hoverArea:NSTrackingArea?
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverArea {removeTrackingArea(hoverArea)}
        let area=NSTrackingArea(rect:.zero,options:[.inVisibleRect,.activeAlways,.mouseEnteredAndExited,.mouseMoved],owner:self,userInfo:nil)
        addTrackingArea(area);hoverArea=area
    }
    override func mouseEntered(with event:NSEvent) {mouseMoved(with:event)}
    override func mouseMoved(with event:NSEvent) {hotSegment=segment(at:convert(event.locationInWindow,from:nil))}
    override func mouseExited(with event:NSEvent) {hotSegment=nil}
    override func draw(_ dirtyRect:NSRect) {
        guard segmentCount>0, trackingMode == .selectOne else {super.draw(dirtyRect);return}
        let rail=bounds.insetBy(dx:1,dy:max(1,(bounds.height-30)/2))
        let path=NSBezierPath(roundedRect:rail,xRadius:8,yRadius:8)
        NSColor.labelColor.withAlphaComponent(ClockGlass.dark ? 0.115:0.075).setFill();path.fill()
        if ClockGlass.contrast { NSColor.labelColor.setStroke();path.stroke() }
        if window?.firstResponder === self && window?.isKeyWindow == true {
            NSColor.keyboardFocusIndicatorColor.setStroke();path.lineWidth=2;path.stroke()
        }
        let step=bounds.width/CGFloat(segmentCount)
        for i in 0..<segmentCount {
            let rect=NSRect(x:step*CGFloat(i)+2,y:rail.minY+2,width:step-4,height:rail.height-4)
            let selected=i==selectedSegment, enabled=isEnabled && isEnabled(forSegment:i)
            let pressed=enabled && pressedSegment==i
            let chip=NSBezierPath(roundedRect:rect,xRadius:6,yRadius:6)
            if selected || pressed || (enabled && hotSegment==i) {
                let fill:NSColor=selected && enabled ? (ClockGlass.contrast ? ClockGlass.selectionFill : (selectionColor ?? ClockGlass.selectionFill)) : NSColor.labelColor.withAlphaComponent(pressed ? 0.18:0.09)
                fill.setFill();chip.fill()
                if selected && pressed { NSColor.black.withAlphaComponent(0.16).setFill();chip.fill() }
            }
            let text=(label(forSegment:i) ?? "") as NSString
            let color:NSColor = enabled ? (selected ? .white:.labelColor):.disabledControlTextColor
            let style=NSMutableParagraphStyle();style.alignment = .center;style.lineBreakMode = .byTruncatingTail
            var font=NSFont.systemFont(ofSize:12.5,weight:selected ? .semibold:.medium)
            while font.pointSize>10.5 && text.size(withAttributes:[.font:font]).width>rect.width-6 {
                font = .systemFont(ofSize:font.pointSize-0.5,weight:.medium)
            }
            let height=ceil(text.size(withAttributes:[.font:font]).height)
            text.draw(in:NSRect(x:rect.minX+2,y:floor(rect.midY-height/2),width:rect.width-4,height:height+1),
                      withAttributes:[.font:font,.foregroundColor:color,.paragraphStyle:style])
        }
    }
    private var pressedSegment:Int? {didSet {needsDisplay=true}}
    override func mouseDown(with event:NSEvent) {
        guard trackingMode == .selectOne else { super.mouseDown(with:event); return }
        pressedSegment = segment(at:convert(event.locationInWindow,from:nil))
    }
    override func mouseUp(with event:NSEvent) {
        guard trackingMode == .selectOne else { super.mouseUp(with:event); return }
        defer { pressedSegment = nil }
        guard let index = pressedSegment,
              segment(at:convert(event.locationInWindow,from:nil)) == index else { return }
        selectedSegment = index
        needsDisplay = true
        sendAction(action,to:target)
    }

}


// Shared pointer feedback without introducing a child over clickable controls.
final class ClockRowHover:NSObject {
    private weak var view:NSView?
    var changed:((Bool)->Void)?
    private(set) var inside=false {didSet {changed?(inside)}}
    func attach(_ row:NSView) {
        guard view == nil else {return}
        view=row
        row.addTrackingArea(NSTrackingArea(rect:.zero,options:[.activeAlways,.inVisibleRect,.mouseEnteredAndExited],owner:self,userInfo:nil))
    }
    @objc(mouseEntered:) func mouseEntered(with event:NSEvent) {inside=true;view?.needsDisplay=true}
    @objc(mouseExited:) func mouseExited(with event:NSEvent) {inside=false;view?.needsDisplay=true}
}
