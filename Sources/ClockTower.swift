#if !BASIC
import Cocoa

// UTC days can cross both daylight saving changes. Compute the offset for
// the date being displayed, including in historical previews.
enum ClockTower {
    static func minutes(at date:Date, in zone:TimeZone)->Double {
        let utc=date.timeIntervalSince1970
        let minutes=(utc+Double(zone.secondsFromGMT(for:date)))/60
        return minutes-720*floor(minutes/720)
    }
    static func draw(_ date:Date,zone:TimeZone,key:String,photo:CGRect) {
        guard WeatherPlate.find(key)==nil else{return}
        // Keep the hands correct in still mode, during resizing and after a
        // graphics context is lost. The live pass refines the same minute.
        let night=key.hasSuffix("-night")
        let dusk=key.hasSuffix("-dusk")
        let dawn=key.hasSuffix("-morning")
        let cx:CGFloat=night ? 1770.5:1770
        let cy:CGFloat=night ? 258.5:dusk ? 259.5:dawn ? 260:261
        guard let ctx=NSGraphicsContext.current?.cgContext else{return}
        let k=photo.width/2048
        ctx.saveGState()
        defer {ctx.restoreGState()}
        ctx.translateBy(x:photo.minX+cx*k,y:photo.maxY-cy*photo.height/768)
        ctx.concatenate(CGAffineTransform(a:17.5*k,b:(night || dusk || dawn ? 1:1.5)*k,c:0,d:(dawn ? 17.5:17)*k,tx:0,ty:0))
        let enamel=NSColor(srgbRed:dusk ? 0.96:0.94,green:dusk ? 0.88:0.93,blue:dusk ? 0.65:0.90,alpha:1)
        ctx.setFillColor(enamel.cgColor)
        ctx.fillEllipse(in:CGRect(x:-0.65,y:-0.65,width:1.30,height:1.30))
        let m=CGFloat(minutes(at:date,in:zone))
        let ink=NSColor(srgbRed:0.04,green:0.077,blue:0.121,alpha:1).cgColor
        ctx.setStrokeColor(ink);ctx.setFillColor(ink);ctx.setLineCap(.round)
        func hand(_ period:CGFloat,_ reach:CGFloat,_ width:CGFloat) {
            let angle=2*CGFloat.pi*m/period
            ctx.setLineWidth(width);ctx.move(to:.zero)
            ctx.addLine(to:CGPoint(x:sin(angle)*reach,y:cos(angle)*reach));ctx.strokePath()
        }
        hand(720,0.55,max(0.178,0.78/(k*17.5)))
        hand(60,0.83,max(0.120,0.58/(k*17.5)))
        ctx.fillEllipse(in:CGRect(x:-0.11,y:-0.11,width:0.22,height:0.22))
    }
}
#endif
