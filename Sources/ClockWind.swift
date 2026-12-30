#if !BASIC
import Cocoa
import Metal

// Only geometry is stored per city. Coordinates follow the source photograph,
// before aspect-fill, in percent from its top left. Each triplet cuts the sky
// down to a roof, mast, cable or ridge. The soft margin stays above the roof.
enum Horizon {
    // Relative heights for the other skyline pairs. Ten bins across each
    // photo, limited by the lower of the two clear skies (day / night).
    static let skyline:[String:[Int]]=[
        "abudhabi":[55,55,55,55,55,8,13,3,20,30],"algiers":[50,49,45,40,35,32,32,6,28,30],
        "almaty":[46,46,46,45,44,43,42,10,36,36],"amsterdam":[21,21,3,3,3,3,20,26,19,26],
        "barcelona":[40,40,40,40,39,35,17,14,30,30],
        "beijing":[34,34,34,33,34,30,4,6,26,30],"berlin":[35,40,40,36,21,35,28,18,26,27],
        "bogota":[32,33,30,30,26,26,15,12,16,12],"brasilia":[58,54,57,57,54,43,6,6,46,42],
        "brussels":[45,45,45,45,40,44,42,11,40,40],"bucharest":[40,40,38,38,38,24,22,22,32,36],
        "buenosaires":[32,31,30,32,30,32,5,38,35,35],"cairo":[51,55,54,53,51,46,11,48,42,40],
        "capetown":[30,21,9,7,7,8,8,8,13,24],"chicago":[50,51,48,34,31,29,21,13,20,26],
        "copenhagen":[50,46,31,26,22,14,6,4,0,0],"delhi":[48,48,48,46,40,48,7,6,49,48],
        "dhaka":[48,43,43,46,44,29,27,27,39,43],"dubai":[49,51,44,31,27,19,3,30,23,23],
        "dublin":[30,32,33,42,45,52,20,26,50,46],"frankfurt":[33,33,31,19,14,10,33,10,13,17],
        "hanoi":[47,46,45,49,44,45,17,16,40,35],"helsinki":[45,45,45,44,43,42,10,10,42,44],
        "hongkong":[39,38,35,34,26,23,3,25,22,31],"istanbul":[56,57,56,46,43,42,14,10,20,28],
        "karachi":[46,46,46,45,40,32,13,10,38,42],
        "kualalumpur":[55,55,55,54,51,43,6,5,38,32],"lagos":[43,43,43,42,32,0,32,42,47,46],
        "lima":[40,41,39,36,30,17,12,10,11,12],"lisbon":[58,57,58,58,60,31,9,10,41,53],
        "losangeles":[29,27,24,22,27,21,21,18,27,24],"madrid":[37,38,38,40,39,38,3,4,34,34],
        "manila":[12,15,16,15,19,24,26,38,42,42],"melbourne":[33,29,35,44,34,22,5,11,25,30],
        "mexico":[2,0,11,20,23,17,0,9,11,13],"montreal":[32,31,31,29,27,22,22,18,28,30],
        "moscow":[42,36,33,29,15,3,7,0,4,22],"mumbai":[47,41,34,23,30,34,17,8,16,33],
        "osaka":[42,42,41,39,42,38,7,10,30,38],"oslo":[44,45,42,43,39,35,33,30,33,31],
        "paris":[43,43,43,42,39,34,0,24,41,39],"perth":[43,38,39,39,39,23,7,20,18,36],
        "prague":[32,33,30,27,26,18,14,15,31,28],"riyadh":[50,49,48,48,47,38,3,5,40,38],
        "rome":[36,35,35,32,28,38,24,23,23,23],"santiago":[35,33,29,28,24,20,16,4,20,26],
        "seoul":[43,39,41,40,36,32,5,15,29,27],"shanghai":[52,51,50,43,34,12,13,3,11,27],
        "stockholm":[47,45,44,42,38,40,39,4,39,40],
        "tehran":[35,30,28,22,14,10,14,0,20,23],"telaviv":[57,54,55,48,33,33,28,20,21,33],
        "toronto":[49,54,52,48,39,26,22,3,24,21],"vancouver":[33,23,18,14,12,12,15,13,16,14],
        "vienna":[44,40,40,39,38,32,0,12,28,32],
        "warsaw":[42,42,42,40,27,26,22,6,6,33],"zurich":[48,44,43,41,39,34,12,5,35,42]
    ]
    static func heights(_ key:String,_ map:SceneMap)->[Float] {
        if let plate=WeatherPlate.find(key) {return plate.horizon()}
        if let plate=CityPlate.all[key] {return plate.horizon()}
        var top=Float(map.sky[3])
        var cuts:[(Float,Float,Float)]=[]
        switch key.split(separator:"-").first {
        case "pacific":
            top=40
            cuts=[(0,23,43),(35,46,39),(61,68,28),(68,71,24),(71,73,12),(73,78.5,5),(78.5,81,11),(81,85,18),(85,90,27),(90,100,36)]
        case "shenzhen":
            top=58
            cuts=[(28,35,53),(51,61,46),(66,73,51),(73.4,77.8,3),(80,91,48),(94,99,48)]
        case "newyork":
            top=43
            cuts=[(61,71,39),(71,76.5,27),(72.5,75,16),(73.3,74.3,3),(79,82,29)]
        case "brazil":
            top=42
            cuts=[(0,30,40),(43,49,35),(49,53,29),(53,57,21),(57,67,0),(67,70,24),(70,76,36)]
        case "london":
            top=53
            cuts=[(40,49,48),(49,55,29),(52,54,20),(56,65,30),(65,72,48),(72,82,38),(82,85,49),(84.4,89,21),(85.8,87.5,8),(94,100,38)]
        case "sydney":
            top=49
            cuts=[(36,54,45),(54,60,31),(60,64,25),(64,68,16),(68,70,20),(70,73,27),(73,82,34),(82,100,36)]
        case "auckland":
            top=57
            cuts=[(39,50,51),(50,60,46),(59,68,42),(68,74,37),(74,84,40),(77,79.7,10),(84,96,42),(96,100,51)]
        case "tokyo": top=32;cuts=[(73,82,2),(50,73,20),(88,100,17)]
        case "singapore":top=34;cuts=[(29,65,15),(65,100,4)]
        case "rio":top=29;cuts=[(62,92,0)]
        case "bangkok":top=37;cuts=[(52,62,34),(62,73,0),(76,82,30)]
        case "jakarta":top=29;cuts=[(65,73,0)]
        case "vladivostok":top=34;cuts=[(52,61,21),(61,75,0),(75,83,14)]
        case "taipei":top=30;cuts=[(63,72,0)]
        default:
            if let city=key.split(separator:"-").first,let line=skyline[String(city)] {
                // A spire may straddle adjacent bins, especially across two camera positions.
                // Erode the skyline horizontally and limit it to the photo's clear sky.
                return (0..<512).map { x in
                    let bin=x*10/512
                    let ceiling=line[max(0,bin-1)...min(9,bin+1)].min()!
                    return max(0,min(top,Float(ceiling)-5))/100
                }
            }
        }
        return (0..<512).map { i in
            let x=(Float(i)+0.5)/5.12
            var h=top
            for (a,b,y) in cuts where x>=a && x<=b {h=min(h,y)}
            return h/100
        }
    }
}

