import AppKit

// Normalized from the top left of each source photo, before aspect fill.
// At sunrise five photos already carry the light source and reflection.
let clockSkyPositions: [ClockDayPart: [String: CGPoint]] = [
    .dawn: [
        "shenzhen": CGPoint(x: 0.553, y: 0.395),
        "tokyo": CGPoint(x: 0.442, y: 0.413),
        "pacific": CGPoint(x: 0.947, y: 0.351),
        "london": CGPoint(x: 0.378, y: 0.416),
    ],
    .morning: [
        "shenzhen": CGPoint(x: 0.405, y: 0.300),
        "rio": CGPoint(x: 0.384, y: 0.260),
        "tokyo": CGPoint(x: 0.460, y: 0.274),
        "newyork": CGPoint(x: 0.385, y: 0.320),
        "pacific": CGPoint(x: 0.900, y: 0.225),
        "london": CGPoint(x: 0.349, y: 0.322),
        "sydney": CGPoint(x: 0.420, y: 0.333),
        "auckland": CGPoint(x: 0.413, y: 0.315),
        "singapore": CGPoint(x: 0.370, y: 0.292),
    ],
    .noon: [
        "shenzhen": CGPoint(x: 0.568, y: 0.213),
        "rio": CGPoint(x: 0.538, y: 0.185),
        "tokyo": CGPoint(x: 0.624, y: 0.193),
        "newyork": CGPoint(x: 0.575, y: 0.188),
        "pacific": CGPoint(x: 0.539, y: 0.204),
        "london": CGPoint(x: 0.538, y: 0.177),
        "sydney": CGPoint(x: 0.511, y: 0.253),
        "auckland": CGPoint(x: 0.563, y: 0.218),
        "singapore": CGPoint(x: 0.515, y: 0.160),
    ],
    .afternoon: [
        "shenzhen": CGPoint(x: 0.835, y: 0.260),
        "rio": CGPoint(x: 0.929, y: 0.280),
        "tokyo": CGPoint(x: 0.900, y: 0.289),
        "newyork": CGPoint(x: 0.900, y: 0.234),
        "pacific": CGPoint(x: 0.368, y: 0.285),
        "london": CGPoint(x: 0.761, y: 0.240),
        "sydney": CGPoint(x: 0.881, y: 0.258),
        "auckland": CGPoint(x: 0.887, y: 0.271),
        "singapore": CGPoint(x: 0.714, y: 0.223),
    ],
    .dusk: [
        "shenzhen": CGPoint(x: 0.926, y: 0.422),
        "rio": CGPoint(x: 0.455, y: 0.388),
        "tokyo": CGPoint(x: 0.949, y: 0.376),
        "newyork": CGPoint(x: 0.939, y: 0.340),
        "pacific": CGPoint(x: 0.190, y: 0.360),
        "london": CGPoint(x: 0.927, y: 0.373),
        "sydney": CGPoint(x: 0.862, y: 0.369),
        "auckland": CGPoint(x: 0.956, y: 0.392),
        "singapore": CGPoint(x: 0.339, y: 0.415),
    ],
    .night: [
        "shenzhen": CGPoint(x: 0.585, y: 0.255),
        "rio": CGPoint(x: 0.557, y: 0.221),
        "tokyo": CGPoint(x: 0.644, y: 0.214),
        "newyork": CGPoint(x: 0.616, y: 0.183),
        "pacific": CGPoint(x: 0.541, y: 0.239),
        "london": CGPoint(x: 0.437, y: 0.195),
        "sydney": CGPoint(x: 0.468, y: 0.285),
        "auckland": CGPoint(x: 0.581, y: 0.262),
        "singapore": CGPoint(x: 0.619, y: 0.165),
    ],
]

// These existing sunrise disks sit below the clock text at full width.
// A small, right-anchored crop places each original disk left of the text.
let clockSunriseLeadingCrop: [String: CGFloat] = [
    "rio-morning": 0.084,
    "newyork-morning": 0.020,
    "auckland-morning": 0.096,
    "singapore-morning": 0.133,
]

