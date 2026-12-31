// swift WorldIcon.swift output.iconset
import AppKit
let dir = URL(fileURLWithPath:CommandLine.arguments[1])
try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
let space = CGColorSpace(name:CGColorSpace.sRGB)!
func color(_ hex:Int,_ a:CGFloat=1)->CGColor {
    CGColor(colorSpace:space,components:[CGFloat(hex>>16)/255,CGFloat((hex>>8)&255)/255,CGFloat(hex&255)/255,a])!
}
func render(_ pt:Int,_ scale:Int) throws {
    let n=pt*scale, tiny=pt<=32
    let c=CGContext(data:nil,width:n,height:n,bitsPerComponent:8,bytesPerRow:0,space:space,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
    let k=CGFloat(n)/1024
    c.translateBy(x:CGFloat(n)/2,y:CGFloat(n)/2)
    c.scaleBy(x:k,y:k)
    func circle(_ r:CGFloat)->CGRect {CGRect(x:-r,y:-r,width:r*2,height:r*2)}
    func gradient(_ colors:[CGColor])->CGGradient {CGGradient(colorsSpace:space,colors:colors as CFArray,locations:nil)!}
    func glow(_ x:CGFloat,_ y:CGFloat,_ r:CGFloat,_ colors:[CGColor]) {
        let p=CGPoint(x:x,y:y)
        c.drawRadialGradient(gradient(colors),startCenter:p,startRadius:0,endCenter:p,endRadius:r,options:.drawsAfterEndLocation)
    }
    func base(_ r:CGFloat)->CGPath {
        let a=r*0.515,b=r*0.884
        let path=CGMutablePath()
        path.move(to:CGPoint(x:0,y:r))
        for i in 0..<4 {
            let m=CGAffineTransform(rotationAngle:-CGFloat(i)*CGFloat.pi/2)
            func p(_ x:CGFloat,_ y:CGFloat)->CGPoint {CGPoint(x:x,y:y).applying(m)}
            path.addLine(to:p(a,r))
            path.addCurve(to:p(b,b),control1:p(0.716*r,r),control2:p(0.815*r,0.953*r))
            path.addCurve(to:p(r,a),control1:p(0.953*r,0.815*r),control2:p(r,0.716*r))
            path.addLine(to:p(r,0))
        }
        path.closeSubpath();return path
    }
    let r:CGFloat=pt==16 ? 448:pt==32 ? 432:412
    c.saveGState()
    c.setShadow(offset:CGSize(width:0,height:-12*k),blur:22*k,color:color(0x051833,0.29))
    c.addPath(base(r));c.setFillColor(color(0x071831));c.fillPath()
    c.restoreGState()
    c.addPath(base(r));c.clip()
    glow(-270,440,930,[color(0x30538B),color(0x0B2049),color(0x040C24)])
    glow(340,-450,610,[color(0x1565A9,0.9),color(0x0262C8,0)])
    c.setLineWidth(9);c.addPath(base(r));c.setStrokeColor(color(0xA6E7FF,0.29));c.strokePath()
    let radius:CGFloat=tiny ? 350:315
    c.saveGState()
    c.addEllipse(in:circle(radius));c.clip()
    glow(-150,248,588,[color(0x62F6FF),color(0x008EEE),color(0x103DB1),color(0x11195A),color(0x041135)])
    glow(210,-290,360,[color(0x00CBEA,0.85),color(0x0089CF,0)])
    c.saveGState()
    c.rotate(by: -0.32)
    c.setStrokeColor(color(0xA9EFFF,tiny ? 0.41:0.54))
    c.setLineWidth(tiny ? 21:10)
    let w=radius*0.54
    c.strokeEllipse(in:CGRect(x:-w,y:-radius,width:w*2,height:radius*2))
    func line(_ a:CGPoint,_ b:CGPoint) { c.move(to:a);c.addLine(to:b);c.strokePath() }
    if pt>16 {line(CGPoint(x:0,y:-radius),CGPoint(x:0,y:radius))}
    for f:CGFloat in (pt>16 ? [-0.5,0,0.5]:[0]) {
        let y=radius*f, x=radius*sqrt(1-f*f)
        c.move(to:CGPoint(x:-x,y:y))
        c.addQuadCurve(to:CGPoint(x:x,y:y),control:CGPoint(x:0,y:y-0.38*radius))
        c.strokePath()
    }
    c.restoreGState()
    c.setStrokeColor(color(0xB6F8FF,0.88));c.setLineWidth(tiny ? 28:17);c.strokeEllipse(in:circle(radius))
    c.restoreGState()
    if !tiny {
        for i in 0..<12 {
            c.saveGState();c.rotate(by:CGFloat(i)*CGFloat.pi/6)
            c.setStrokeColor(color(0xDAFAFF,i%3==0 ? 1:0.72))
            c.setLineCap(.round);c.setLineWidth(i%3==0 ? 17:12)
            line(CGPoint(x:0,y:350),CGPoint(x:0,y:i%3==0 ? 372:358))
            c.restoreGState()
        }
    }
    c.setLineCap(.round)
    c.saveGState()
    c.setShadow(offset:CGSize(width:0,height:-10*k),blur:18*k,color:color(0x00153D,0.8))
    c.setStrokeColor(color(0xFFFFFF));c.setLineWidth(tiny ? 82:52)
    line(.zero,CGPoint(x:-157,y:104))
    c.setLineWidth(tiny ? 69:42)
    line(.zero,CGPoint(x:203,y:161))
    c.restoreGState()
    c.setStrokeColor(color(0xFF8733));c.setLineWidth(tiny ? 29:14)
    if pt>16 {line(CGPoint.zero,CGPoint(x:121,y:-226))}
    c.setFillColor(color(0xFFFFFF));c.fillEllipse(in:circle(tiny ? 54:40))
    c.setFillColor(color(0xFF8533));c.fillEllipse(in:circle(tiny ? 33:25))
    let rep=NSBitmapImageRep(cgImage:c.makeImage()!)
    let file="icon_\(pt)x\(pt)"+(scale==2 ? "@2x":"")+".png"
    try rep.representation(using:.png,properties:[:])!.write(to:dir.appendingPathComponent(file))
}
for pt in [16,32,128,256,512] {for scale in [1,2] {try render(pt,scale)}}
