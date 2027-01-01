import Cocoa

// The retired lens catalog is retained as an empty fixture for Paris checks.
// Current framing is computed by ClockPanorama and WeatherPlate.
struct CityPlate {
    static let all=[String:CityPlate]()
    // A bounded warm-light correction belongs on the cached photograph.
    // Static, battery, and hardware passes must not change bridge brightness.
    static func goldenGate(_ c:CGContext) {
        guard let base=c.data else{return}
        let values=(0...255).map {i -> (Int,Int,Int) in
            let t=max(0,min(1,(Double(i)/255-0.025)/0.215))
            let a=Double(i)*t*t*(3-2*t)
            return (Int((a*0.192).rounded()),Int((a*0.043).rounded()),Int((a*0.175).rounded()))
        }
        for y in 0..<c.height {
            var p=base.advanced(by:y*c.bytesPerRow).assumingMemoryBound(to:UInt8.self)
            for _ in 0..<c.width {
                let r=Int(p[0]),g=Int(p[1]),b=Int(p[2])
                if r>b && g>b {
                    let d=values[min(r-b,(23*(g-b)+5)/10)]
                    p[0]=UInt8(clamping:r-d.0);p[1]=UInt8(clamping:g-d.1);p[2]=UInt8(clamping:b+d.2)
                }
                p+=4
            }
        }
    }
}
