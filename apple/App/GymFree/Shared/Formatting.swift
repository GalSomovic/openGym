import Foundation
import OpenGymCore

enum Fmt {
    /// openGym's weight decimals (`wdec`): 1 or 2, display only. Kept in step with the profile
    /// by `sync`, the way openGym's App.jsx pushes it to lib/format.js.
    nonisolated(unsafe) static var weightDecimals = 1

    @MainActor static func sync(_ store: GymStore) { weightDecimals = store.prefs()?.wdec ?? 1 }

    /// openGym's fmtNum: up to `decimals` places (the weight decimals by default), no trailing zeros.
    static func num(_ v: Double, decimals: Int? = nil) -> String {
        v.formatted(.number.precision(.fractionLength(0...(decimals ?? weightDecimals))))
    }

    /// Weekday names in openGym's numbering (0 Sunday … 6 Saturday), in the device language.
    static func weekday(_ day: Int, short: Bool = false) -> String {
        let cal = Calendar.current
        let names = short ? cal.shortStandaloneWeekdaySymbols : cal.standaloneWeekdaySymbols
        return names[(day % 7 + 7) % 7]
    }

    /// The week from the profile's first day (openGym's weekStart: 1 Monday, 0 Sunday).
    static func weekOrder(start: Int) -> [Int] { (0..<7).map { (start + $0) % 7 } }

    static func todayISO(_ date: Date = .now) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func exercises(_ n: Int) -> String {
        String(localized: "\(n) exercises")
    }

    /// A clock: "1:05:09" or "32:10", with the language's digits.
    static func clock(_ seconds: Double) -> String {
        let d = Duration.seconds(max(0, Int(seconds)))
        return d.formatted(.time(pattern: seconds >= 3600 ? .hourMinuteSecond : .minuteSecond))
    }

    /// A pace per km or mile, "5:41", or "–:––" when there is none yet.
    static func pace(_ secondsPerUnit: Double?) -> String {
        guard let s = secondsPerUnit, s.isFinite, s > 0 else { return "–:––" }
        return clock(s.rounded())
    }

    /* ------------------------------ units ------------------------------ */
    // The engine keeps its units as "kg" / "lb" (and km/h or mph for speeds); these word them
    // in the device language (CLDR's symbols: "кг", "ק״ג", "公斤"…) through Measurement.

    private static func unitStyle(_ width: Formatter.UnitStyle = .short) -> MeasurementFormatter {
        let f = MeasurementFormatter()
        f.locale = .autoupdatingCurrent
        f.unitOptions = .providedUnit
        f.unitStyle = width
        return f
    }

    static func massUnit(_ unit: String?) -> UnitMass { unit == "lb" ? .pounds : .kilograms }

    /// "kg" or "lb" as the language writes it, for column heads and fields. Anything else (an
    /// effort scale the engine names, say) is returned as it is.
    static func unit(_ unit: String?) -> String {
        let u = unit ?? "kg"
        guard u == "kg" || u == "lb" else { return u }
        return unitStyle().string(from: massUnit(u))
    }

    /// A weight with its unit: "60 kg", "60 кг", "٦٠ كغ".
    static func weight(_ v: Double, unit: String?, decimals: Int? = nil) -> String {
        Measurement(value: v, unit: massUnit(unit)).formatted(
            .measurement(width: .abbreviated, usage: .asProvided,
                         numberFormatStyle: .number.precision(.fractionLength(0...(decimals ?? weightDecimals)))))
    }

    /// Minutes: "30 min".
    static func minutes(_ m: Double) -> String {
        Measurement(value: m, unit: UnitDuration.minutes).formatted(
            .measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0...1))))
    }

    /// Seconds: "45 s".
    static func seconds(_ s: Double) -> String {
        Measurement(value: s.rounded(), unit: UnitDuration.seconds).formatted(
            .measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0))))
    }

    /// A length of time in hours and minutes: "45 min", "1 hr, 20 min" (in the device language).
    static func duration(_ m: Int) -> String {
        Duration.seconds(max(0, m) * 60).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
    }

    /// "kcal" and "g" as the language writes them (food values).
    static var kcal: String { unitSymbol(UnitEnergy.kilocalories) }
    static var grams: String { unitSymbol(UnitMass.grams) }

    /// The short unit word alone ("min", "s", "km"…), for a label under a big number.
    static func unitSymbol(_ unit: Dimension) -> String { unitStyle().string(from: unit) }
}

/// GPS distances and speeds, worded in the device language (MotionFormat itself is in
/// OpenGymCore and only knows km and miles as such).
extension MotionFormat {
    private var lengthUnit: UnitLength { imperial ? .miles : .kilometers }
    private var speedUnitValue: UnitSpeed { imperial ? .milesPerHour : .kilometersPerHour }

    /// "km" or "mi" as the language writes it.
    var distanceLabel: String { Fmt.unitSymbol(lengthUnit) }
    /// "km/h" or "mph" as the language writes it.
    /// "km/h" or "mph" in English (iOS writes "mi/hr" for US English), as the language writes it otherwise.
    var speedLabel: String {
        if Bundle.main.preferredLocalizations.first == "en" { return imperial ? "mph" : "km/h" }
        return Fmt.unitSymbol(speedUnitValue)
    }

    /// "2.34 km".
    func distanceText(_ meters: Double) -> String {
        Measurement(value: meters / perMeters, unit: lengthUnit).formatted(
            .measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(2))))
    }

    /// "18.2 km/h".
    func speedText(kmh: Double) -> String {
        Measurement(value: imperial ? kmh / 1.609344 : kmh, unit: speedUnitValue).formatted(
            .measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(1))))
    }

    /// "5:41 /km".
    func paceText(_ secondsPerUnit: Double?) -> String {
        String(localized: "\(Fmt.pace(secondsPerUnit)) /\(distanceLabel)", comment: "A pace: minutes:seconds per kilometre or mile")
    }
}
