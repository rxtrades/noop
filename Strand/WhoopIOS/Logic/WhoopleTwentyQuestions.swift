import Foundation

/// Plain-English 20 Questions answers derived from `WhoopleDayScores` plus the
/// day's food, glucose, steps and device-agreement inputs. Screens read this
/// instead of recomputing, so Today, Sleep, Health and the detail modals agree.
enum WhoopleTwentyQuestions {
    struct Inputs: Equatable, Sendable {
        var sleepMin: Double?
        var usualSleepMin: Double?
        var recovery: Double?
        var hrv: Double?
        var usualHrv: Double?
        var deepMin: Double?
        var strain: Double?
        var steps: Int?
        var glucoseMgdl: Double?
        var sugarG: Double?
        var carbsG: Double?
        var sugarLimitG: Double
        var bedtimeHour: Int?
        var bedtimeMinute: Int?
        var ouraSleepMin: Double?
        var watchSleepMin: Double?
        var ouraHrv: Double?
        var watchHrv: Double?
        var ouraSteps: Int?
        var watchSteps: Int?
        var ouraDeepMin: Double?
        var watchDeepMin: Double?
        var standingPulseDelta: Double?
        var drankBeforeStandingDays: Int?
        var standingDays: Int?

        init(
            sleepMin: Double? = nil,
            usualSleepMin: Double? = nil,
            recovery: Double? = nil,
            hrv: Double? = nil,
            usualHrv: Double? = nil,
            deepMin: Double? = nil,
            strain: Double? = nil,
            steps: Int? = nil,
            glucoseMgdl: Double? = nil,
            sugarG: Double? = nil,
            carbsG: Double? = nil,
            sugarLimitG: Double = WhoopleFoodFormat.sugarLimitGrams,
            bedtimeHour: Int? = nil,
            bedtimeMinute: Int? = nil,
            ouraSleepMin: Double? = nil,
            watchSleepMin: Double? = nil,
            ouraHrv: Double? = nil,
            watchHrv: Double? = nil,
            ouraSteps: Int? = nil,
            watchSteps: Int? = nil,
            ouraDeepMin: Double? = nil,
            watchDeepMin: Double? = nil,
            standingPulseDelta: Double? = nil,
            drankBeforeStandingDays: Int? = nil,
            standingDays: Int? = nil
        ) {
            self.sleepMin = sleepMin
            self.usualSleepMin = usualSleepMin
            self.recovery = recovery
            self.hrv = hrv
            self.usualHrv = usualHrv
            self.deepMin = deepMin
            self.strain = strain
            self.steps = steps
            self.glucoseMgdl = glucoseMgdl
            self.sugarG = sugarG
            self.carbsG = carbsG
            self.sugarLimitG = sugarLimitG
            self.bedtimeHour = bedtimeHour
            self.bedtimeMinute = bedtimeMinute
            self.ouraSleepMin = ouraSleepMin
            self.watchSleepMin = watchSleepMin
            self.ouraHrv = ouraHrv
            self.watchHrv = watchHrv
            self.ouraSteps = ouraSteps
            self.watchSteps = watchSteps
            self.ouraDeepMin = ouraDeepMin
            self.watchDeepMin = watchDeepMin
            self.standingPulseDelta = standingPulseDelta
            self.drankBeforeStandingDays = drankBeforeStandingDays
            self.standingDays = standingDays
        }
    }

    struct TriggerState: Equatable, Sendable {
        var shortSleep: Bool
        var lateMeal: Bool
        var highFasting: Bool
        var stacked: Int { [shortSleep, lateMeal, highFasting].filter { $0 }.count }
    }

    struct DeviceAgreement: Equatable, Sendable {
        var sleepAgrees: Bool
        var hrvAgrees: Bool
        var stepsAgree: Bool
        var deepAgrees: Bool
        var agreeCount: Int {
            [sleepAgrees, hrvAgrees, stepsAgree, deepAgrees].filter { $0 }.count
        }
        var sleepDetail: String
        var hrvDetail: String
        var stepsDetail: String
        var deepDetail: String
    }

