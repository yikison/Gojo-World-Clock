import Cocoa
import Accelerate

// Text and click geometry share the same coordinates, including narrow columns.
struct FaceLayout {
    let city:NSRect, holiday:NSRect, time:NSRect, footer:NSRect
    init(_ card:NSRect,controls:Bool,scale:CGFloat,text:FaceText,kind:CardKind = .classic) {
        if kind != .classic {
            let small=kind == .tile, tight=card.height<106
            let left=card.minX+(small ? 9:16)
            let right=kind == .split ? kind.photo(card).minX-5 : card.maxX-(small ? 8:14)
            let width=max(30,right-left)
            let dateY=card.minY+(small ? 35:(tight ? 34:39))
            let nameY=small ? card.minY+53:card.maxY-(tight ? 15:21)
            let clockY=small ? card.minY+75:nameY-(tight ? 22:25)
            let titleWidth=controls && !small ? min(width,card.maxX-98-left):width
            city=CGRect(x:left,y:nameY-10,width:min(max(30,titleWidth),max(78,text.titleWidth)),height:20)
            time=CGRect(x:left-1,y:clockY-12,width:min(width,text.twelve ? 109:74),height:24)
            // A scrolled panorama can place any line under the toolbar or resize grip.
            let lineWidth = kind == .panorama ? min(width,card.maxX-(controls ? 98:36)-left) : width
            footer=CGRect(x:left,y:dateY-8,width:min(lineWidth,text.infoWidth),height:16)
            holiday=CGRect(x:left,y:card.minY+(tight ? 5:7),width:min(lineWidth,max(28,text.holidayWidth+4)),height:20)
            return
        }
        let left=card.minX+12, right=card.maxX-11, mid=card.midY
        // AppKit has its origin at the bottom. Keep the last line against the
        // card edge, even when a single city expands into a very tall photo.
        let h=card.height, hasNotice=text.notice != nil
        let baseline=card.minY+min(14,h*0.13)
        let timeY=mid+(hasNotice ? min(10,h*0.08) : 0)
        let cityY=timeY+max(23,min(28,h*0.26))
        let dateY=timeY-min(28,h*0.245)
        let reserved:CGFloat=controls ? 62/scale:0
        city=NSRect(x:left,y:cityY-10,width:max(42,right-left-reserved),height:20)
        time=NSRect(x:left-1,y:timeY-13,width:text.twelve ? 98:69,height:26)
        footer=NSRect(x:left,y:dateY-7,width:right-left,height:14)
        holiday=NSRect(x:left,y:baseline-8,width:min(right-left,text.holidayWidth+4),height:16)
    }
}

struct FaceMetrics {
    let position:FaceLayout
    let title:String
    let name:NSRect
    let dateWidth:CGFloat
    let protected:[CGRect]
    static let holidayFont=NSFont.systemFont(ofSize:9,weight:.medium)
    static let titleSize:CGFloat=11
    static let footerSize:CGFloat=9.5
    init(_ t:FaceText,card:NSRect,controls:Bool,scale:CGFloat) {
        let p=FaceLayout(card,controls:controls,scale:scale,text:t)
        position=p
        name=p.city.divided(atDistance:19,from:.minXEdge).remainder
        func width(_ value:String,_ font:NSFont)->CGFloat {ceil((value as NSString).size(withAttributes:[.font:font]).width)}
        title=t.cityTitle
        let titleWidth=min(name.width,width(title,.systemFont(ofSize:Self.titleSize,weight:.semibold)))
        dateWidth=min(p.footer.width-64,width(t.date,.systemFont(ofSize:Self.footerSize,weight:.medium))+1)
        var header=p.city;header.size.width=titleWidth+19
        var footer=p.footer;footer.size.width=dateWidth+62
        var areas=[header,p.time,footer]
        if !t.holiday.isEmpty {areas.append(p.holiday)}
        protected=areas.map { r in CGRect(x:(r.minX-card.minX)*scale,y:(r.minY-card.minY)*scale,width:r.width*scale,height:r.height*scale).insetBy(dx:-2,dy:-1) }
    }
}

