import Cocoa

// Measured in the untrimmed source photograph, from its top left. The 2D
// view and the Metal pass must share one lens across all window sizes.
struct CityPlate {
    let focus,top,bottom:CGFloat
    let sky:Float
    let leftMatte:CGFloat
    let obstructions:[(Float,Float,Float)]
    init(_ focus:CGFloat,_ top:CGFloat,_ bottom:CGFloat,_ sky:Float,_ obstructions:[(Float,Float,Float)],leftMatte:CGFloat=0.31) {
        self.focus=focus;self.top=top;self.bottom=bottom
        self.sky=sky;self.obstructions=obstructions;self.leftMatte=leftMatte
    }
    #if BASIC
    static let all=[String:CityPlate]()
    #else
    static let all:[String:CityPlate]=[
        "paris-morning":CityPlate(0.498,0.233,1.00,0.822,[(0.44,0.56,0.713),(0.466,0.535,0.475),(0.484,0.516,0.322)]),
        "paris-day":CityPlate(0.501,0.077,0.950,0.626,[(0.415,0.59,0.541),(0.456,0.546,0.404),(0.478,0.521,0.137)]),
        "paris-dusk":CityPlate(0.301,0.087,0.987,0.546,[(0.255,0.347,0.424),(0.278,0.324,0.224),(0.29,0.314,0.12),(0.338,0.367,0.464)]),
        "paris-night":CityPlate(0.405,0.128,0.978,0.520,[(0,0.149,0.340),(0.135,0.363,0.443),(0.361,0.449,0.406),(0.390,0.421,0.166),(0.492,0.535,0.403)]),
    ]
    #endif
    func crop(_ source:CGSize,card:CGRect)->CGRect {
        let aspect=card.width/max(1,card.height)
        let h=bottom-top
        let w=h*aspect*source.height/source.width
        let place=max(0.568,min(0.692,0.548+0.051*aspect))
        // A wide banner can extend on the time side only. Never enlarge a
        // vertical landmark disproportionately or lose its spire or waterline.
        let left=min(1-w,max(-leftMatte*w,focus-place*w))
        return CGRect(x:left*source.width,y:(1-bottom)*source.height,width:w*source.width,height:h*source.height)
    }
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
    // The bridge has one daytime exposure. Keep the texture of that original
    // and its exact projection in all modes. Grade it once per solar step,
    // before sharing it with AppKit and Metal. Positive steps are evening.
    static func bridgeLight(_ c:CGContext,step:Int) {
        guard step != 0,let bytes=c.data,c.width==1018,c.height==311 else{return}
        let amount=Double(abs(step))/64,dawn=step<0
        func ramp(_ x:Double)->Double {
            let t=min(1,max(0,x))
            return t*t*(3-2*t)
        }
        let sun=(0..<c.width).map { x -> Double in
            let u=(Double(x)/Double(c.width)-(dawn ? 0.35:0.83))/0.32
            return exp(-u*u)
        }
        for y in 0..<c.height {
            let a=Double(y)/Double(c.height)
            let low=ramp(a/0.47)
            let horizon=exp(-pow((a-0.44)/0.22,2))
            let skyBase=(dawn ? 0.59:0.30)+low*(dawn ? 0.32:0.40)
            var p=bytes.advanced(by:y*c.bytesPerRow).assumingMemoryBound(to:UInt8.self)
            for x in 0..<c.width {
                let r=Double(p[0]),g=Double(p[1]),b=Double(p[2])
                let lum=0.23*r+0.68*g+0.09*b
                // Blue air and bright clouds admit the colour of the horizon.
                // Leave the neutral steel, cables and blue glass in silhouette.
                let air=ramp((b-r+9)/24)*ramp((lum-83)/62)*(1-ramp((a-0.38)/0.20))
                let warmth=(0.32+0.68*sun[x])*horizon*air
                let highlights=ramp((lum-124)/118)*ramp((r-b+12)/43)
                let exposure=(dawn ? 0.48:0.27)*(1-air)+skyBase*air
                let glint=highlights*(dawn ? 0.44:0.79)
                let reflected=exposure+glint
                let rr=r*reflected + warmth*(dawn ? 81:137)+7
                let gg=g*(exposure+glint*0.72) + warmth*(dawn ? 25:33)+10
                let bb=b*(exposure+glint*0.45) - warmth*(dawn ? 36:79)+(dawn ? 29:26)
                p[0]=UInt8(clamping:Int((r+(rr-r)*amount).rounded()))
                p[1]=UInt8(clamping:Int((g+(gg-g)*amount).rounded()))
                p[2]=UInt8(clamping:Int((b+(bb-b)*amount).rounded()))
                p+=4
            }
        }
    }

    func horizon()->[Float] {
        (0..<512).map { i in
            let x=(Float(i)+0.5)/512
            var y=sky
            for (a,b,h) in obstructions where a<=x && x<=b {y=min(y,h)}
            return y
        }
    }
}

extension ClockView {
    // ImageIO downsamples the JPEG as it is decoded. Only the visible height
    // of the composition dictates how much source detail a portrait needs.
    func sourceWidth(for key:String,dimensions:CGSize)->Int {
        guard let optic=CityPlate.all[key] else{return photoRasterWidth}
        let info=canvas
        let city=key.split(separator:"-").first!
        let slot=displayedCities.firstIndex{photoRegionKeys[$0]==city} ?? 0
        let rect=info.card(top:layoutHeight-10-CGFloat(grid.row(slot)*100),slot:slot)
        let photo=info.kind(slot).photo(rect)
        let crop=optic.crop(dimensions,card:photo)
        let backing=window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
        let overhead:CGFloat=1.05
        let needed=photo.height*info.scale*backing*overhead*dimensions.width/max(1,crop.height)
        return min(Int(dimensions.width),max(128,Int(ceil(needed/64))*64))
    }
}
