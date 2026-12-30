import Cocoa
import IOKit.ps
import Metal
import MediaAccessibility

struct SceneMap:Decodable {
    let sky:[CGFloat],extra:[CGFloat]?,water:[CGFloat]?,boat:Bool
    // Motion.json describes the approved source viewpoints, not the number
    // of lighting variants. CityScore and the camera still use four keys.
    static let all: [String:SceneMap] = {
        let original=W.load("Motion",[String:SceneMap].self) ?? [:]
        var maps=original
        for city in ClockSlot.cities {
            maps.removeValue(forKey:city+"-day")
            for slot in ClockSlot.allCases {
                let base = city=="brazil" && slot.geometry != "night" ? "day":slot.geometry
                maps[city+"-"+slot.rawValue]=original[city+"-"+base]
            }
        }
        return maps
    }()
    static func project(_ box:[CGFloat],image:NSRect)->NSRect {
        NSRect(x:image.minX+image.width*box[0]/100,y:image.maxY-image.height*box[3]/100,
               width:image.width*(box[2]-box[0])/100,height:image.height*(box[3]-box[1])/100)
    }
}

// Only the photo crop, exclusion mask and light parameters belong to a card.
// WindDisplay schedules a single GPU pass for the entire panel.
final class ClockScene {
    let layer=CALayer()
    let key:String
    // A new lighting plate changes the masks, not the flight or vehicle clock.
    let playbackKey:String
    private(set) var economy:Bool
    let seed:Int
    let scene:SceneMap
    var photo:WindPhoto?
    var coverage:MTLTexture?
    private var caption:CinemaCaption?
    private(set) var overlay:MTLTexture?
    func setCaption(_ v:ClockView,_ frame:CGRect,_ kind:CardKind,_ scale:CGFloat,_ controls:Bool) {
        guard (parameters.x==3 || parameters.x==4) && !economy else {
            caption=nil;overlay=nil;return
        }
        let next=CinemaCaption(v,seed,frame,kind,scale,controls,skyOpacity)
        if caption != next || overlay==nil {overlay=next.texture(v,seed,projected);caption=next}
    }
    var weatherBlend=WeatherBlend()
    private var skyOpacity:CGFloat=1
    var wind:Float=0.5, shade:Float=0
    let water:V4
    private(set) var score:[V4]
    #if WIDGET_CHECKS
    func suspendLocalEvents(_ suspend:Bool) {
        score=CityScore.uniforms(key,eco:economy)
        // The original Paris dawn is photographed above the roofs. Only
        // the measured sky is animated. Exercise its wind channel directly.
        if suspend {
            if key=="paris-morning" || parameters.x==3 {score[0].x=0}
            score[2] = .zero
        }
    }
    #endif
    var parameters:V4
    var sun=V4(-1,-1,0,0)
    private(set) var projected=CGRect.null
    private var clip=CGRect.null
    private(set) var exclusions=[CGRect]()
    private(set) var trajectoryRevision=0
    static func bitmap(_ w:Int,_ h:Int)->CGContext {
        CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
    }
    init(key:String,scene:SceneMap,seed:Int,economy:Bool) {
        self.key=key;self.scene=scene;self.economy=economy;self.seed=seed
        let city=key.split(separator:"-").first!
        playbackKey=ClockSlot.cities.contains(String(city)) ? String(city):key
        let type=["pacific","shenzhen","newyork","brazil","sydney","london","auckland","tokyo"].firstIndex(of:String(city)).map{$0+1} ?? 0
        let night=key.hasSuffix("-night")
        let phase:Float=night ? 2:key.hasSuffix("-dusk") ? 1:key.hasSuffix("-morning") ? 3:0
        score=CityScore.uniforms(key,eco:economy)
        parameters=V4(Float(type),phase,0,economy ? 1:0)
        if type==1 {water=V4(0.01,0.587,0.716,0.999)}
        else if type==5 {water=V4(0.05,0.635,1.025,1.035)}
        else if type==7 {water=V4(0.01,0.68,1.025,1.035)}
        else if type==6 {water=V4(0.06,0.728,0.915,1.035)}
        else if let b=scene.water {water=V4(Float(b[0]),Float(b[1]),Float(b[2]),Float(b[3]))/100}
        else {water=V4(repeating:-1)}
    }
    func configure(_ image:NSImage,_ view:ClockView,_ kind:CardKind) {
        if photo?.source !== image,let gpu=WindGPU.shared {photo=WindPhoto(gpu,image,self)}
        if parameters.x==6 {
            parameters.z=Float(ClockTower.minutes(at:view.now,in:locations[seed].zone))
        }
        let active=ClockSlot.cities.contains(playbackKey) && view.controller?.dynamicWeather==true
        let sample=active ? view.liveWeather(seed):nil
        let cyclone=seed==0 ? view.warning?.strength(at:view.now) ?? 0:0
        var state=SkyState(sample,cyclone:cyclone)
        if economy || (state.sz.y>0 && SkyState.dimFlashes) {state.sz.y=0}
        let cover=max(state.wx.x*1.22-0.18,state.wx.y,state.sz.x*2.4,state.wx.z*2)
        skyOpacity=1-CGFloat(min(1,max(0,cover)))
        weatherBlend.retarget(state,immediate:sample==nil)
        let speed=(active ? sample:view.weather[seed])?.windKmh ?? 13
        wind=Float(min(1,max(0.12,speed/28)))
        let center=view.skyAnchor(for:seed) ?? CGPoint(x:-1,y:-1)
        sun=V4(Float(center.x),Float(center.y),Float(view.twilightStrength(for:seed)),view.design.contrast || ClockGlass.contrast ? 1:0)
        shade=kind == .split ? 0:kind == .tile ? 2:kind == .classic ? 3:kind == .hero && layer.frame.height>layer.frame.width ? 4:1
    }
    func setEconomy(_ enabled:Bool) {
        guard economy != enabled else{return}
        economy=enabled
        parameters.w=enabled ? 1:0
        score=CityScore.uniforms(key,eco:enabled)
    }
    func fit(_ frame:NSRect,image:NSRect,protected:[NSRect]) {
        if layer.frame != frame {layer.frame=frame}
        let changed=projected != image || clip.size != frame.size
        if exclusions != protected || clip.size != frame.size || coverage==nil {
            exclusions=protected
            // Feather out *before* the glyph bounds. Destination-out keeps
            // overlapping title/time/button exclusions fully transparent.
            let w=max(1,Int(ceil(frame.width*0.6))),h=max(1,Int(ceil(frame.height*0.6)))
            let alpha=CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:0,
                                space:CGColorSpaceCreateDeviceGray(),bitmapInfo:CGImageAlphaInfo.none.rawValue)!
            alpha.scaleBy(x:CGFloat(w)/frame.width,y:CGFloat(h)/frame.height)
            alpha.setFillColor(NSColor.white.cgColor);alpha.fill(layer.bounds)
            alpha.setBlendMode(.destinationOut)
            for r in protected {
                for step in (0...8).reversed() {
                    let pad=CGFloat(step)*1.55, radius=pad+2
                    alpha.setAlpha(step==0 ? 1:1/CGFloat(step+1))
                    alpha.addPath(CGPath(roundedRect:r.insetBy(dx:-pad,dy:-pad),cornerWidth:radius,cornerHeight:radius,transform:nil))
                    alpha.fillPath()
                }
            }
            coverage=WindGPU.shared?.coverage(alpha)
            #if WIDGET_CHECKS
            let preview=Self.bitmap(w,h),bounds=CGRect(x:0,y:0,width:w,height:h)
            preview.clip(to:bounds,mask:alpha.makeImage()!)
            preview.setFillColor(NSColor.white.cgColor);preview.fill(bounds)
            let mask=CALayer();mask.frame=layer.bounds;mask.contents=preview.makeImage()
            layer.mask=mask
            #endif
        }
        if changed {projected=image;clip=frame;trajectoryRevision+=1}
    }
}
private extension CGRect {
    var centerPoint:CGPoint {CGPoint(x:midX,y:midY)}
}