struct FaceText {
    let name:String, cityTitle:String, suffix:String, time:String, date:String, lang:String, flag:String
    let holidayWidth,titleWidth,infoWidth:CGFloat
    let sameDay:Bool
    let shortDate:String
    let holiday:String, notice:HolidayCatalog.Notice?, twelve:Bool, temperature:String, symbol:String
    init(_ view:ClockView,_ i:Int) {
        let l=W.lang(i), place=locations[i], now=view.now
        lang=l
        name=view.label(i)
        let city=view.aliases[photoRegionKeys[i]] ?? W.city(i,l)
        let season=place.season(at:now)
        let brief=l.hasPrefix("zh") && ["春季","夏季","秋季","冬季"].contains(season)
            ? String(season.prefix(1)) : W.t(season,l)
        cityTitle=city+(view.design.season ? " · "+brief:"")
        titleWidth=ceil((cityTitle as NSString).size(withAttributes:[.font:NSFont.systemFont(ofSize:12,weight:.medium)]).width)+22
        flag=clockCities.isEmpty ? "":clockCities[i].flag
        let mode=i==4 ? " · "+(place.title=="太平洋标准时间" ? W.t("固定 PST",l):place.abbreviation(at:now)):""
        suffix=mode+" · "+W.t(season,l)
        time=W.time(i,now,l);date=W.cardDate(i,now,l)
        let pattern=l=="en" ? "M/d" : "dd/MM"
        shortDate=l.hasPrefix("zh") ? date : W.localized(pattern,place.zone,l).string(from:now)
        twelve=W.option("world.12",i)
        notice=view.design.holidays ? HolidayCatalog.notice(for:i,at:now):nil
        let today=view.design.style != .classic && notice?.key==W.localized("yyyy-MM-dd",place.zone,"en_US_POSIX").string(from:now)
        sameDay=today
        holiday=notice.map {
            let title=W.title($0,l)
            if today {return String(title.dropFirst(5)).trimmingCharacters(in:.whitespaces)}
            return l.hasPrefix("zh") ? title.prefix(5).replacingOccurrences(of:"/",with:".")+title.dropFirst(5) : title
        } ?? ""
        let smallFont=NSFont.systemFont(ofSize:11,weight:.regular)
        let eventFont=view.design.style == .classic ? FaceMetrics.holidayFont:smallFont
        holidayWidth=ceil((holiday as NSString).size(withAttributes:[.font:eventFont]).width)+(today ? 16:0)
        let reading=view.weather[i].flatMap{(-75..<3600).contains(now.timeIntervalSince($0.fetched)) ? $0:nil}
        if i==0,view.liveWeather(i) != nil,(view.warning?.strength(at:now) ?? 0)>0 {
            symbol="hurricane"
        } else if reading?.hazardous==true && view.liveWeather(i)==nil {
            symbol="questionmark.circle"
        } else {symbol=reading?.symbol ?? "questionmark.circle"}
        let f=W.option("world.f",i)
        let degrees=reading.map { (f ? $0.temperature*1.8+32 : $0.temperature).rounded() }
        temperature=(degrees.flatMap { Int(exactly:$0) }.map { String($0) } ?? "--")+(f ? "°F":"°C")
        let degreeWidth=ceil((temperature as NSString).size(withAttributes:[.font:smallFont]).width)
        infoWidth=ceil((date as NSString).size(withAttributes:[.font:smallFont]).width)+3+(view.design.weather ? 23+degreeWidth:0)
    }
}

