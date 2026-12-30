import Foundation

enum ClockDayPart: String, CaseIterable {
    case dawn, morning, noon, afternoon, dusk, night

    static func at(_ date: Date, latitude: Double, longitude: Double) -> Self {
        guard let daylightFraction = daylightFraction(date,latitude:latitude,longitude:longitude) else { return .night }
        switch daylightFraction {
        case ..<0.12: return .dawn
        case ..<0.38: return .morning
        case ..<0.62: return .noon
        case ..<0.88: return .afternoon
        default: return .dusk
        }
    }

    static func daylightFraction(_ date:Date, latitude:Double, longitude:Double) -> Double? {
        guard let sun = arc(date,latitude:latitude,longitude:longitude),
              abs(sun.angle) <= sun.half else { return nil }
        return (sun.angle + sun.half) / (2 * sun.half)
    }

    fileprivate static func arc(_ date: Date, latitude: Double, longitude: Double) -> (angle: Double, half: Double)? {
        let seconds = date.timeIntervalSince1970
        guard seconds.isFinite, (-90...90).contains(latitude), longitude.isFinite else { return nil }

        let (declination, equationOfTime) = solarPosition(at: seconds)
        let utcMinutes = seconds.truncatingRemainder(dividingBy: 86_400) / 60
        let degreesEast = longitude.remainder(dividingBy: 360)
        let hourAngle = (utcMinutes / 4 + equationOfTime / 4 + degreesEast - 180)
            .remainder(dividingBy: 360)

        let latitudeRadians = latitude * .pi / 180
        // Standard apparent sunrise and sunset include refraction and the Sun's radius.
        let horizon = sin(-0.833 * .pi / 180)
        let cosineAtHorizon = (horizon - sin(latitudeRadians) * sin(declination))
            / (cos(latitudeRadians) * cos(declination))
        guard cosineAtHorizon < 1 else { return nil }
        // When the Sun stays up, use the full apparent solar day for the five phases.
        let daylightHalfArc = acos(max(-1, cosineAtHorizon)) * 180 / .pi
        return (hourAngle, daylightHalfArc)
    }

    // NOAA's approximate solar position: declination in radians, equation of time in minutes.
    // https://gml.noaa.gov/grad/solcalc/calcdetails.html
    private static func solarPosition(at seconds: Double) -> (declination: Double, equationOfTime: Double) {
        let centuries = (seconds / 86_400 + 2_440_587.5 - 2_451_545) / 36_525
        let radiansPerDegree = Double.pi / 180
        let meanLongitude = (280.46646 + centuries * (36_000.76983 + 0.0003032 * centuries))
            .remainder(dividingBy: 360)
        let meanAnomaly = (357.52911 + centuries * (35_999.05029 - 0.0001537 * centuries))
            .remainder(dividingBy: 360) * radiansPerDegree
        let eccentricity = 0.016708634 - centuries * (0.000042037 + 0.0000001267 * centuries)
        let center = sin(meanAnomaly) * (1.914602 - centuries * (0.004817 + 0.000014 * centuries))
            + sin(2 * meanAnomaly) * (0.019993 - 0.000101 * centuries)
            + sin(3 * meanAnomaly) * 0.000289
        let omega = (125.04 - 1934.136 * centuries) * radiansPerDegree
        let apparentLongitude = (meanLongitude + center - 0.00569 - 0.00478 * sin(omega)) * radiansPerDegree
        let obliquityArcseconds = 21.448 - centuries * (46.815 + centuries * (0.00059 - 0.001813 * centuries))
        let meanObliquity = 23 + (26 + obliquityArcseconds / 60) / 60
        let obliquity = (meanObliquity + 0.00256 * cos(omega)) * radiansPerDegree
        let declination = asin(sin(obliquity) * sin(apparentLongitude))

        let longitude = meanLongitude * radiansPerDegree
        let halfObliquityTangent = tan(obliquity / 2)
        let y = halfObliquityTangent * halfObliquityTangent
        let equationOfTime = y * sin(2 * longitude) - 2 * eccentricity * sin(meanAnomaly)
            + 4 * eccentricity * y * sin(meanAnomaly) * cos(2 * longitude)
            - 0.5 * y * y * sin(4 * longitude) - 1.25 * eccentricity * eccentricity * sin(2 * meanAnomaly)
        return (declination, 4 * equationOfTime / radiansPerDegree)
    }
}

// The asset slot, sky artwork and motion geometry are separate identifiers.
enum ClockSlot: String, CaseIterable {
    case dawn, morning, noon, afternoon, sunset, dusk, evening, night

    #if BASIC
    static let cities = Set<String>()
    #else
    static let cities: Set<String> = ["newyork","shenzhen","brazil","pacific","sydney","auckland"]
    #endif

    var geometry: String {
        switch self {
        case .dawn, .morning: return "morning"
        case .noon, .afternoon: return "day"
        case .sunset, .dusk: return "dusk"
        case .evening, .night: return "night"
        }
    }

    var artwork: ClockDayPart {
        switch self {
        case .sunset: return .dusk
        case .evening: return .night
        default: return ClockDayPart(rawValue:rawValue)!
        }
    }

    // The apparent solar hour angle is zero at solar noon and advances
    // one degree per four solar minutes. UTC instants avoid civil-time
    // gaps, repeated hours, date-line and fixed-Pacific-offset assumptions.
    static func at(_ date: Date, latitude: Double, longitude: Double) -> Self {
        guard let sun = ClockDayPart.arc(date,latitude:latitude,longitude:longitude) else { return .night }
        let sinceRise = 4 * (sun.angle + sun.half)
        let sinceSet = 4 * (sun.angle - sun.half)
        if sinceRise < -35 { return .night }
        if sinceRise < 35 { return .dawn }
        if sun.angle < -0.24 * sun.half { return .morning }
        if sun.angle < 0.24 * sun.half { return .noon }
        if sinceSet < -40 { return .afternoon }
        if sinceSet < 0 { return .sunset }
        if sinceSet < 35 { return .dusk }
        if sinceSet < 150 { return .evening }
        return .night
    }
}
