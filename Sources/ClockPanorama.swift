import Foundation

// Focus rectangles are measured on the original JPEG from its top left.
// Return a source-pixel crop from the bottom left for both AppKit and Metal.
enum ClockPanorama {
    private static let boxes: [String:[Double]] = {
        // Most cities use the same framing throughout the day. Expand this
        // lossless compact table once to keep the original per-photo lookup.
        struct Compact: Decodable {
            let four, eight, overrides: [String:[Double]]
        }
        let text = #"""
{"four":{"abudhabi":[0.419,0.462,0.186,0.51],"algiers":[0.598,0.547,0.425,0.33],"almaty":[0.453,0.493,0.252,0.53],"amsterdam":[0.5,0.38,0.55,0.57],"athens":[0.562,0.456,0.267,0.348],"bangkok":[0.5,0.407,0.346,0.79],"baoding":[0.633,0.476,0.368,0.468],"barcelona":[0.536,0.143,0.37,0.27],"beijing":[0.5,0.505,0.65,0.73],"bengaluru":[0.474,0.425,0.317,0.795],"berlin":[0.5,0.436,0.635,0.724],"bogota":[0.325,0.51,0.185,0.49],"boston":[0.689,0.652,0.274,0.61],"brasilia":[0.45,0.401,0.641,0.41],"brisbane":[0.76,0.49,0.44,0.65],"brussels":[0.296,0.397,0.265,0.719],"bucharest":[0.503,0.464,0.466,0.8],"budapest":[0.72,0.611,0.395,0.313],"buenosaires":[0.5,0.286,0.128,0.36],"busan":[0.49,0.513,0.325,0.389],"cairo":[0.602,0.485,0.24,0.42],"capetown":[0.503,0.477,0.204,0.35],"casablanca":[0.543,0.445,0.165,0.658],"changchun":[0.5,0.492,0.31,0.308],"changsha":[0.512,0.412,0.19,0.55],"changzhou":[0.4665,0.43,0.258,0.5],"chengdu":[0.47,0.697,0.28,0.144],"chennai":[0.511,0.455,0.117,0.374],"chicago":[0.134,0.508,0.196,0.5],"chongqing":[0.568,0.409,0.591,0.519],"copenhagen":[0.465,0.525,0.355,0.72],"dalian":[0.479,0.42,0.302,0.605],"dallas":[0.628,0.562,0.277,0.318],"delhi":[0.473,0.465,0.19,0.42],"dhaka":[0.498,0.676,0.48,0.386],"doha":[0.468,0.488,0.398,0.265],"dongguan":[0.317,0.475,0.175,0.706],"dubai":[0.653,0.52,0.364,0.619],"dublin":[0.5,0.64,0.38,0.39],"edinburgh":[0.305,0.491,0.227,0.762],"foshan":[0.55,0.55,0.34,0.3],"frankfurt":[0.45,0.44,0.62,0.6],"fuzhou":[0.51,0.528,0.369,0.49],"geneva":[0.195,0.38,0.198,0.71],"guangzhou":[0.5,0.486,0.143,0.682],"guiyang":[0.659,0.393,0.264,0.486],"hamburg":[0.326,0.567,0.257,0.652],"hangzhou":[0.518,0.427,0.408,0.548],"hanoi":[0.44,0.32,0.44,0.59],"harbin":[0.813,0.46,0.124,0.611],"hefei":[0.702,0.51,0.229,0.457],"helsinki":[0.39,0.41,0.178,0.432],"hochiminh":[0.276,0.629,0.144,0.448],"hongkong":[0.5,0.532,0.44,0.65],"houston":[0.47,0.605,0.482,0.468],"huizhou":[0.178,0.533,0.34,0.441],"hyderabad":[0.54,0.558,0.544,0.292],"istanbul":[0.717,0.621,0.27,0.52],"jakarta":[0.51,0.57,0.34,0.54],"jiaxing":[0.333,0.675,0.237,0.355],"jinan":[0.419,0.47,0.195,0.52],"jinhua":[0.608,0.366,0.205,0.302],"johannesburg":[0.628,0.469,0.22,0.418],"karachi":[0.465,0.252,0.31,0.416],"krakow":[0.25,0.42,0.21,0.49],"kualalumpur":[0.536,0.388,0.305,0.333],"kunming":[0.463,0.476,0.171,0.549],"kuwaitcity":[0.483,0.36,0.127,0.65],"lagos":[0.487,0.481,0.84,0.72],"lima":[0.159,0.568,0.181,0.698],"linyi":[0.488,0.265,0.434,0.478],"lisbon":[0.66,0.289,0.461,0.54],"london":[0.875,0.47,0.195,0.62],"losangeles":[0.57,0.33,0.36,0.406],"luoyang":[0.493,0.596,0.406,0.405],"luxembourg":[0.412,0.669,0.31,0.64],"madrid":[0.728,0.326,0.29,0.65],"manchester":[0.36,0.47,0.36,0.4],"manila":[0.39,0.36,0.275,0.604],"melbourne":[0.47,0.488,0.39,0.645],"mexico":[0.5,0.332,0.425,0.405],"miami":[0.495,0.421,0.34,0.682],"milan":[0.56,0.33,0.49,0.64],"montreal":[0.441,0.463,0.29,0.37],"moscow":[0.247,0.605,0.255,0.54],"mumbai":[0.578,0.208,0.5,0.365],"munich":[0.322,0.343,0.205,0.46],"nairobi":[0.574,0.634,0.244,0.428],"nanchang":[0.422,0.406,0.296,0.48],"nanjing":[0.55,0.45,0.41,0.46],"nanning":[0.446,0.461,0.325,0.575],"nantong":[0.532,0.596,0.206,0.372],"ningbo":[0.53,0.606,0.395,0.421],"osaka":[0.501,0.421,0.207,0.311],"oslo":[0.418,0.517,0.194,0.325],"panamacity":[0.208,0.463,0.315,0.353],"paris":[0.502,0.453,0.178,0.672],"perth":[0.531,0.426,0.267,0.477],"prague":[0.45,0.3,0.22,0.58],"qingdao":[0.579,0.499,0.405,0.522],"quanzhou":[0.392,0.747,0.213,0.397],"rio":[0.464,0.387,0.104,0.252],"riyadh":[0.494,0.488,0.112,0.408],"rome":[0.336,0.375,0.405,0.665],"rotterdam":[0.84,0.431,0.256,0.48],"santiago":[0.447,0.345,0.177,0.52],"seattle":[0.521,0.525,0.158,0.786],"seoul":[0.425,0.365,0.144,0.66],"shanghai":[0.4,0.407,0.211,0.81],"shaoxing":[0.473,0.442,0.348,0.468],"shenyang":[0.47,0.532,0.098,0.474],"shijiazhuang":[0.645,0.389,0.258,0.432],"singapore":[0.76,0.457,0.319,0.74],"stockholm":[0.47,0.52,0.405,0.59],"suzhou":[0.622,0.61,0.304,0.39],"taipei":[0.226,0.417,0.185,0.718],"taiyuan":[0.704,0.438,0.305,0.452],"taizhou":[0.622,0.585,0.357,0.514],"tehran":[0.36,0.62,0.29,0.47],"telaviv":[0.625,0.31,0.328,0.518],"tianjin":[0.458,0.582,0.32,0.42],"tokyo":[0.5,0.592,0.46,0.288],"toronto":[0.26,0.53,0.28,0.58],"vancouver":[0.618,0.588,0.42,0.603],"vienna":[0.498,0.347,0.468,0.557],"vladivostok":[0.379,0.314,0.235,0.594],"warsaw":[0.729,0.464,0.178,0.47],"washington":[0.592,0.383,0.102,0.692],"weifang":[0.79,0.36,0.38,0.524],"wellington":[0.204,0.566,0.175,0.536],"wenzhou":[0.402,0.564,0.301,0.275],"wuhan":[0.52,0.35,0.59,0.68],"wuxi":[0.612,0.473,0.29,0.39],"xiamen":[0.351,0.508,0.25,0.594],"xian":[0.476,0.274,0.435,0.508],"xuzhou":[0.616,0.595,0.218,0.321],"yantai":[0.697,0.403,0.328,0.565],"zhengzhou":[0.497,0.418,0.204,0.427],"zhuhai":[0.704,0.44,0.39,0.544],"zurich":[0.337,0.545,0.215,0.53]},"eight":{"auckland":[0.782,0.428,0.212,0.635],"brazil":[0.605,0.488,0.2,0.962],"newyork":[0.738,0.485,0.136,0.89],"pacific":[0.718,0.411,0.198,0.722],"shenzhen":[0.754,0.46,0.126,0.85],"sydney":[0.674,0.413,0.272,0.54]},"overrides":{"brazil-evening":[0.608,0.487,0.204,0.974],"brazil-night":[0.608,0.487,0.204,0.974]}}
"""#
        let compact = try! JSONDecoder().decode(Compact.self,from:Data(text.utf8))
        var result = [String:[Double]]()
        for (group,slots) in [(compact.four,["day","dusk","morning","night"]),
                              (compact.eight,["afternoon","dawn","dusk","evening","morning","night","noon","sunset"])] {
            for (city,box) in group {
                for slot in slots { result[city+"-"+slot] = box }
            }
        }
        result.merge(compact.overrides) { _, replacement in replacement }
        return result
    }()
    static func crop(_ size:CGSize, card:CGRect, key:String, trim:CGFloat=0, text:Bool=true) -> CGRect {
        guard size.width>0, size.height>0, card.width>0, card.height>0 else {return CGRect(origin:.zero,size:size)}
        let box=boxes[key] ?? [0.5,0.58,0.34,0.44]
        let city=key.prefix { $0 != "-" }
        let x=max(0,min(1,(CGFloat(box[0])-trim)/(1-trim)))
        let y=max(0,min(1,(CGFloat(box[1])-trim/2)/(1-trim)))
        let bw=CGFloat(box[2])/(1-trim), bh=CGFloat(box[3])/(1-trim)
        let aspect=card.width/card.height
        let ratio=aspect*size.height/size.width
        // Preserve the reviewed shorelines, but never extend the matte
        // indefinitely as the last row expands to an ultrawide display.
        let exposure:CGFloat
        switch city {
        case "pacific": exposure=0.956
        case "shenzhen": exposure=0.940
        case "newyork": exposure=0.854
        case "brazil": exposure=0.863
        case "london","sydney","auckland": exposure=0.927
        default: exposure=0
        }
        let reach=max(0,min(1,(aspect-1.65)/1.35))
        // A left-side tower can otherwise sit entirely under the time.
        let leftSubject=max(0,min(1,(0.46-x)/0.24))
        let tower=max(0,min(1,(bh*ratio-1.3)/0.55))
        let shoulder=max(0.10*leftSubject,0.14*tower)
        let limit:CGFloat = text ? reach*(exposure>0 ? 0.46:0.32+shoulder) : 0
        let desired=max(exposure,bh+min(0.10,bh*0.22))
        let h=min(1,max(1/ratio,min(desired,1/(ratio*(1-limit)))))
        let w=h*ratio
        // Clamp the preferred position to the interval where the whole
        // subject fits. If it cannot fit, keep its centre and crop both ends.
        let placement:CGFloat = text ? 0.52+0.15*min(1,aspect) : 0.50
        let dx=min(max(0,(w-bw)/2),w*(placement-0.5))
        // Only shift farther than right alignment when the subject
        // would land under the clock at the left of the photograph.
        let relief=max(0,min(1,(0.54-x)/0.22))
        let extra=max(0,limit*w-max(0,w-1))*relief
        let left=min(1-w,max(min(0,1-w)-extra,x-w/2-dx))
        let dy=min(max(0,(h-bh)/2),0.065*h)
        let spare=max(0,(h-bh)/2)
        let center=y-h/2
        let free=1-h
        let preferred:CGFloat
        switch city {
        case "newyork","brazil": preferred=0
        case "pacific": preferred=min(free*0.10,0.027)
        case "shenzhen": preferred=min(free*0.24,0.033)
        case "london": preferred=min(free*0.43,0.080)
        case "auckland": preferred=min(free*0.49,0.083)
        case "sydney": preferred=min(free*0.69,0.124)
        default: preferred=center+dy
        }
        var origin=min(center+spare,max(center-spare,preferred))
        // On these tall originals the silhouette is defined by the spire,
        // whereas the middle of the column alone is unrecognizable.
        switch city {
        case "barcelona","buenosaires","santiago","kualalumpur":
            origin=max(center-0.44*h,min(origin,y-bh/2-0.025*h))
        default: break
        }
        let top=min(free,max(0,origin))
        return CGRect(x:left*size.width,y:(1-h-top)*size.height,
                      width:w*size.width,height:h*size.height)
    }
}
