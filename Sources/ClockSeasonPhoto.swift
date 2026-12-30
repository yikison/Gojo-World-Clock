import Foundation
import CoreGraphics
import CryptoKit

// Source-space art direction, not real-time weather or photographs of four seasons.
// Coordinates are fractions from the TOP LEFT of the original, before layout crop.
// A crop/plate/film replacement defaults to identity until that exact plate is reviewed.
enum ClockSeasonPhoto {
    struct Spot {
        let x, y, rx, ry: Double
        let light: Bool
        init(_ x: Double,_ y: Double,_ rx: Double,_ ry: Double,_ light: Bool = false) {
            self.x=x; self.y=y; self.rx=rx; self.ry=ry; self.light=light
        }
    }
    struct Profile { let strength: Double; let spots: [Spot] }
    static func profile(_ key:String)->Profile? {
        switch key {
        case "shenzhen-day","shenzhen-morning":
            return .init(strength:0.62, spots:[.init(0.46,0.955,0.59,0.095),.init(0.961,0.866,0.095,0.099)])
        case "brazil-day","brazil-morning":
            return .init(strength:0.59, spots:[.init(0.075,0.846,0.118,0.118),.init(0.937,0.715,0.047,0.042)])
        case "tokyo-day","tokyo-morning":
            return .init(strength:1, spots:[.init(0.295,0.923,0.183,0.105),.init(0.649,0.840,0.114,0.060)])
        case "pacific-day","pacific-morning":
            return .init(strength:0.59, spots:[.init(0.944,0.902,0.075,0.115)])
        case "london-day","london-morning":
            return .init(strength:1, spots:[.init(0.328,0.650,0.079,0.034)])
        case "sydney-day","sydney-morning":
            return .init(strength:0.62, spots:[.init(0.972,0.494,0.041,0.084),.init(0.513,0.534,0.028,0.028)])
        case "auckland-day","auckland-morning":
            // The Rangitoto silhouette has no identifiable deciduous canopy. Shape
            // only the island's interior light, never its boundary or the blue harbour.
            return .init(strength:0.68, spots:[.init(0.218,0.620,0.051,0.010,true)])
        case "newyork-day","newyork-morning":
            // Full urban distant view. Restrict seasonal light to two masonry faces;
            // never repaint the sky, broad city panorama or the actual Central Park film.
            return .init(strength:0.86,spots:[.init(0.230,0.872,0.018,0.115,true),.init(0.348,0.931,0.016,0.052,true)])
        case "singapore-morning":
            return .init(strength:0.72,spots:[.init(0.918,0.695,0.043,0.024,true)])
        case "singapore-day":
            // Equatorial: no temperate foliage cycle. A very small two-monsoon change.
            return .init(strength:0.35,spots:[.init(0.954,0.444,0.047,0.196)])
        case "paris-day":
            return .init(strength:1, spots:[.init(0.165,0.967,0.082,0.067)])
        default: return nil
        }
    }
    // Saturation/hue and mask edges are continuous. Never add a whole-frame tint.
    static func month(_ date:Date,_ zone:TimeZone) -> Int {
        var cal=Calendar(identifier:.gregorian); cal.timeZone=zone
        return cal.component(.month,from:date)
    }
    static func tuning(_ month:Int,south:Bool,key:String) -> (Double,Double,Double) {
        // Peak of meteorological summer near mid-July (north), January (south).
        let phase=Double(month-(south ? 1:7)) * .pi/6
        let summer=cos(phase), autumn=sin(phase)
        if key.hasPrefix("singapore-") {
            let phase=Double(month-12) * .pi/6
            let rain=0.58*cos(phase)+0.42*cos(2*phase)
            return (-2*rain, 3*rain, 0.6*rain)
        }
        if key.hasPrefix("pacific-") {
            // Bay coastal vegetation: wetter cold half, drier late summer.
            return (3.8*summer+2.5*autumn, -4.8*summer, -1.9*summer)
        }
        if key.hasPrefix("brazil-") || key.hasPrefix("shenzhen-") {
            // Humid subtropics: a slightly fresher warm half, no temperate leaf fall.
            return (-3.0*summer+1.6*autumn, 6*summer, 1.5*summer)
        }
        return (-3.5*summer+8.0*autumn, 6.0*summer-1.5*autumn, 1.4*summer-4.8*autumn)
    }
    private static let eightHashes: [String:String] = {
        guard let url=Bundle.main.url(forResource:"EightViews",withExtension:"json"),
              let data=try? Data(contentsOf:url) else {return [:]}
        return (try? JSONDecoder().decode([String:String].self,from:data)) ?? [:]
    }()
    static func trusted(_ key:String,url:URL) -> Bool {
        guard let expected=(url.deletingLastPathComponent().lastPathComponent=="Eight" ? eightHashes[key]:hashes[key]),let bytes=try? Data(contentsOf:url,options:.mappedIfSafe) else{return false}
        return SHA256.hash(data:bytes).map{String(format:"%02x",$0)}.joined()==expected
    }
    static func render(_ source:CGImage,key:String,month:Int,south:Bool) -> CGImage {
        guard let p=profile(key), (1...12).contains(month) else{return source}
        let w=source.width,h=source.height
        guard w>0,h>0,let space=CGColorSpace(name:CGColorSpace.sRGB),
              let ctx=CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,space:space,
                                bitmapInfo:CGBitmapInfo.byteOrder32Big.rawValue|CGImageAlphaInfo.premultipliedLast.rawValue),
              let ptr=ctx.data?.assumingMemoryBound(to:UInt8.self) else{return source}
        ctx.setBlendMode(.copy);ctx.draw(source,in:CGRect(x:0,y:0,width:w,height:h))
        let d=tuning(month,south:south,key:key)
        let wf=Double(w),hf=Double(h)
        for s in p.spots {
            let xs=max(0,Int(floor((s.x-s.rx)*wf))), xe=min(w,Int(ceil((s.x+s.rx)*wf)))
            let ys=max(0,Int(floor((s.y-s.ry)*hf))), ye=min(h,Int(ceil((s.y+s.ry)*hf)))
            guard xs<xe,ys<ye else{continue}
            for y in ys..<ye {
                let v=((Double(y)+0.5)/hf-s.y)/s.ry
                for x in xs..<xe {
                    let u=((Double(x)+0.5)/wf-s.x)/s.rx
                    let t=min(1,max(0,(1-u*u-v*v)*2.2))
                    guard t>0 else{continue}
                    let i=(y*w+x)*4,r=Double(ptr[i]),g=Double(ptr[i+1]),b=Double(ptr[i+2])
                    guard ptr[i+3]==255 else{continue}
                    let gate:Double, shift:(Double,Double,Double)
                    if s.light {
                        let lum=(r+2*g+b)/4
                        gate=min(1,max(0,(lum-16)/30))*min(1,max(0,(222-lum)/32))
                        let l=0.46*d.1
                        shift=(l+0.19*d.0,l,l-0.19*d.0)
                    } else {
                        // Green/olive leaves, not blue-green water, cyan glass, concrete
                        // or amber architecture. R may slightly exceed G on olive leaves.
                        gate=min(1,max(0,(g-b-7)/17))*min(1,max(0,(g-r+5)/17))
                           * min(1,max(0,(r-b-3)/13))*min(1,max(0,(g-16)/26))
                        shift=d
                    }
                    let f=t*t*(3-2*t)*gate*p.strength
                    guard f>0 else{continue}
                    ptr[i]=UInt8(clamping:Int((r+shift.0*f).rounded()))
                    ptr[i+1]=UInt8(clamping:Int((g+shift.1*f).rounded()))
                    ptr[i+2]=UInt8(clamping:Int((b+shift.2*f).rounded()))
                }
            }
        }
        return ctx.makeImage() ?? source
    }
    static let hashes:[String:String]=[
        "shenzhen-day":"be376642690757523169edaa2543ded3fa7f725bf9765836b7279fe345c4ba7b",
        "shenzhen-morning":"e4b59fcd4c28be4dfaf0488554fe2a9244a463e19dcc54c467b76ddb5d969ae8",
        "brazil-day":"2bde52a258c7147fe4155bf470da73d1d4d7fbbd9e41654550c55a17224d375a",
        "brazil-morning":"2bde52a258c7147fe4155bf470da73d1d4d7fbbd9e41654550c55a17224d375a",
        "newyork-day":"ee548ab6ee0e6c0fd316ad6e38fe36a4210c62804233fd4afdeab1070fdf7764",
        "newyork-morning":"6ccc34b004ea919dd7a2579a4319060b73596e3c7adcc810a832f7e1d1697368",
        "pacific-day":"dbdf93e94a05eec417fddb5536cabcd0338d96ff8860a46dc64bc703abd4b134",
        "pacific-morning":"f3b09660c8707d60e94c2fad5e075838ca0d44c1e4d1598cbdcba61581171d1c",
        "london-day":"0b1e0ca627b464fbf30796a3df0d1a883fb794281c94225e73a46f4f614a4d46",
        "london-morning":"93f850d9456404705e19dea4116824ef62764b585db13335f18fc377abe03c76",
        "sydney-day":"32cfcb9c0ac3a088792dfb775fd3d985dd6a352699b6f1d1c3d3cb7ed71c2461",
        "sydney-morning":"6fbbb66ef6ab0427996bbd5146188ff4d3ff3f43e2e5bfdc89e04be67683d54d",
        "auckland-day":"287eb86eb0af8914fa95886845c066165730f706d087e5c9d47c062c60dc93ac",
        "auckland-morning":"e37a3f4a64e7165fe4d6e220e4951a97dc68786cbab29fba7a285fa3e95e29da",
        "singapore-day":"ca2b4aa4e43bacb42fc457112ba51f7188f0fd7337c0c95a2711a9369725a4fa",
        "singapore-morning":"c1a218c5845d80ed5be1b3e8dc25f92c341b65962a3882fedb522f564ccf76ec",
        "tokyo-day":"54740b95364db38e30bba2c432a052dded3a33d228d281b21c9f955137c0771e",
        "tokyo-morning":"1c8e39313e7e593c0e899ce75bb34259cf61253abf47f74258b5883dbacf9a7d",
        "paris-day":"11661083cb03d39a8b4f9248ebc898ba84e9f527cd286e71837f0fe5bc011e81",
    ]
}