func clockSkyCenter(_ anchor:CGPoint, image:NSRect) -> CGPoint {
    CGPoint(x:image.minX+anchor.x*image.width,y:image.maxY-anchor.y*image.height)
}

func drawClockSky(_ anchor:CGPoint,part:ClockDayPart,date:Date,south:Bool,image:NSRect,card:NSRect) {
    guard let c=NSGraphicsContext.current?.cgContext else {return}
    let center=clockSkyCenter(anchor,image:image)
    let unit=min(card.height,card.width/2.5,image.width/3)
    let r=unit*(part == .night ? 0.021:0.029)
    guard card.insetBy(dx:-r*10,dy:-r*10).contains(center) else {return}
    c.saveGState()
    defer {c.restoreGState()}
    c.translateBy(x:center.x,y:center.y)
    c.setBlendMode(.screen)
    func glow(_ color:NSColor,_ alpha:CGFloat,_ radius:CGFloat) {
        let stops:[CGFloat]=[1,0.73,0.30,0.07,0]
        let colors=stops.map { color.withAlphaComponent(alpha*$0).cgColor }
        let gradient=CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:colors as CFArray,locations:[0,0.14,0.37,0.68,1])!
        c.drawRadialGradient(gradient,startCenter:.zero,startRadius:0,endCenter:.zero,endRadius:radius,options:[])
    }
    if part == .night {
        guard card.insetBy(dx:r,dy:r).contains(center) else {return}
        let moon=MoonLight.texture(at:date)
        guard moon.light>0.015 else {return}
        glow(NSColor(srgbRed:0.84,green:0.91,blue:1,alpha:1),0.16*moon.light,r*6)
        glow(.white,0.17*moon.light,r*2.1)
        if south {c.rotate(by:.pi)}
        c.interpolationQuality = .high
        c.draw(moon.image,in:CGRect(x:-r,y:-r,width:r*2,height:r*2))
        return
    }
    // Preserve the clouds and skyline beneath scattered light. At the
    // horizon use residual light only, with no disk in front of buildings.
    let horizon=part == .dawn || part == .dusk
    let tint=part == .noon ? NSColor(srgbRed:1,green:0.98,blue:0.92,alpha:1)
        : NSColor(srgbRed:1,green:horizon ? 0.52:0.81,blue:horizon ? 0.18:0.51,alpha:1)
    if horizon {
        c.scaleBy(x:1.9,y:0.65)
        glow(tint,0.21,r*11)
        glow(tint,0.105,r*4.2)
    } else {
        // Daylight diffuses through the photographed clouds. A large
        // opaque disc would look like a second moon at desktop size.
        glow(tint,0.19,r*16)
        glow(tint,0.23,r*5.9)
        glow(.white,0.47,r*1.55)
    }
}

