#if !BASIC
import Cocoa
import Metal

// Only the two travelling cameras replace all the pixels of a photograph.
// Reuse exactly the AppKit label, holiday, weather and gradient drawing on a
// transparent plate. It is rebuilt on a content change, never on a camera frame.
struct CinemaCaption: Equatable {
    let kind:CardKind
    let frame,photo:CGRect
    let scale:CGFloat
    let controls,contrast,solid:Bool
    let labels:[String]
    let asset:String
    let part:ClockDayPart
    let minute:Int
    let optionBits:Int
    let skyOpacity:CGFloat
    let raster:CGSize
    init(_ view:ClockView,_ i:Int,_ frame:CGRect,_ kind:CardKind,_ scale:CGFloat,_ controls:Bool,_ skyOpacity:CGFloat=1) {
        self.skyOpacity=skyOpacity
        self.kind=kind;self.scale=scale;self.controls=controls
        self.frame=CGRect(origin:.zero,size:frame.size)
        photo=kind.photo(self.frame)
        let text=view.face(i)
        labels=[text.cityTitle,text.time,text.date,text.holiday,text.temperature,text.symbol]
        contrast=view.design.contrast || ClockGlass.contrast
        asset=view.photoKey(for:i)
        solid=ClockGlass.solid;part=view.photoDayPart(for:i)
        minute=Int(view.now.timeIntervalSince1970/60)
        optionBits=(view.design.weather ? 1:0)+(text.twelve ? 2:0)+(text.sameDay ? 4:0)
        let k=view.window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
        raster=CGSize(width:ceil(photo.width*scale*k),height:ceil(photo.height*scale*k))
    }
    func texture(_ view:ClockView,_ i:Int,_ image:CGRect)->MTLTexture? {
        guard let gpu=WindGPU.shared,raster.width>0,raster.height>0 else{return nil}
        let c=ClockScene.bitmap(Int(raster.width),Int(raster.height))
        NSGraphicsContext.saveGraphicsState()
        defer {NSGraphicsContext.restoreGraphicsState()}
        NSGraphicsContext.current=NSGraphicsContext(cgContext:c,flipped:false)
        c.scaleBy(x:raster.width/photo.width,y:raster.height/photo.height)
        c.translateBy(x:-photo.minX,y:-photo.minY)
        let source=CGRect(x:photo.minX+image.minX/scale,y:photo.minY+image.minY/scale,
                          width:image.width/scale,height:image.height/scale)
        view.drawPhotoLight(i,kind:kind,card:photo,imageFrame:source,skyOpacity:skyOpacity)
        if kind == .classic {
            let path=NSBezierPath(roundedRect:photo,xRadius:kind.radius,yRadius:kind.radius)
            NSColor.white.withAlphaComponent(0.23).setStroke();path.lineWidth=0.8;path.stroke()
            view.drawFace(i,in:frame,controls:controls,scale:scale)
        } else {
            view.shadeLayout(kind,in:photo,city:i)
            view.drawLayout(i,kind:kind,in:frame,controls:controls)
        }
        return gpu.mask(c)
    }
}

extension WindGPU {
    func cinemaTexture(_ file:String)->MTLTexture? {
        guard let url=Bundle.main.resourceURL?.appendingPathComponent("Cinema/"+file),
              let decoder=CGImageSourceCreateWithURL(url as CFURL,nil),
              let image=CGImageSourceCreateImageAtIndex(decoder,0,nil) else{return nil}
        let w=image.width,h=image.height
        let ctx=ClockScene.bitmap(w,h)
        ctx.draw(image,in:CGRect(x:0,y:0,width:w,height:h))
        let d=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm,width:w,height:h,mipmapped:true)
        d.usage = .shaderRead
        guard let result=device.makeTexture(descriptor:d),let bytes=ctx.data,
              let command=queue.makeCommandBuffer(),let blit=command.makeBlitCommandEncoder() else{return nil}
        result.replace(region:MTLRegionMake2D(0,0,w,h),mipmapLevel:0,withBytes:bytes,bytesPerRow:ctx.bytesPerRow)
        blit.generateMipmaps(for:result);blit.endEncoding();command.commit()
        return result
    }
}
#endif