extension ClockView {
    func face(_ index:Int)->FaceText {
        if let cached=faces[index] {return cached}
        let text=FaceText(self,index);faces[index]=text;return text
    }
    func cityThumbnail(_ i:Int)->NSImage? {
        let key=photoKey(for:i)
        if let hit=thumbnails[key] {return hit}
        guard let u=photoAssets[key],let src=CGImageSourceCreateWithURL(u as CFURL,nil),
              let cg=CGImageSourceCreateThumbnailAtIndex(src,0,[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceThumbnailMaxPixelSize:256,kCGImageSourceShouldCacheImmediately:true] as CFDictionary) else{return nil}
        #if BASIC
        let crop=CGRect(x:Double(cg.width)*0.46,y:0,width:Double(cg.height)*1.5,height:Double(cg.height)).intersection(CGRect(x:0,y:0,width:cg.width,height:cg.height))
        #else
        let full=CGSize(width:cg.width,height:cg.height)
        let visible=ClockPanorama.crop(full,card:CGRect(x:0,y:0,width:59,height:38),key:key,text:false)
        let crop=CGRect(x:visible.minX,y:full.height-visible.maxY,width:visible.width,height:visible.height)
        #endif
        guard let part=cg.cropping(to:crop) else{return nil}
        let result=NSImage(cgImage:part,size:NSSize(width:59,height:38))
        if thumbnails.count>=photoRegionKeys.count {thumbnails.removeValue(forKey:thumbnails.keys.first!)}
        thumbnails[key]=result;return result
    }
    private func write(_ text:String,_ frame:NSRect,_ size:CGFloat,_ weight:NSFont.Weight,_ color:NSColor = .white,digits:Bool=false) {
        let s=text as NSString
        func font(_ points:CGFloat)->NSFont { digits ? .monospacedDigitSystemFont(ofSize:points,weight:weight):.systemFont(ofSize:points,weight:weight) }
        var f=font(size)
        var m=s.size(withAttributes:[.font:f])
        if m.width>frame.width {
            f=font(max(9,size*frame.width/(m.width+1)))
            m=s.size(withAttributes:[.font:f])
        }
        let style=NSMutableParagraphStyle();style.lineBreakMode = .byTruncatingTail
        var attributes:[NSAttributedString.Key:Any] = [.font:f,.foregroundColor:color,.paragraphStyle:style]
        if digits {
            // Keep the four numbers on a stable grid while tightening the colon.
            let rounded=f.fontDescriptor.withDesign(.rounded)
            if let rounded,let face=NSFont(descriptor:rounded,size:f.pointSize),
               s.size(withAttributes:[.font:face]).width <= frame.width+1 {attributes[.font]=face}
            attributes[.kern] = -0.34
        }
        if color == .white && !ClockGlass.contrast {
            let shadow=NSShadow()
            shadow.shadowColor=NSColor.black.withAlphaComponent(digits ? 0.45:0.53)
            shadow.shadowOffset=NSSize(width:0,height:-0.5)
            shadow.shadowBlurRadius=digits ? 2.8:1.6
            attributes[.shadow]=shadow
        }
        s.draw(in:NSRect(x:frame.minX,y:frame.midY-m.height/2-1,width:frame.width+1,height:m.height+2),withAttributes:attributes)
    }
    func drawFace(_ i:Int,in card:NSRect,controls:Bool,scale:CGFloat) {
        let t=face(i), metrics=FaceMetrics(t,card:card,controls:controls,scale:scale)
        let pos=metrics.position,header=pos.city
        write(t.flag,NSRect(x:header.minX,y:header.minY,width:17,height:header.height),13,.regular)
        write(metrics.title,metrics.name,FaceMetrics.titleSize,.semibold)
        write(t.time,pos.time,t.twelve ? 19:23,.medium,digits:true)
        if !t.holiday.isEmpty {
            let style=NSMutableParagraphStyle()
            style.lineBreakMode = .byTruncatingTail
            let shadow=NSShadow()
            shadow.shadowColor=NSColor.black.withAlphaComponent(0.85)
            shadow.shadowBlurRadius=2
            shadow.shadowOffset=NSSize(width:0,height:-0.5)
            let line=NSMutableAttributedString(string:t.holiday,attributes:[.font:FaceMetrics.holidayFont,.foregroundColor:NSColor.white,.paragraphStyle:style,.shadow:shadow])
            line.addAttribute(.foregroundColor,value:NSColor(srgbRed:1,green:0.86,blue:0.56,alpha:1),range:NSRange(location:0,length:min(5,line.length)))
            let row=pos.holiday
            let height=ceil(line.size().height)
            line.draw(in:NSRect(x:row.minX,y:row.midY-height/2-1,width:row.width,height:height+2))
        }
        let foot=pos.footer
        let dateWidth=metrics.dateWidth
        write(t.date,NSRect(x:foot.minX,y:foot.minY,width:dateWidth,height:foot.height),FaceMetrics.footerSize,.medium)
        let x=foot.minX+dateWidth+7
        if weatherIcons[t.symbol]==nil {
            let cfg=NSImage.SymbolConfiguration(pointSize:10,weight:.medium).applying(.init(paletteColors:[.white,.systemYellow,.systemCyan]))
            weatherIcons[t.symbol]=NSImage(systemSymbolName:t.symbol,accessibilityDescription:nil)?.withSymbolConfiguration(cfg)
        }
        if let icon=weatherIcons[t.symbol] {
            let k=min(14/icon.size.width,12/icon.size.height)
            icon.draw(in:NSRect(x:x,y:foot.midY-icon.size.height*k/2,width:icon.size.width*k,height:icon.size.height*k))
        }
        write(t.temperature,NSRect(x:x+16,y:foot.minY,width:46,height:foot.height),FaceMetrics.footerSize,.medium)
    }
}

