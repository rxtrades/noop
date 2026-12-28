#if os(iOS) && DEBUG
import Foundation
import StrandAnalytics
import StrandDesign

/// DEBUG screenshot harness (`-WhoopleRestyleDemo YES`). Seeds prefs for Whoople restyle mockups.
enum WhoopleRestyleDemo {
    private static let flagKey = "WhoopleRestyleDemo"

    static var isActive: Bool { UserDefaults.standard.bool(forKey: flagKey) }

    /// Demo hydration readout (fl oz) when the store has not been seeded yet.
    static let demoTotalFlOz = 72
    static let demoGoalFlOz = 130

    /// Home rings / Apex demo (mockup boards).
    static let ringSleepPct = 84.0
    static let ringRecoveryPct = 84.0
    static let ringStrainDisplay = 9.4

    #if DEBUG
    static var dayScoreDemo: WhoopleDayScores.DemoRingValues? {
        guard isActive else { return nil }
        return WhoopleDayScores.DemoRingValues(
            sleepPct: ringSleepPct,
            recoveryPct: ringRecoveryPct,
            strain: ringStrainDisplay
        )
    }
    #else
    static var dayScoreDemo: WhoopleDayScores.DemoRingValues? { nil }
    #endif

    /// Food hero summary (Apex mockup 03).
    static let demoCarbsG = 68.0
    static let demoSugarG = 14.0
    static let demoFiberG = 19.4
    static let demoNetCarbsG = 48.6

    /// Parse launch arguments and seed demo state. Call once from `StrandiOSApp.init` (DEBUG).
    static func applyLaunchArguments() {
        let args = ProcessInfo.processInfo.arguments
        if let idx = args.firstIndex(of: "-WhoopleRestyleDemo"),
           idx + 1 < args.count,
           args[idx + 1].uppercased() == "YES" {
            UserDefaults.standard.set(true, forKey: flagKey)
        }
        applyAppearanceArguments()
        guard isActive else { return }
        seed()
    }

    private static func applyAppearanceArguments() {
        let args = ProcessInfo.processInfo.arguments
        WhoopleApexAppearance.applyLaunchArguments(args)
        if let idx = args.firstIndex(of: "-WhoopleRestyleAppearance"), idx + 1 < args.count {
            let raw = args[idx + 1].lowercased()
            switch raw {
            case "light":
                UserDefaults.standard.set(AppearanceMode.light.rawValue, forKey: AppearanceMode.storageKey)
            case "dark":
                UserDefaults.standard.set(AppearanceMode.dark.rawValue, forKey: AppearanceMode.storageKey)
            case "auto", "system":
                UserDefaults.standard.set(AppearanceMode.system.rawValue, forKey: AppearanceMode.storageKey)
            default: break
            }
            return
        }
        if let idx = args.firstIndex(of: "--demo-screen"), idx + 1 < args.count {
            let screen = args[idx + 1].lowercased()
            if screen == "restyle-home-dark" {
                UserDefaults.standard.set(AppearanceMode.dark.rawValue, forKey: AppearanceMode.storageKey)
            } else if screen.hasPrefix("restyle-") {
                UserDefaults.standard.set(AppearanceMode.light.rawValue, forKey: AppearanceMode.storageKey)
            }
            return
        }
        // Demo prefs persist across launches; follow the simulator when not capturing a screen.
        if UserDefaults.standard.bool(forKey: flagKey), !args.contains("--demo-screen") {
            UserDefaults.standard.set(AppearanceMode.system.rawValue, forKey: AppearanceMode.storageKey)
        }
    }

    /// UserDefaults + opt-in toggles for simulator captures. Hydration totals are surfaced by
    /// `WhoopleHydrationShell` when `isActive` until the user logs real drinks.
    static func seed() {
        let d = UserDefaults.standard
        d.set("Ryan", forKey: "noop.displayName")
        d.set(true, forKey: "WhoopleFoodDemo")
        d.set(true, forKey: HydrationStore.enabledKey)
        d.set(UnitSystem.imperial.rawValue, forKey: UnitPrefs.systemKey)
        d.set(EffortScale.whoop.rawValue, forKey: UnitPrefs.effortScaleKey)

        d.set(true, forKey: PuffinExperiment.journalReminderKey)
        d.set(false, forKey: "behavior.smartAlarmEnabled")
        WhoopleNotificationReads.clear(defaults: d)

        d.set(true, forKey: "inactivity.enabled")
        d.set(45, forKey: "inactivity.thresholdMinutes")
        d.set(true, forKey: "inactivity.activeHoursEnabled")
        d.set(9 * 60, forKey: "inactivity.activeStartMinutes")
        d.set(21 * 60, forKey: "inactivity.activeEndMinutes")
        d.set(2, forKey: "inactivity.buzzLoops")

        let now = Int(Date().timeIntervalSince1970)
        d.set(now - 52 * 60, forKey: "inactivity.lastBuzzAt")

        FoodDemo.ensureMealPhoto()
    }
}
#endif

#if os(iOS) && !DEBUG
/// Release builds compile out demo helpers; `isActive` is always false.
enum WhoopleRestyleDemo {
    static var isActive: Bool { false }
    static let demoTotalFlOz = 0
    static let demoGoalFlOz = 0
    static let ringSleepPct = 0.0
    static let ringRecoveryPct = 0.0
    static let ringStrainDisplay = 0.0
    static let demoCarbsG = 0.0
    static let demoSugarG = 0.0
    static let demoFiberG = 0.0
    static let demoNetCarbsG = 0.0
    static var dayScoreDemo: WhoopleDayScores.DemoRingValues? { nil }
    static func applyLaunchArguments() {
        WhoopleApexAppearance.applyLaunchArguments()
    }
}
#endif