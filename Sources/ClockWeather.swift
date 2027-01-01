import Cocoa
import Network

// Current precipitation and snowfall are accumulations, in mm and cm respectively.
extension WeatherReading {
    func hourly(_ accumulation:Double?) -> Double? {
        guard let value=accumulation, value.isFinite, value>=0,
              let seconds=intervalSeconds,(1...3600).contains(seconds) else{return nil}
        return value*3600/Double(seconds)
    }
    func displayable(at now:Date)->Bool {
        guard let observed else {return false}
        return (-75..<1800).contains(now.timeIntervalSince(observed))
            && (-75..<1800).contains(now.timeIntervalSince(fetched))
            && (-75..<1800).contains(fetched.timeIntervalSince(observed))
    }
    var thunder:Bool {[95,96,97,99].contains(code)}
    var snowCode:Bool {[71,73,75,77,85,86].contains(code)}
    func current(at now:Date,confirmed:Date?)->Bool {
        guard confirmed==fetched,let model=observed else{return false}
        return (-75..<720).contains(now.timeIntervalSince(fetched))
            && (-75..<1800).contains(now.timeIntervalSince(model))
            && (-75..<1800).contains(fetched.timeIntervalSince(model))
    }
    var hazardous:Bool {code>=45 || (windKmh ?? 0)>=35 || (gustKmh ?? 0)>=55}
}

extension ClockView {
    func liveWeather(_ i:Int)->WeatherReading? {
        guard let r=weather[i],r.current(at:now,confirmed:confirmedWeather[i]) else{return nil}
        return r
    }
}

extension ClockController {
    func watchConnection() {
        weatherNetwork.pathUpdateHandler = { [weak self] path in
            self?.connectionChanged(path.status == .satisfied)
        }
        weatherNetwork.start(queue:.main)
    }
    func connectionChanged(_ connected:Bool) {
        guard connected != weatherOnline else{return}
        weatherOnline=connected
        if connected {fetchWeather();return}
        cancelWeather()
        weatherAttempts.removeAll()
        clock.confirmedWeather.removeAll()
        clock.needsDisplay=true
        refreshMotion()
    }
}

#if !BASIC
import MediaAccessibility

struct SkyState:Equatable {
    var sz=V4.zero, wx=V4.zero
    static let clear=SkyState()
    // Visual weights, never warning criteria. Only a separate active bulletin can set wx.w.
    init(_ r:WeatherReading?=nil,cyclone:Float=0) {
        guard let r else{return}
        let nominal:Double
        switch r.code {
        case 51,56: nominal=0.17
        case 53,61,66,80: nominal=0.30
        case 55,57: nominal=0.38
        case 63,81: nominal=0.56
        case 65,67: nominal=0.81
        case 82: nominal=0.96
        case 95,96: nominal=0.55
        case 97,99: nominal=0.84
        default: nominal=0
        }
        let rate=r.hourly(r.rainMM)
        var rain=nominal
        if nominal>0,let rate {
            rain=0.64*nominal+0.36*min(1,sqrt(rate/16))
            if r.thunder && rate==0 {rain=0}
        }
        var snow:Double=0
        if r.snowCode {
            snow=[75,86].contains(r.code) ? 0.94:r.code==73 ? 0.63:0.34
            if let cm=r.hourly(r.snowCM) {snow=0.68*snow+0.32*min(1,sqrt(cm/3))}
        }
        func valid(_ v:Double?)->Double {
            guard let v,(0...350).contains(v) else{return 0}
            return v
        }
        let wind=valid(r.windKmh), gust=max(wind,valid(r.gustKmh))
        let force=min(1,max(0,max((wind-20)/28,(gust-32)/44)))
        let bearing=r.windFrom.flatMap{(0...360).contains($0) ? $0:nil}
        let axis=bearing.map{-sin($0 * .pi/180)} ?? 0
        let cross=axis*min(1,(0.72*wind+0.28*gust)/50)
        let cloud=r.cloudPercent.flatMap{(0...100).contains($0) ? $0/100:nil} ?? 0
        let deck=max(r.code==3 ? 0.85:r.code==2 ? 0.38:r.code==1 ? 0.10:0, max(0,(cloud-0.20)/0.80))
        let mist=r.visibilityM.flatMap{(0...1000000).contains($0) ? max(0,1-$0/5000):nil} ?? 0
        let fog=max([45,48].contains(r.code) ? 0.76:0, mist * (rain+snow>0 ? 0.48:1))
        let cover=max(deck,min(1,rain+0.18*(rain>0 ? 1:0)),snow, fog*0.7,r.thunder ? 0.86:0)
        sz=V4(Float(rain),r.thunder ? 1:0,Float(cross),Float(force))
        wx=V4(Float(cover),Float(fog),Float(snow),cyclone)
        if wx == .zero && force==0 && !r.thunder {sz = .zero}
    }
    static var dimFlashes:Bool {
        if #available(macOS 13.3,*) {return MADimFlashingLightsEnabled()}
        return true
    }
}

// Transitions use submitted frame time, so a covered card cannot fast-forward.
struct WeatherBlend {
    private var from=SkyState.clear, to=SkyState.clear
    private var last:Double?, start:Double=0, duration:Double=2.8
    mutating func retarget(_ next:SkyState,immediate:Bool) {
        if immediate || last == nil {from=next;to=next;last=nil;return}
        guard next != to,let last else{return}
        from=value(at:last)
        start=last
        duration=next.sz.x<from.sz.x ? 8:2.8
        to=next
        if next.sz.y==0 {from.sz.y=0}
        if next.wx.w==0 {from.wx.w=0}
    }
    mutating func value(at seconds:Double)->SkyState {
        last=seconds
        guard from != to else{return to}
        let t=Float(min(1,max(0,(seconds-start)/duration)))
        let k=t*t*(3-2*t)
        var s=from
        s.sz+=(to.sz-from.sz)*k
        s.wx+=(to.wx-from.wx)*k
        if t>=1 {from=to;return to}
        return s
    }
}
extension ClockController {
    var dynamicWeatherPreference:Bool {settings.object(forKey:"world.dynamicWeather") as? Bool ?? true}
    var dynamicWeather:Bool {motionMode != "static" && dynamicWeatherPreference}
    @objc func toggleDynamicWeather(_ item:NSMenuItem) {
        guard motionMode != "static" else{return}
        settings.set(!dynamicWeatherPreference,forKey:"world.dynamicWeather")
        item.state=dynamicWeather ? .on:.off
        if !dynamicWeather { resetWarning() }
        refreshMotion();weatherTargetsChanged()
        if dynamicWeather {fetchWarning()}
    }
}
#endif