// A single small light map shared across cities. Approximate synodic phase
// drives the illuminated hemisphere. Unlit pixels leave the sky untouched.
enum MoonLight {
    struct Map {let interval:Int, image:CGImage, light:CGFloat}
    private static var last:Map?
    static func texture(at date:Date)->Map {
        let interval=Int(floor(date.timeIntervalSince1970/21600))
        if let last,last.interval==interval {return last}
        // Reference new moon at 2000-01-06 18:14 UTC.
        let days=(Double(interval)*21600-947182440)/86400
        let angle=2*Double.pi*days/29.53058885
        let side=sin(angle), front = -cos(angle)
        let size=64
        let ctx=CGContext(data:nil,width:size,height:size,bitsPerComponent:8,bytesPerRow:size*4,
                          space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        let data=ctx.data!.assumingMemoryBound(to:UInt8.self)
        for j in 0..<size {for i in 0..<size {
            let x=(Double(i)-31.5)/32, y=(Double(j)-31.5)/32
            let z2=1-x*x-y*y
            guard z2>0 else {continue}
            let z=sqrt(z2)
            let incidence=front*z+side*(0.96*x+0.28*y)
            guard incidence>0 else {continue}
            let detail=0.85+0.09*sin(9*x+sin(7*y))*cos(8*y)+0.055*sin(21*x-7*y)*cos(17*y)
            let light=detail*min(1,z*3)*pow(incidence,0.31)
            let n=(j*size+i)*4
            data[n]=UInt8(light*241);data[n+1]=UInt8(light*241)
            data[n+2]=UInt8(light*222);data[n+3]=UInt8(light*255)
        }}
        let result=Map(interval:interval,image:ctx.makeImage()!,light:(1+front)/2)
        last=result
        return result
    }
}

// The photo is a fixed view. Gate its decorative light by topocentric altitude,
// local civil time and twilight. Keep the phase texture independent of visibility.
enum ManhattanMoon {
    static func sky(at date: Date, place: ClockLocation) -> (moon: Double, sun: Double) {
        let d = date.timeIntervalSince1970 / 86400 - 10957.5
        let rad = Double.pi / 180
        let latitude = place.latitude * rad
        let sidereal = (280.46061837 + 360.98564736629*d + place.longitude) * rad
        let tilt = (23.4393 - 0.00000036*d) * rad
        func altitude(_ longitude: Double, _ beta: Double) -> Double {
            let ra = atan2(sin(longitude)*cos(tilt) - tan(beta)*sin(tilt), cos(longitude))
            let dec = asin(sin(beta)*cos(tilt) + cos(beta)*sin(tilt)*sin(longitude))
            return asin(sin(latitude)*sin(dec) + cos(latitude)*cos(dec)*cos(sidereal-ra))
        }
        // Principal lunar periodic terms (Meeus, Astronomical Algorithms, ch. 47).
        let elongation = (297.8502 + 12.19074912*d) * rad
        let solarAnomaly = (357.5291 + 0.98560028*d) * rad
        let anomaly = (134.9634 + 13.06499295*d) * rad
        let argument = (93.2721 + 13.22935024*d) * rad
        let twice = 2*elongation
        var longitude = 218.31645 + 13.17639648*d
        longitude += 6.289*sin(anomaly) + 1.274*sin(twice-anomaly) + 0.658*sin(twice)
        longitude += 0.214*sin(2*anomaly) - 0.186*sin(solarAnomaly) - 0.114*sin(2*argument)
        longitude += 0.059*sin(twice-2*anomaly) + 0.057*sin(twice-solarAnomaly-anomaly)
        var beta = 5.128*sin(argument) + 0.280*sin(anomaly+argument) + 0.277*sin(anomaly-argument)
        beta += 0.173*sin(twice-argument) + 0.055*sin(twice-anomaly+argument)
        beta += 0.046*sin(twice-anomaly-argument) + 0.033*sin(twice+argument)
        let distance = 385001 - 20905*cos(anomaly) - 3699*cos(twice-anomaly) - 2956*cos(twice)
        let geocentric = altitude(longitude*rad,beta*rad)
        let moon = atan2(sin(geocentric) - 6378/distance,cos(geocentric)) / rad
        let sun = 280.46646 + 0.98564736*d + 1.915*sin(solarAnomaly) + 0.020*sin(2*solarAnomaly)
        return (moon,altitude(sun*rad,0)/rad)
    }

    static func opacity(at date: Date, place: ClockLocation) -> CGFloat {
        var calendar = Calendar(identifier:.gregorian)
        calendar.timeZone = place.zone
        let minutes = calendar.component(.hour,from:date)*60 + calendar.component(.minute,from:date)
        let morning = minutes < 720 ? min(1,max(0,Double(360-minutes)/60)) : 1
        guard morning > 0 else { return 0 }
        let position = sky(at:date,place:place)
        let clearance = min(1,max(0,(position.moon-1)/5))
        let darkness = min(1,max(0,(-position.sun-6)/6))
        return CGFloat(morning * clearance * darkness)
    }
}