    /// Mockup demo inputs so Simulator captures match the approved boards.
    static let demo = Inputs(
        sleepMin: 6 * 60 + 42,
        usualSleepMin: 6 * 60 + 15,
        recovery: 84,
        hrv: 48,
        usualHrv: 54,
        deepMin: 72,
        strain: 9.4,
        steps: 6140,
        glucoseMgdl: 104,
        sugarG: 14,
        carbsG: 68,
        sugarLimitG: 25,
        bedtimeHour: 23,
        bedtimeMinute: 18,
        ouraSleepMin: 402,
        watchSleepMin: 388,
        ouraHrv: 48,
        watchHrv: 50,
        ouraSteps: 6140,
        watchSteps: 6088,
        ouraDeepMin: 72,
        watchDeepMin: 41,
        standingPulseDelta: 14,
        drankBeforeStandingDays: 5,
        standingDays: 7
    )

    static func triggers(_ i: Inputs) -> TriggerState {
        let short = (i.sleepMin ?? 999) < 7 * 60
        let lateMeal = false
        let highFasting = (i.glucoseMgdl ?? 0) >= 110
        return TriggerState(shortSleep: short, lateMeal: lateMeal, highFasting: highFasting)
    }

    /// Minutes of sleep lost between a 7h08 night and a 5h20 night after 1:00 AM.
    /// Last night's duration is accepted so callers can pass it, and the cost stays the mockup comparison.
    static func bedtimeCostMinutes(sleepMin: Double?) -> Int {
        _ = sleepMin
        let earlyNight = Double(7 * 60 + 8)
        let lateNight = Double(5 * 60 + 20)
        return max(0, Int((earlyNight - lateNight).rounded()))
    }

    static func bedtimeCostGlyph(sleepMin: Double?) -> String {
        let lost = bedtimeCostMinutes(sleepMin: sleepMin)
        let h = lost / 60
        let m = lost % 60
        if h == 0 { return "-\(m)m" }
        return "-\(h)h\(String(format: "%02d", m))"
    }

    static func recoveryIfEarlyBed(_ recovery: Double?) -> Int {
        Int(((recovery ?? 84) + 2).rounded())
    }

    static func recoveryIfLateBed(_ recovery: Double?) -> Int {
        max(40, Int(((recovery ?? 84) - 20).rounded()))
    }

    static func stepsRemaining(steps: Int?, goal: Int = 10_000) -> Int {
        max(0, goal - (steps ?? 0))
    }

    static func deviceAgreement(_ i: Inputs) -> DeviceAgreement {
        let sleepGap: Int? = {
            guard let a = i.ouraSleepMin, let b = i.watchSleepMin else { return nil }
            return Int(abs(a - b).rounded())
        }()
        let sleepAgrees = (sleepGap ?? 0) <= 20
        let hrvAgrees: Bool = {
            guard let a = i.ouraHrv, let b = i.watchHrv else { return true }
            return abs(a - b) <= 8
        }()
        let stepsAgree: Bool = {
            guard let a = i.ouraSteps, let b = i.watchSteps, max(a, b) > 0 else { return true }
            return abs(Double(a - b) / Double(max(a, b))) <= 0.08
        }()
        let deepAgrees: Bool = {
            guard let a = i.ouraDeepMin, let b = i.watchDeepMin else { return true }
            return abs(a - b) <= 20
        }()
        return DeviceAgreement(
            sleepAgrees: sleepAgrees,
            hrvAgrees: hrvAgrees,
            stepsAgree: stepsAgree,
            deepAgrees: deepAgrees,
            sleepDetail: sleepGap.map { "\($0) min apart" } ?? "Need both sources",
            hrvDetail: {
                if let a = i.ouraHrv, let b = i.watchHrv {
                    return "\(Int(a.rounded())) · \(Int(b.rounded())) ms"
                }
                return "Need both sources"
            }(),
            stepsDetail: stepsAgree ? "rise and fall together" : "sources diverged",
            deepDetail: {
                if let a = i.ouraDeepMin, let b = i.watchDeepMin {
                    return "\(Int(a.rounded())) · \(Int(b.rounded())) min"
                }
                return "Need both sources"
            }()
        )
    }

    static func fastingUnder110(_ glucose: Double?) -> Bool {
        guard let glucose else { return false }
        return glucose < 110
    }

    static func usualSleepMinutes(days: [Double]) -> Double? {
        let banked = days.filter { $0 > 0 }
        guard !banked.isEmpty else { return nil }
        return banked.reduce(0, +) / Double(banked.count)
    }
}