typealias V4=SIMD4<Float>
// Draw the compact RGBA plate once. After paint returns both clients only
// read it. The CGImage may outlive its NSImage, so it owns a buffer reference.
final class WindRaster:NSImage {
    private(set) var texture:MTLTexture?
    static func make(_ w:Int,_ h:Int,_ paint:(CGContext)->Void)->NSImage? {
        guard let device=WindGPU.shared?.device,device.hasUnifiedMemory else{return nil}
        let a=device.minimumLinearTextureAlignment(for:.rgba8Unorm)
        let stride=(4*w+a-1)/a*a
        let d=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm,width:w,height:h,mipmapped:false)
        d.storageMode = .shared;d.usage = .shaderRead
        let space=CGColorSpaceCreateDeviceRGB(),info=CGImageAlphaInfo.premultipliedLast.rawValue
        guard let buffer=device.makeBuffer(length:stride*h,options:.storageModeShared),
              let texture=buffer.makeTexture(descriptor:d,offset:0,bytesPerRow:stride),
              let context=CGContext(data:buffer.contents(),width:w,height:h,bitsPerComponent:8,bytesPerRow:stride,space:space,bitmapInfo:info) else{return nil}
        paint(context)
        let owner=Unmanaged.passRetained(buffer as AnyObject)
        guard let provider=CGDataProvider(dataInfo:owner.toOpaque(),data:buffer.contents(),size:stride*h,releaseData:{ ref,_,_ in
            Unmanaged<AnyObject>.fromOpaque(ref!).release()
        }) else{owner.release();return nil}
        guard let cg=CGImage(width:w,height:h,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:stride,space:space,
                             bitmapInfo:CGBitmapInfo(rawValue:info),provider:provider,decode:nil,shouldInterpolate:true,intent:.defaultIntent) else{return nil}
        let image=WindRaster(cgImage:cg,size:CGSize(width:w,height:h))
        image.texture=texture
        return image
    }
}