extension FaceLayout {
    func exclusions(in photo:CGRect)->[CGRect] {
        [city,time,footer,holiday].compactMap { r in
            let cover=r.intersection(photo)
            return cover.isNull ? nil:cover.offsetBy(dx:-photo.minX,dy:-photo.minY).insetBy(dx:-2,dy:-1)
        }
    }
}

extension ClockView {
    static let subjects:[String:CGFloat]=["pacific":0.76,"newyork":0.74,"brazil":0.59,"london":0.84,"shenzhen":0.75,"sydney":0.70,"auckland":0.79]

    // A soft extension of the actual sky, horizon and foreground under
    // the readout. This tiny premultiplied swatch is used only on wide
    // cards and in their cached captions, never in the frame callback.
    func drawPhotoMargin(_ photo:CGImage,card:CGRect,frame:CGRect) {
        let inset=frame.minX-card.minX
        let feather=min(frame.width*0.19,max(18,0.78*inset))
        let width=inset+feather
        let nx=48,ny=36
        let space=CGColorSpaceCreateDeviceRGB()
        guard let c=CGContext(data:nil,width:nx,height:ny,bitsPerComponent:8,bytesPerRow:4*nx,space:space,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue),
              let target=NSGraphicsContext.current?.cgContext else{return}
        c.interpolationQuality = .high
        c.draw(photo,in:CGRect(x:0,y:0,width:CGFloat(nx)*frame.width/feather,height:CGFloat(ny)))
        var src=vImage_Buffer(data:c.data,height:vImagePixelCount(ny),width:vImagePixelCount(nx),rowBytes:c.bytesPerRow)
        var result=vImage_Buffer()
        if vImageBuffer_Init(&result,src.height,src.width,32,vImage_Flags(kvImageNoFlags))==kvImageNoError {
            defer {free(result.data)}
            let edge=vImage_Flags(kvImageEdgeExtend)
            vImageBoxConvolve_ARGB8888(&src,&result,nil,0,0,7,9,nil,edge)
            vImageBoxConvolve_ARGB8888(&result,&src,nil,0,0,7,9,nil,edge)
        }
        c.setFillColor(red:0.043,green:0.079,blue:0.143,alpha:0.18*min(1,inset/80))
        c.fill(CGRect(x:0,y:0,width:nx,height:ny))
        let colors=[CGColor(gray:1,alpha:1),CGColor(gray:1,alpha:0.84),CGColor(gray:1,alpha:0.50),CGColor(gray:1,alpha:0.16),CGColor(gray:1,alpha:0)]
        let fade=CGGradient(colorsSpace:CGColorSpaceCreateDeviceGray(),colors:colors as CFArray,locations:nil)!
        c.setBlendMode(.destinationIn)
        c.drawLinearGradient(fade,start:CGPoint(x:CGFloat(nx)*inset/width,y:0),end:CGPoint(x:nx-1,y:0),options:[.drawsBeforeStartLocation,.drawsAfterEndLocation])
        guard let wash=c.makeImage() else{return}
        target.saveGState();target.interpolationQuality = .high
        target.draw(wash,in:CGRect(x:card.minX,y:frame.minY,width:width,height:frame.height))
        target.restoreGState()
    }

