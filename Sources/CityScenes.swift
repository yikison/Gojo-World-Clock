#if !BASIC
import Cocoa

// Events are laid out in uncropped photo space. Keep the wire format compact:
// [kind, x0, y0, x1, y1, strength, cycles per 120 s, initial phase].
struct CityScore:Decodable {
    struct Event:Decodable {
        static let names="traffic tail ferry sail birds beacon windows glint leaves mist ripple foam shade lantern plume spray launch bend dial jet mirror flag".split(separator:" ")
        let area,style:V4
        init(from decoder:Decoder)throws {
            var row=try decoder.unkeyedContainer()
            let kind=try row.decode(String.self)
            guard let id=Self.names.firstIndex(of:Substring(kind)) else {
                throw DecodingError.dataCorruptedError(in:row,debugDescription:kind)
            }
            var v=[Float]()
            while !row.isAtEnd { v.append(try row.decode(Float.self)) }
            guard v.count==7,v.prefix(4).allSatisfy({(0...1).contains($0)}),v[4]>0,
                  (1...40).contains(v[5]),v[5].rounded()==v[5],(0..<1).contains(v[6]) else {
                throw DecodingError.dataCorruptedError(in:row,debugDescription:"Invalid event "+kind)
            }
            area=V4(v[0],v[1],v[2],v[3])
            style=V4(Float(id+1),v[4],v[5],v[6])
        }
    }
    let wind:[Float],events:[Event]
    static let all=W.load("CityScenes",[String:Self].self) ?? [:]
    static func uniforms(_ key:String,eco:Bool)->[V4] {
        var data=[V4](repeating:.zero,count:13)
        data[0]=V4(1,1,1,1)
        guard let score=all[key],score.wind.count==4,score.events.count<=6 else{return data}
        data[0]=V4(score.wind)
        let trim=Float(clockSunriseLeadingCrop[key] ?? 0)
        var i=1
        for event in score.events {
            if eco && [3,4,5,17,20].contains(Int(event.style.x)){continue}
            data[i]=(event.area-V4(trim,trim/2,trim,trim/2))/(1-trim)
            data[i+1]=event.style
            i+=2
        }
        return data
    }
}
#endif