final class WindPhoto {
    let shore:MTLTexture?
    let photo,sky:MTLTexture
    weak var source:NSImage?
    init?(_ gpu:WindGPU,_ source:NSImage,_ scene:ClockScene) {
        self.source=source
        shore=scene.plate?.mask(gpu)
        if let shared=(source as? WindRaster)?.texture {photo=shared}
        else {
            guard let cg=source.cgImage(forProposedRect:nil,context:nil,hints:nil) else{return nil}
            let c=ClockScene.bitmap(cg.width,cg.height)
            c.interpolationQuality = .high;c.draw(cg,in:CGRect(x:0,y:0,width:cg.width,height:cg.height))
            guard let image=gpu.mask(c) else{return nil}
            photo=image
        }
        // One cached residual map per visible photo. No video decoder or frame archive.
        let d=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm,width:512,height:128,mipmapped:false)
        d.usage=[.shaderRead,.shaderWrite]
        guard let clouds=gpu.device.makeTexture(descriptor:d),let command=gpu.queue.makeCommandBuffer(),
              let pass=command.makeComputeCommandEncoder() else{return nil}
        sky=clouds
        let line=Horizon.heights(scene.key,scene.scene)
        let trim:Float=scene.plate != nil ? 0:Float(clockSunriseLeadingCrop[scene.key] ?? 0)
        let roof:[Float]=trim == 0 ? line:line.indices.map { i in
            let j=min(511,Int(trim*512+Float(i)*(1-trim)))
            return max(0,(line[j]-trim/2)/(1-trim))
        }
        pass.setComputePipelineState(gpu.extract)
        pass.setTexture(photo,index:0);pass.setTexture(sky,index:1)
        roof.withUnsafeBytes {pass.setBytes($0.baseAddress!,length:$0.count,index:0)}
        pass.dispatchThreads(MTLSize(width:512,height:128,depth:1),threadsPerThreadgroup:MTLSize(width:16,height:8,depth:1))
        pass.endEncoding();command.commit()
    }
}