enum ClockVisibility {
    // WindowServer rectangles use a top-left origin on the primary display.
    static func exposed(_ area:CGRect,behind covers:[CGRect])->Bool {
        guard !area.isNull,area.width>=4,area.height>=4 else{return false}
        var rest=[area]
        for cover in covers where cover.intersects(area) {
            var next=[CGRect]()
            for r in rest {
                let i=r.intersection(cover)
                if i.isNull {next.append(r);continue}
                let pieces=[CGRect(x:r.minX,y:r.minY,width:r.width,height:i.minY-r.minY),
                            CGRect(x:r.minX,y:i.maxY,width:r.width,height:r.maxY-i.maxY),
                            CGRect(x:r.minX,y:i.minY,width:i.minX-r.minX,height:i.height),
                            CGRect(x:i.maxX,y:i.minY,width:r.maxX-i.maxX,height:i.height)]
                next += pieces.filter{$0.width>=4 && $0.height>=4}
            }
            if next.isEmpty {return false}
            rest=next
        }
        return true
    }
    static func covers(_ panel:NSWindow)->[CGRect] {
        let screens=NSScreen.screens.map(\.frame)
        let frame=panel.frame
        guard let top=screens.first?.maxY,
              let list=CGWindowListCopyWindowInfo([.optionOnScreenAboveWindow],CGWindowID(panel.windowNumber)) as? [[String:Any]] else{return []}
        return list.compactMap{ info in
            guard let level=info[kCGWindowLayer as String] as? Int,level>Int(CGWindowLevelForKey(.desktopIconWindow)),level<Int(CGWindowLevelForKey(.screenSaverWindow)),
                  (info[kCGWindowAlpha as String] as? Double ?? 1)>0.95,
                  let data=info[kCGWindowBounds as String] as? [String:Any],
                  let r=CGRect(dictionaryRepresentation:data as CFDictionary) else{return nil}
            let cover=CGRect(x:r.minX,y:top-r.maxY,width:r.width,height:r.height).intersection(frame)
            guard !cover.isNull else{return nil}
            // Sequoia's Dock creates transparent display-sized surfaces at
            // multiple levels (observed 0, 18 and 20). Keep the real Dock bar.
            if screens.contains(where:{ f in
                return r==CGRect(x:f.minX,y:top-f.maxY,width:f.width,height:f.height)
            }),let pid=info[kCGWindowOwnerPID as String] as? Int32,
               NSRunningApplication(processIdentifier:pid)?.bundleIdentifier=="com.apple.dock" {return nil}
            return cover
        }
    }
}
struct ClockMotionConditions {
    var battery=false, lowBattery=false, lowPower=false, reduced=false, suspended=false
    var ordered=true, onSpace=true, visible=true, sessionHidden=false
}
final class MotionSurface:NSView {
    override func hitTest(_ point:NSPoint)->NSView? {nil}
}
final class ClockMotion:NSObject {
    weak var owner:ClockController?
    private let surface=MotionSurface()
    private let display=WindDisplay()
    #if WIDGET_CHECKS
    var submitted:Int {display.submitted}
    var canvasPixels:CGSize {display.canvasPixels}
    var frameRate:Int {display.frameRate}
    var phaseTimes:[Int:Double] {display.phaseTimes}
    var checkConditions:ClockMotionConditions?
    var checkTime:Double?
    var checkCovers=[CGRect]()
    #endif
    private var simulated=false
    private(set) var scenes=[Int:ClockScene]()
    private var watch:Timer?
    private var powerObserver:CFRunLoopSource?
    private var locked=false,sessionInactive=false
    private var covers=[CGRect]()
    private var hitTestDesktop=false
    private var economy=false
    private(set) var allowed=false
    private var hiddenSince:Double?
    private var pausedScenes=[Int:ClockScene]()
    private(set) var defersDrawing=false
    private var lastWindowFrame=CGRect.null
    private var needsHitTest=false
    var watching:Bool {watch?.isValid==true}
    init(_ owner:ClockController) {
        self.owner=owner;super.init()
        // The lock event may predate this process (e.g. when installed
        // overnight). The existing unlock observer re-enables the pass.
        let sessionState=CGSessionCopyCurrentDictionary() as? [String:Any]
        locked=(sessionState?["CGSSessionScreenIsLocked"] as? NSNumber)?.boolValue ?? false
        let panel=owner.panel!
        guard let root=panel.contentView else{return}
        surface.frame=root.bounds;surface.wantsLayer=true
        surface.layer?.masksToBounds=true;surface.layer?.cornerRadius=24
        root.addSubview(surface,positioned:.above,relativeTo:owner.clock)
        let center=NotificationCenter.default
        for name in [NSWindow.didChangeScreenNotification,NSWindow.didChangeBackingPropertiesNotification,NSWindow.didMiniaturizeNotification,NSWindow.didDeminiaturizeNotification,NSWindow.didEndLiveResizeNotification] {
            center.addObserver(self,selector:#selector(refresh),name:name,object:panel)
        }
        center.addObserver(self,selector:#selector(visibilityChanged),name:NSWindow.didChangeOcclusionStateNotification,object:panel)
        if #available(macOS 13.3,*) {
            center.addObserver(self,selector:#selector(refresh),name:Notification.Name(kMADimFlashingLightsChangedNotification as String),object:nil)
        }
        center.addObserver(self,selector:#selector(refresh),name:.NSProcessInfoPowerStateDidChange,object:nil)
        center.addObserver(self,selector:#selector(refresh),name:ProcessInfo.thermalStateDidChangeNotification,object:nil)
        let workspace=NSWorkspace.shared.notificationCenter
        workspace.addObserver(self,selector:#selector(refresh),name:NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,object:nil)
        for name in [NSWorkspace.activeSpaceDidChangeNotification,NSWorkspace.didActivateApplicationNotification] {
            workspace.addObserver(self,selector:#selector(visibilityChanged),name:name,object:nil)
        }
        for name in [NSWorkspace.sessionDidResignActiveNotification,NSWorkspace.sessionDidBecomeActiveNotification] {
            workspace.addObserver(self,selector:#selector(session(_:)),name:name,object:nil)
        }
        for name in ["com.apple.screenIsLocked","com.apple.screenIsUnlocked"] {
            DistributedNotificationCenter.default().addObserver(self,selector:#selector(lockChanged(_:)),name:NSNotification.Name(name),object:nil)
        }
        powerObserver=IOPSNotificationCreateRunLoopSource({ context in
            guard let context else{return}
            Unmanaged<ClockMotion>.fromOpaque(context).takeUnretainedValue().visibilityChanged()
        },Unmanaged.passUnretained(self).toOpaque())?.takeRetainedValue()
        if let powerObserver {CFRunLoopAddSource(CFRunLoopGetMain(),powerObserver,.commonModes)}
    }
    deinit {
        watch?.invalidate()
        if let powerObserver {CFRunLoopSourceInvalidate(powerObserver)}
        DistributedNotificationCenter.default().removeObserver(self)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }
    @objc private func session(_ n:Notification) {
        let inactive=n.name==NSWorkspace.sessionDidResignActiveNotification
        DispatchQueue.main.async{[weak self] in self?.sessionInactive=inactive;self?.refresh()}
    }
    @objc private func lockChanged(_ n:Notification) {
        let state=n.name.rawValue=="com.apple.screenIsLocked"
        DispatchQueue.main.async{[weak self] in self?.locked=state;self?.refresh()}
    }
    private var battery:Bool {
        guard let details=IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let kind=IOPSGetProvidingPowerSourceType(details)?.takeUnretainedValue() else{return false}
        return (kind as String)==kIOPSBatteryPowerValue
    }
    func stop() {
        watch?.invalidate();watch=nil
        pausedScenes.removeAll()
        pause()
    }
    private func pause(keepPresentation:Bool=false) {
        display.stop(keepPresentation:keepPresentation)
        allowed=false;covers=[];needsHitTest=false
        scenes.removeAll()
    }
    static func permitted(mode:String,photo:Bool,reduced:Bool,lowPower:Bool,suspended:Bool,space:Bool,visible:Bool)->Bool {
        mode != "static" && photo && !reduced && !lowPower && !suspended && space && visible
    }
    func transitionPlate(_ dissolve:CATransition) {
        if !scenes.isEmpty {surface.layer?.add(dissolve,forKey:"solarChange")}
    }
    @objc func refresh() {probe(rebuild:true)}
    @objc private func visibilityChanged() {probe(rebuild:false)}
    private func systemConditions(_ panel:NSWindow,_ owner:ClockController)->ClockMotionConditions {
        let power=ProcessInfo.processInfo,onBattery=battery
        return ClockMotionConditions(battery:onBattery,
            lowBattery:onBattery && IOPSGetBatteryWarningLevel().rawValue>=kIOPSLowBatteryWarningEarly.rawValue,
            lowPower:power.isLowPowerModeEnabled,reduced:ClockGlass.still,
            suspended:power.thermalState.rawValue>=ProcessInfo.ThermalState.serious.rawValue,
            ordered:panel.isVisible && !panel.isMiniaturized,onSpace:panel.isOnActiveSpace,
            visible:panel.occlusionState.contains(.visible),sessionHidden:locked || sessionInactive)
    }
    private func probe(rebuild:Bool) {
        guard Thread.isMainThread else {
            DispatchQueue.main.async{[weak self] in self?.probe(rebuild:rebuild)}
            return
        }
        guard let owner,let panel=owner.panel,let v=owner.clock else{stop();return}
        #if WIDGET_CHECKS
        let state=checkConditions ?? systemConditions(panel,owner)
        let now=checkTime ?? CACurrentMediaTime()
        #else
        let state=systemConditions(panel,owner)
        let now=CACurrentMediaTime()
        #endif
        simulated=false
        let hidden = state.ordered && (!state.onSpace || !state.visible)
        if !hidden {hiddenSince=nil}
        else if hiddenSince==nil {hiddenSince=now}
        // Let brief occlusions reuse the current plates. Once AppKit confirms
        // sustained occlusion, rely on its notifications and the minute tick.
        let duration=hiddenSince.map{now-$0} ?? 0
        let asleep=owner.displaySleeping || state.sessionHidden
        if asleep || duration>=5 {
            // Small panels keep one warm set for a quick return. The minute
            // tick also checks this deadline, without an extra wakeup.
            let pixels=v.photoCache.values.reduce(0){$0+$1.size.width*$1.size.height}
            let warm = !asleep && duration<60 && pixels>0 && pixels<=3*1024*1024
            defersDrawing = !warm
            stop();v.discardRasters(keepPhotos:warm);return
        }
        if defersDrawing {defersDrawing=false;v.needsDisplay=true}
        let mode=owner.motionMode
        let policy=Self.permitted(mode:mode,photo:v.photoStyle,reduced:state.reduced,
                                  lowPower:state.lowPower || state.lowBattery,suspended:state.suspended,space:true,visible:true)
        guard policy,state.ordered,v.selectedLocations.contains(where:owner.motionEnabled) else{stop();return}
        // Startup and partially covered cards still need the fallback probe.
        if watch==nil {
            let t=Timer(timeInterval:1.6,repeats:true){[weak self] _ in self?.visibilityChanged()}
            t.tolerance=0.35;watch=t;RunLoop.main.add(t,forMode:.default)
        }
        let nextEconomy=mode=="eco" || state.battery
        if hidden {
            // Keep the last camera frame during ordinary whole-window occlusion,
            // until the geometry, labels or playback policy need updating.
            if !scenes.isEmpty {pausedScenes=scenes}
            pause(keepPresentation:!rebuild && economy==nextEconomy && lastWindowFrame==panel.frame)
            return
        }
        if !pausedScenes.isEmpty {scenes=pausedScenes;pausedScenes.removeAll()}
        #if WIDGET_CHECKS
        let nextCovers=checkConditions == nil ? ClockVisibility.covers(panel) : checkCovers.map {
            $0.offsetBy(dx:panel.frame.minX,dy:panel.frame.minY)
        }
        hitTestDesktop=checkConditions==nil && !nextCovers.isEmpty
        #else
        let nextCovers=ClockVisibility.covers(panel)
        hitTestDesktop = !nextCovers.isEmpty
        #endif
        let changed=rebuild || !allowed || economy != nextEconomy || lastWindowFrame != panel.frame || covers != nextCovers || needsHitTest
        economy=nextEconomy;allowed=true;covers=nextCovers;lastWindowFrame=panel.frame
        if changed {layout()}
        // A visible border can keep AppKit's visibility bit set while the
        // cards are covered. Keep the base photos for regular minute redraws.
    }
    func layout() {
        guard allowed,let owner,let v=owner.clock,let panel=owner.panel,let root=panel.contentView else{return}
        let blocks=covers.map{$0.offsetBy(dx:-panel.frame.minX,dy:-panel.frame.minY)}.filter{$0.intersects(root.bounds)}
        needsHitTest=false
        CATransaction.begin();CATransaction.setDisableActions(true)
        defer {CATransaction.commit()}
        surface.frame=root.bounds
        let canvas=v.canvas,grid=canvas.grid
        let displays=NSScreen.screens.map{$0.frame.offsetBy(dx:-panel.frame.minX,dy:-panel.frame.minY)}
        var keep=Set<Int>()
        for (slot,i) in v.displayedCities.enumerated() {
            if keep.count >= 8 {break}
            let card=canvas.card(top:v.layoutHeight-10-CGFloat(grid.row(slot)*100),slot:slot)
            let offset=canvas.offset(slot),s=canvas.scale
            let kind=canvas.kind(slot), photo=kind.photo(card)
            let frame=CGRect(x:(photo.minX+offset.x)*s,y:(photo.minY+offset.y)*s,width:photo.width*s,height:photo.height*s)
            let visible=frame.intersection(surface.bounds)
            guard !visible.isNull,visible.width>=4,visible.height>=4,owner.motionEnabled(i) else{continue}
            let onScreen=displays.map{visible.intersection($0)}.filter{$0.width>=4 && $0.height>=4}
            guard !onScreen.isEmpty else{continue}
            if !onScreen.contains(where:{ClockVisibility.exposed($0,behind:blocks)}) {
                needsHitTest = needsHitTest || hitTestDesktop
                guard hitTestDesktop,!owner.scrolling,!v.draggingSize else{continue}
                // The center can still be hidden when Show Desktop exposes
                // only the edge of a card. Sample its interior corners too.
                let inset=visible.insetBy(dx:min(10,visible.width/4),dy:min(10,visible.height/4))
                let points=[visible.centerPoint,CGPoint(x:inset.minX,y:inset.minY),
                            CGPoint(x:inset.maxX,y:inset.minY),CGPoint(x:inset.minX,y:inset.maxY),
                            CGPoint(x:inset.maxX,y:inset.maxY)]
                guard points.contains(where:{NSWindow.windowNumber(at:panel.convertPoint(toScreen:$0),belowWindowWithWindowNumber:0)==panel.windowNumber}) else{continue}
            }
            let key=v.sceneKey(for:i),asset=v.photoKey(for:i)
            guard let map=SceneMap.all[asset],let image=v.backgroundPhoto(for:i) else{continue}
            let scene:ClockScene
            if let current=scenes[i],current.key==key {scene=current;scene.setEconomy(economy)}
            else {
                scene=ClockScene(key:key,scene:map,seed:i,economy:economy);scenes[i]=scene
            }
            let crop=v.imageCrop(image.size,card:photo,key:asset)
            let k=frame.width/crop.width
            let r=CGRect(x:-crop.minX*k,y:-crop.minY*k,width:image.size.width*k,height:image.size.height*k)
            let controls=canvas.controlArea(slot,card)
            let text=v.face(i)
            var blocked=kind == .classic ? FaceMetrics(text,card:card,controls:controls,scale:s).protected :
                FaceLayout(card,controls:controls,scale:s,text:text,kind:kind).exclusions(in:photo)
            scene.layer.cornerRadius=kind.radius*s
            for button in [owner.closeButton,owner.locationsButton,owner.layoutButton,owner.resizeHandle] as [NSView?] {
                guard let view=button,!view.isHidden,view.frame.intersects(frame) else{continue}
                blocked.append(view.frame.offsetBy(dx:-frame.minX,dy:-frame.minY).insetBy(dx:-2,dy:-2))
            }
            scene.fit(frame,image:r,protected:blocked)
            scene.configure(image,v,kind)
            guard scene.photo != nil,scene.coverage != nil else{continue}
            scene.setCaption(v,card,kind,s,controls)
            keep.insert(i)
        }
        for i in Array(scenes.keys) where !keep.contains(i) {scenes.removeValue(forKey:i)}
        if !simulated,let root=surface.layer {display.update(root,self,eco:economy)}
    }
    #if WIDGET_CHECKS
    func simulate(_ blocks:[CGRect],eco:Bool=false,live:Bool=false) {
        let origin=owner?.panel.frame.origin ?? .zero
        simulated = !live;display.stop()
        economy=eco;allowed=true
        covers=blocks.map{$0.offsetBy(dx:origin.x,dy:origin.y)}
        hitTestDesktop=false;layout()
    }
    #endif
}

let motionChoices=[("static","静态"),("smart","智能"),("eco","节能")]
extension ClockController {
    var motionMode:String {W.enabled("motion") ? settings.string(forKey:"world.motion") ?? "smart":"static"}
    func motionEnabled(_ i:Int)->Bool {(settings.object(forKey:"world.animate."+photoRegionKeys[i]) as? Bool) ?? true}
    @objc func toggleMotionCity(_ b:NSMenuItem) {
        let i=b.tag
        guard locations.indices.contains(i) else{return}
        settings.set(!motionEnabled(i),forKey:"world.animate."+photoRegionKeys[i])
        motion?.refresh()
        cityPicker?.refresh()
    }
}