    func photoTint(_ city:Int)->NSColor {
        switch photoDayPart(for:city) {
        case .dawn: return NSColor(srgbRed:0.102,green:0.135,blue:0.208,alpha:1)
        case .dusk: return NSColor(srgbRed:0.141,green:0.082,blue:0.127,alpha:1)
        case .night: return NSColor(srgbRed:0.009,green:0.026,blue:0.067,alpha:1)
        default: return NSColor(srgbRed:0.021,green:0.082,blue:0.156,alpha:1)
        }
    }

    func shadeLayout(_ kind:CardKind,in card:CGRect,city:Int) {
        if kind == .split {return}
        let heavy=design.contrast || ClockGlass.contrast
        let ink=NSColor(srgbRed:0.021,green:0.043,blue:0.085,alpha:1)
        if kind == .tile {
            let rect=CGRect(x:card.minX,y:card.minY,width:card.width,height:min(card.height,68))
            NSGradient(colorsAndLocations:(ink,0),(ink.withAlphaComponent(heavy ? 0.98:0.82),0.35),(.clear,1))!.draw(in:rect,angle:90)
        } else if kind == .hero && card.height>card.width {
            NSGradient(colorsAndLocations:(ink.withAlphaComponent(0.98),0),(.clear,0.4),(.clear,0.61),(ink.withAlphaComponent(0.92),1))!.draw(in:card,angle:90)
        } else {
            // Keep a soft shoulder behind the readout, not a flat band across the skyline.
            let mood=photoTint(city)
            let text=face(city)
            let width=min(card.width*0.58,max(114,min(178,max(text.titleWidth,max(text.infoWidth,text.holidayWidth))))+16)
            // Use the same curve under the static and travelling exposures.
            // The derivative is continuous through the end of the date line.
            let deep=heavy || ClockGlass.solid
            let isNight=photoDayPart(for:city) == .night
            let opacity:CGFloat=deep ? 0.97:isNight ? 0.61:0.79
            let reach=min(card.width,width+max(95,min(172,card.width*0.36)))
            let hold=max(0,min(0.45,(width-76)/reach))
            let colors=(0...20).map { step -> NSColor in
                let x=CGFloat(step)/20
                let u=max(0,(x-hold)/(1-hold))
                let eased=(1+cos(.pi*pow(u,deep ? 1.49:isNight ? 1.025:1.15)))*0.5
                return (deep ? ink:mood).withAlphaComponent(opacity*eased)
            }
            let rect=CGRect(x:card.minX,y:card.minY,width:reach,height:card.height)
            if card.height<148 || deep {
                NSGradient(colors:colors)!.draw(in:rect,angle:0)
            } else {
                // Only the title and footer need dark glass on a tall card.
                // Use a single small alpha field, leaving the whole skyline
                // and the water in the middle of the card unobstructed.
                let w=112,h=144
                guard let brush=CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,
                        space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue),
                      let target=NSGraphicsContext.current?.cgContext else{return}
                let stops=colors.map{$0.cgColor} as CFArray
                let gradient=CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:stops,locations:nil)!
                brush.drawLinearGradient(gradient,start:.zero,end:CGPoint(x:w,y:0),options:[])
                brush.setBlendMode(.destinationIn)
                let feather=(0...40).map { i -> CGColor in
                    let y=CGFloat(i)/40*card.height
                    let fromText=min(y-(text.holiday.isEmpty ? 38:47),card.height-y-48)
                    let distance=min(1,max(0,fromText/86))
                    let alpha=0.105+0.895*(0.5+0.5*cos(.pi*distance))
                    return CGColor(gray:1,alpha:alpha)
                }
                let alpha=CGGradient(colorsSpace:CGColorSpaceCreateDeviceGray(),colors:feather as CFArray,locations:nil)!
                brush.drawLinearGradient(alpha,start:.zero,end:CGPoint(x:0,y:h),options:[])
                if let wash=brush.makeImage() {
                    target.saveGState();target.interpolationQuality = .high
                    target.draw(wash,in:rect);target.restoreGState()
                }
            }
        }
    }

    private func drawGlyph(_ name:String,in rect:NSRect,color:NSColor) {
        let key=name+(color == NSColor.white ? ".white":".ink")+String(color.hash)
        if weatherIcons[key]==nil {
            let style=NSImage.SymbolConfiguration(pointSize:12,weight:.medium).applying(.init(paletteColors:[color]))
            weatherIcons[key]=NSImage(systemSymbolName:name,accessibilityDescription:nil)?.withSymbolConfiguration(style)
        }
        guard let icon=weatherIcons[key] else{return}
        let k=min(rect.width/icon.size.width,rect.height/icon.size.height)
        let w=icon.size.width*k,h=icon.size.height*k
        icon.draw(in:CGRect(x:rect.midX-w/2,y:rect.midY-h/2,width:w,height:h))
    }

    func drawLayout(_ i:Int,kind:CardKind,in card:CGRect,controls:Bool) {
        let t=face(i),p=FaceLayout(card,controls:controls,scale:1,text:t,kind:kind)
        let light=kind == .split && !ClockGlass.dark
        let ink:NSColor=light ? NSColor(srgbRed:0.06,green:0.10,blue:0.16,alpha:1):.white
        let gold=light ? NSColor(srgbRed:0.45,green:0.23,blue:0.02,alpha:1):NSColor(srgbRed:1,green:0.90,blue:0.7,alpha:1)
        let weight:NSFont.Weight=design.contrast || ClockGlass.contrast ? .semibold:.regular
        if kind == .panorama || kind == .split {
            ink.withAlphaComponent(0.17).setFill()
            let gap:CGFloat=kind == .split ? 11:0
            CGRect(x:card.minX+gap,y:card.minY,width:card.width-2*gap,height:0.65).fill()
        }
        let head=p.city.divided(atDistance:18,from:.minXEdge)
        write(t.flag,head.slice,13,.regular,ink)
        write(t.cityTitle,head.remainder,kind == .hero ? 13:12,.medium,ink)
        write(t.time,p.time,t.twelve ? 17:(kind == .tile ? 19:22),design.contrast || ClockGlass.contrast ? .semibold:.medium,ink,digits:true)
        let weatherWidth=ceil((t.temperature as NSString).size(withAttributes:[.font:NSFont.systemFont(ofSize:11,weight:weight)]).width)+2
        let row=p.footer.divided(atDistance:design.weather ? weatherWidth+20:0,from:.maxXEdge)
        let fit=(t.date as NSString).size(withAttributes:[.font:NSFont.systemFont(ofSize:10.5,weight:weight)]).width
        write(fit<=row.remainder.width ? t.date:t.shortDate,row.remainder,11,weight,ink)
        if design.weather {
            let glyph=row.slice.divided(atDistance:weatherWidth,from:.maxXEdge)
            drawGlyph(t.symbol,in:glyph.remainder.insetBy(dx:3,dy:1),color:ink)
            write(t.temperature,glyph.slice,11,weight,ink)
        }
        if !t.holiday.isEmpty {
            let event=p.holiday.divided(atDistance:t.sameDay ? 15:0,from:.minXEdge)
            if t.sameDay {drawGlyph("calendar",in:event.slice.insetBy(dx:1,dy:3),color:gold)}
            let desired=(t.holiday as NSString).size(withAttributes:[.font:NSFont.systemFont(ofSize:10,weight:weight)]).width
            var caption=t.holiday
            if desired>event.remainder.width,let notice=t.notice {
                if let bank=notice.events.first?.bank,bank.hasPrefix("银行") {
                    caption=(t.sameDay ? "":String(t.holiday.prefix(5))+"  ")+W.t(bank,t.lang)
                } else if notice.events.count>1 {
                    caption=(t.sameDay ? "":String(t.holiday.prefix(5))+"  ")+W.event(notice.events[0],t.lang)
                }
            }
            write(caption,event.remainder,11,weight,gold)
        }
    }
}