// One display surface and command buffer for all visible cities. GPU resources
// are released with their scene. Simulation uses exactly the same render pass.
final class WindGPU {
    static let shared=WindGPU()
    private lazy var fleet=cinemaTexture("Fleet.png")
    #if WIDGET_CHECKS
    var omitFleet=false
    #endif
    let device:MTLDevice,queue:MTLCommandQueue,extract:MTLComputePipelineState,pipeline:MTLRenderPipelineState,diorama:MTLRenderPipelineState
    private init?() {
        guard let device=MTLCreateSystemDefaultDevice(),let q=device.makeCommandQueue() else{return nil}
        self.device=device;queue=q
        do {
            guard let url=Bundle.main.resourceURL?.appendingPathComponent("Cinema/CityPasses.txt") else{return nil}
            let passes=try String(contentsOf:url,encoding:.utf8)
            let library=try device.makeLibrary(source:windShader.replacingOccurrences(of:"// CITY_PASSES",with:passes),options:nil)
            let p=MTLRenderPipelineDescriptor()
            p.vertexFunction=library.makeFunction(name:"clockQuad")
            p.fragmentFunction=library.makeFunction(name:"weather")
            p.colorAttachments[0].pixelFormat = .bgra8Unorm
            pipeline=try device.makeRenderPipelineState(descriptor:p)
            p.vertexFunction=library.makeFunction(name:"clockDiorama")
            diorama=try device.makeRenderPipelineState(descriptor:p)
            extract=try device.makeComputePipelineState(function:library.makeFunction(name:"separate")!)
        } catch {NSLog("World clock motion unavailable: %@",String(describing:error));return nil}
    }
    func mask(_ bitmap:CGContext)->MTLTexture? {
        texture(bitmap,format:.rgba8Unorm)
    }
    func coverage(_ bitmap:CGContext)->MTLTexture? {
        texture(bitmap,format:.r8Unorm)
    }
    private func texture(_ bitmap:CGContext,format:MTLPixelFormat)->MTLTexture? {
        let w=bitmap.width,h=bitmap.height
        let d=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:format,width:w,height:h,mipmapped:false)
        d.usage = .shaderRead
        guard let t=device.makeTexture(descriptor:d),let data=bitmap.data else{return nil}
        t.replace(region:MTLRegionMake2D(0,0,w,h),mipmapLevel:0,withBytes:data,bytesPerRow:bitmap.bytesPerRow)
        return t
    }
    @discardableResult
    func render(_ scenes:[Int:ClockScene],size:CGSize,time:Double,elapsed:[Int:Double]=[:],to target:MTLTexture,present:CAMetalDrawable?=nil,scheduled:(()->Void)?=nil)->MTLCommandBuffer? {
        let pass=MTLRenderPassDescriptor(),att=pass.colorAttachments[0]!
        att.texture=target;att.loadAction = .clear;att.storeAction = .store;att.clearColor=MTLClearColorMake(0,0,0,0)
        guard let command=queue.makeCommandBuffer(),let draw=command.makeRenderCommandEncoder(descriptor:pass) else{return nil}
        // setBytes copies synchronously. Reuse the same scratch block for all
        // draws instead of allocating and concatenating two arrays per city.
        var uniforms=[V4](repeating:.zero,count:23)
        for s in scenes.values {
            guard let p=s.photo,let mask=s.coverage else{continue}
            let r=s.layer.frame,img=s.projected
            let screen=V4(Float(r.minX/size.width),Float((size.height-r.maxY)/size.height),Float(r.width/size.width),Float(r.height/size.height))
            let rect=V4(Float(-img.minX/img.width),Float((img.maxY-r.height)/img.height),Float(r.width/img.width),Float(r.height/img.height))
            let progress=elapsed[s.seed] ?? time
            let seconds=Float(progress.truncatingRemainder(dividingBy:120))
            let fade:Float=present == nil || s.overlay != nil ? 1:min(1,Float(progress)*1.15)
            var params=s.parameters
            if present != nil && params.x==6 {
                params.z=Float(ClockTower.minutes(at:Date(),in:locations[s.seed].zone))
            }
            uniforms[0]=screen;uniforms[1]=rect
            var state=s.weatherBlend.value(at:progress)
            if s.economy {state.sz.y=0} // Also suppress pending transitions on battery.
            uniforms[21]=state.sz;uniforms[22]=state.wx
            let drive=max(state.sz.w,state.wx.w)
            uniforms[2]=V4(seconds,Float(s.seed),max(s.wind,drive),fade)
            uniforms[3]=s.plate != nil && p.shore == nil ? V4(repeating:-1):s.water;uniforms[4]=params;uniforms[5]=s.sun
            uniforms[6]=V4(Float(r.width),Float(r.height),Float(s.layer.cornerRadius),s.shade)
            uniforms[7]=V4(s.overlay == nil ? 0:1,Float(target.width)/Float(size.width),0,Float(p.photo.width)/Float(p.photo.height))
            for i in s.score.indices {uniforms[8+i]=s.score[i]}
            draw.setRenderPipelineState(s.overlay == nil ? pipeline:diorama)
            uniforms.withUnsafeBytes {
                draw.setVertexBytes($0.baseAddress!,length:$0.count,index:0)
                draw.setFragmentBytes($0.baseAddress!,length:$0.count,index:0)
            }
            draw.setFragmentTexture(p.photo,index:0);draw.setFragmentTexture(p.sky,index:1);draw.setFragmentTexture(mask,index:2)
            draw.setFragmentTexture(p.shore ?? mask,index:4)
            draw.setFragmentTexture(s.overlay ?? mask,index:3)
            var port = s.parameters.x==1 || (5...7).contains(s.parameters.x)
            #if WIDGET_CHECKS
            if omitFleet {port=false}
            #endif
            draw.setFragmentTexture(port && !s.economy ? (fleet ?? p.photo):p.photo,index:5)
            if s.overlay != nil && s.parameters.x==4 {
                draw.drawPrimitives(type:.triangleStrip,vertexStart:0,vertexCount:226,instanceCount:48)
            } else {
                draw.drawPrimitives(type:.triangleStrip,vertexStart:0,vertexCount:4)
            }
        }
        draw.endEncoding()
        if let scheduled {command.addScheduledHandler { _ in DispatchQueue.main.async(execute:scheduled) }}
        else if let present {command.present(present)}
        command.commit()
        return command
    }
    #if WIDGET_CHECKS
    func snapshot(_ scenes:[Int:ClockScene],size:CGSize,time:Double,scale:CGFloat=2)->CGImage {
        let w=Int(size.width*scale),h=Int(size.height*scale)
        let d=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm,width:w,height:h,mipmapped:false)
        d.usage = .renderTarget;d.storageMode = .shared
        let tex=device.makeTexture(descriptor:d)!
        let command=render(scenes,size:size,time:time,to:tex)!
        command.waitUntilCompleted();precondition(command.status == .completed)
        let ctx=CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:4*w,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
        tex.getBytes(ctx.data!,bytesPerRow:4*w,from:MTLRegionMake2D(0,0,w,h),mipmapLevel:0)
        return ctx.makeImage()!
    }
    #endif
}

