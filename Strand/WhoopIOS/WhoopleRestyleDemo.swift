#if os(iOS) && DEBUG
import Foundation
import StrandAnalytics

/// DEBUG screenshot harness (`-WhoopleRestyleDemo YES`). Seeds prefs for Whoople restyle mockups.
enum WhoopleRestyleDemo {
    private static let flagKey = "WhoopleRestyleDemo"

    static var isActive: Bool { UserDefaults.standard.bool(forKey: flagKey) }

    /// Demo hydration readout (fl oz) when the store has not been seeded yet.
    static let demoTotalFlOz = 72
    static let demoGoalFlOz = 130

    /// Parse launch arguments and seed demo state. Call once from `StrandiOSApp.init` (DEBUG).
    static func applyLaunchArguments() {
        let args = ProcessInfo.processInfo.arguments
        if let idx = args.firstIndex(of: "-WhoopleRestyleDemo"),
           idx + 1 < args.count,
           args[idx + 1].uppercased() == "YES" {
            UserDefaults.standard.set(true, forKey: flagKey)
        }
        guard isActive else { return }
        seed()
    }

    /// UserDefaults + opt-in toggles for simulator captures. Hydration totals are surfaced by
    /// `WhoopleHydrationShell` when `isActive` until the user logs real drinks.
    static func seed() {
        let d = UserDefaults.standard
        d.set("Ryan", forKey: "noop.displayName")
        d.set(true, forKey: "WhoopleFoodDemo")
        d.set(true, forKey: HydrationStore.enabledKey)
        d.set(UnitSystem.imperial.rawValue, forKey: UnitPrefs.systemKey)

        d.set(true, forKey: "inactivity.enabled")
        d.set(60, forKey: "inactivity.thresholdMinutes")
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
    static func applyLaunchArguments() {}
}
#endif