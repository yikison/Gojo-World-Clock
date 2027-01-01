import Foundation

// Source used by the Shenzhen Meteorological Bureau's home-page warning panel.
// Decode only the active Shenzhen list. Never execute the surrounding JavaScript,
// or read historical/cancelled bulletins, Hong Kong or the Shenshan list.
struct ShenzhenWarning {
    static let source=URL(string:"https://weather.121.com.cn/data_cache/szWeather/alarm/szAlarm.js")!
    let generated:Date, level:Float
    func strength(at now:Date)->Float {
        (-75..<900).contains(now.timeIntervalSince(generated)) ? level:0
    }
    static func parse(_ bytes:Data,now:Date)->Self? {
        guard bytes.count<512_000,let text=String(data:bytes,encoding:.utf8),
              text.hasPrefix("/*@cdate:"), let prefix=text.range(of:"var SZ121_AlarmInfo = "),
              let end=text.range(of:";}catch",options:.backwards),prefix.upperBound<end.lowerBound,
              let root=try? JSONSerialization.jsonObject(with:Data(text[prefix.upperBound..<end.lowerBound].utf8)) as? [String:Any],
              let active=root["subAlarm"] as? [[String:Any]] else{return nil}
        let clock=DateFormatter()
        clock.locale=Locale(identifier:"en_US_POSIX");clock.timeZone=TimeZone(identifier:"Asia/Shanghai")
        clock.dateFormat="yyyy-MM-dd HH:mm:ss"
        guard let generated=clock.date(from:String(text.dropFirst(9).prefix(19))),
              (-75..<900).contains(now.timeIntervalSince(generated)) else{return nil}
        let levels:[String:Float]=["白色":0.18,"蓝色":0.38,"黄色":0.62,"橙色":0.82,"红色":1]
        let level=active.compactMap { row -> Float? in
            guard row["alarmType"] as? String=="台风",let color=row["alarmColor"] as? String,
                  let area=row["alarmArea"] as? String,
                  ["全市","全市陆地","全市陆地和海区","深圳市","全市陆地及海区"].contains(area),
                  let date=row["date"] as? String,let issued=clock.date(from:date),
                  (0...86400).contains(generated.timeIntervalSince(issued)),
                  let message=row["str"] as? String,message.contains("深圳市气象台"),
                  message.contains("台风"+color+"预警"),
                  !["测试","演练","模拟","解除","取消","失效","终止"].contains(where:message.contains) else{return nil}
            return levels[color]
        }.max()
        return level.map{Self(generated:generated,level:$0)}
    }
}

extension ClockController {
    func resetWarning() {
        warningTask?.cancel();warningTask=nil;warningRequestID=nil
        if clock?.warning != nil {clock?.warning=nil}
    }
    #if !BASIC
    var warningEligible:Bool {
        weatherOnline && !activitySuspended && panelVisible && dynamicWeather
            && motionEnabled(0) && clock.photoStyle && visibleWeatherCities().contains(0)
            && clock.liveWeather(0) != nil
    }
    #endif
    func fetchWarning() {
        #if !BASIC
        guard warningEligible else{resetWarning();return}
        guard warningRequestID == nil else{return}
        let id=UUID()
        warningTask?.cancel();warningRequestID=id
        var request=URLRequest(url:ShenzhenWarning.source,cachePolicy:.reloadIgnoringLocalCacheData,timeoutInterval:12)
        request.httpShouldHandleCookies=false
        warningTask=URLSession.shared.dataTask(with:request) { [weak self] data,response,error in
            var notice:ShenzhenWarning?
            if error==nil,let http=response as? HTTPURLResponse,http.statusCode==200,
               http.url==ShenzhenWarning.source,let data {notice=ShenzhenWarning.parse(data,now:Date())}
            let result=notice
            DispatchQueue.main.async {
                guard let self,self.warningRequestID==id else{return}
                guard self.warningEligible else{self.resetWarning();return}
                self.warningTask=nil;self.warningRequestID=nil
                if self.clock.warning != nil || result != nil {
                    self.clock.warning=result;self.clock.needsDisplay=true;self.refreshMotion()
                }
            }
        }
        warningTask?.resume()
        #endif
    }
}