// Store only the last submitted position for each city. A card can go away
// while its neighbours keep moving, and the next frame uses its own position.
struct WindPhases {
    private struct Stamp {
        let key:String
        let elapsed:Double
        var submittedAt:Double?
    }
    private var stamps=[Int:Stamp]()
    mutating func pauseAbsent(_ visible:[Int:String]=[:]) {
        for id in stamps.keys where visible[id] != stamps[id]?.key {stamps[id]?.submittedAt=nil}
    }
    func next(_ id:Int,key:String,at now:Double,interval:Double)->Double {
        guard let stamp=stamps[id],stamp.key==key else{return 0}
        guard let time=stamp.submittedAt else{return stamp.elapsed}
        return stamp.elapsed+min(2*interval,max(0,now-time))
    }
    mutating func record(_ elapsed:Double,for id:Int,key:String,at now:Double) {
        stamps[id]=Stamp(key:key,elapsed:elapsed,submittedAt:now)
    }
}

final class WindDisplay {
    // The worker only acquires a drawable. AppKit and layer configuration
    // stay on main, where the result is checked against the current surface.
    private struct DrawableRequest: @unchecked Sendable {let layer:CAMetalLayer}
    private var output:CAMetalLayer?
    private var timer:Timer?
    private var rate=0
    private var phases=WindPhases()
    private var holdsCameraFrame=false
    private let drawableQueue=DispatchQueue(label:"local.clock.drawable",qos:.utility)
    private var requestingDrawable=false
    private var retriedSize=CGSize.zero
    private struct Placement:Equatable {
        let frame,projection:CGRect
        let texture:ObjectIdentifier?
    }
    private var placements=[Int:Placement]()
    private var displayed=[Int:Placement]()
    private var generation=0
    // During a scroll the previous drawable can move with the same cards.
    // Never move an old card into the bounds occupied by a different city.
    private func offset(_ previous:[Int:Placement],in bounds:CGRect)->CGPoint? {
        guard let (i,a)=previous.first(where:{placements[$0.key] != nil}),let b=placements[i] else{return nil}
        let dx=b.frame.minX-a.frame.minX, dy=b.frame.minY-a.frame.minY
        for (id,p) in previous {
            let shifted=p.frame.offsetBy(dx:dx,dy:dy)
            if !shifted.intersects(bounds){continue}
            guard let q=placements[id],q.texture==p.texture,q.projection==p.projection,
                  q.frame.size==shifted.size,abs(q.frame.minX-shifted.minX)<0.001,
                  abs(q.frame.minY-shifted.minY)<0.001 else{return nil}
        }
        return CGPoint(x:dx,y:dy)
    }
    #if WIDGET_CHECKS
    private(set) var submitted=0
    private(set) var phaseTimes=[Int:Double]()
    var canvasPixels:CGSize {output?.drawableSize ?? .zero}
    var frameRate:Int {rate}
    #endif
    private weak var owner:ClockMotion?
    func stop(keepPresentation:Bool=false) {
        phases.pauseAbsent()
        generation &+= 1
        placements.removeAll();displayed.removeAll()
        timer?.invalidate();timer=nil;rate=0
        if keepPresentation && holdsCameraFrame {return}
        output?.removeFromSuperlayer();output=nil;holdsCameraFrame=false
    }
    deinit {stop()}
    func update(_ root:CALayer,_ motion:ClockMotion,eco:Bool) {
        guard !motion.scenes.isEmpty,let gpu=WindGPU.shared else{stop();return}
        let size=root.bounds.size
        guard size.width>0,size.height>0 else{stop();return}
        owner=motion
        phases.pauseAbsent(motion.scenes.mapValues(\.playbackKey))
        let output:CAMetalLayer
        if let current=self.output {output=current}
        else {
            output=CAMetalLayer();self.output=output
            output.device=gpu.device;output.pixelFormat = .bgra8Unorm;output.isOpaque=false
            output.presentsWithTransaction=true
            output.framebufferOnly=true;output.maximumDrawableCount=2
            root.addSublayer(output)
        }
        // Both playback rates use the same pixel grid as the AppKit photo.
        let k=motion.owner?.panel.backingScaleFactor ?? 2
        if output.contentsScale != k {output.contentsScale=k}
        let resized=output.bounds.size != root.bounds.size
        if resized {
            output.frame=root.bounds
            displayed.removeAll()
        }
        let pixels=CGSize(width:ceil(size.width*k),height:ceil(size.height*k))
        if output.drawableSize != pixels {output.drawableSize=pixels}
        // One shared pass, including the bottom rows. Bound the refresh
        // rate on dense panels instead of leaving visible cards motionless.
        let fps=eco || motion.scenes.count>8 ? 9:18
        let next=motion.scenes.mapValues {
            Placement(frame:$0.layer.frame,projection:$0.projected,texture:$0.photo.map(ObjectIdentifier.init))
        }
        let moved=resized || placements != next
        if moved {
            placements=next
            if let shift=offset(displayed,in:root.bounds) {
                output.frame=root.bounds.offsetBy(dx:shift.x,dy:shift.y)
                output.opacity=1
            } else {output.opacity=0}
        }
        if fps != rate {
            timer?.invalidate();rate=fps
            let pulse=Timer(timeInterval:1/Double(rate),repeats:true){[weak self] _ in self?.frame()}
            timer=pulse;RunLoop.main.add(pulse,forMode:.common)
        }
        if moved {frame()}
    }
    private func frame() {
        // Only one acquisition may be pending. Render the current layout on return.
        guard rate>0,let output,!requestingDrawable else{return}
        requestingDrawable=true
        // CAMetalLayer can wait for a recyclable drawable during resize or
        // a Space transition. Keep that wait off the AppKit event thread.
        let request=DrawableRequest(layer:output)
        drawableQueue.async { [weak self] in
            let drawable=autoreleasepool{request.layer.nextDrawable()}
            DispatchQueue.main.async { [weak self] in self?.submit(drawable,from:request.layer) }
        }
    }
    private func submit(_ drawable:CAMetalDrawable?,from output:CAMetalLayer) {
        requestingDrawable=false
        guard rate>0,self.output===output,let owner,!owner.scenes.isEmpty,
              let drawable,let gpu=WindGPU.shared else{return}
        guard drawable.texture.width==Int(output.drawableSize.width),
              drawable.texture.height==Int(output.drawableSize.height) else {
            // A pre-resize acquisition may return after the next layout.
            // Retry once per size instead of waiting a full battery tick.
            if retriedSize != output.drawableSize {retriedSize=output.drawableSize;frame()}
            return
        }
        retriedSize = .zero
        let now=CACurrentMediaTime(),interval=1/Double(rate)
        let elapsed=owner.scenes.mapValues {phases.next($0.seed,key:$0.playbackKey,at:now,interval:interval)}
        let sent=placements,token=generation,size=output.bounds.size
        // Present and rebase in one CA transaction. The scheduling callback
        // runs on main, without waiting for the GPU on the scrolling thread.
        let show:()->Void = { [weak self] in
            guard let self,self.output===output,self.generation==token,output.bounds.size==size,
                  let shift=self.offset(sent,in:output.bounds) else{return}
            self.displayed=sent
            CATransaction.begin();CATransaction.setDisableActions(true)
            output.frame=CGRect(origin:shift,size:size)
            output.opacity=1
            drawable.present()
            CATransaction.commit()
        }
        guard gpu.render(owner.scenes,size:size,time:0,elapsed:elapsed,to:drawable.texture,present:drawable,scheduled:show) != nil
        else {return}
        for (i,scene) in owner.scenes {phases.record(elapsed[i]!,for:i,key:scene.playbackKey,at:now)}
        holdsCameraFrame=owner.scenes.values.contains{$0.overlay != nil}
        #if WIDGET_CHECKS
        submitted+=1
        phaseTimes=elapsed
        #endif
    }
}
#endif
