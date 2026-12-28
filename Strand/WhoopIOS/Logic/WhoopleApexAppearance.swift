import Foundation

/// Daytime light vs evening dark for the Apex restyle.
/// Evening window is 6:00 PM through 5:59 AM local time. `auto` follows that clock;
/// `light` / `dark` pin the scheme. Launch argument `-WhoopleRestyleAppearance`
/// writes the same store so Simulator captures can force a mode.
enum WhoopleApexAppearance: String, CaseIterable, Identifiable, Sendable {
    case auto
    case light
    case dark

    var id: String { rawValue }

    static let storageKey = "whoople.apex.appearance"
    static let launchArgument = "-WhoopleRestyleAppearance"

    /// Inclusive start of evening (18:00) and exclusive end (06:00).
    static let eveningStartHour = 18
    static let eveningEndHour = 6

    var label: String {
        switch self {
        case .auto: return "Auto by time"
        case .light: return "Daytime light"
        case .dark: return "Evening dark"
        }
    }

    static func resolve(_ raw: String?) -> WhoopleApexAppearance {
        WhoopleApexAppearance(rawValue: (raw ?? "").lowercased()) ?? .auto
    }

    /// True when local hour is in `[18, 24) U [0, 6)`.
    static func isEveningHour(_ date: Date = Date(), calendar: Calendar = .current) -> Bool {
        let hour = calendar.component(.hour, from: date)
        return hour >= eveningStartHour || hour < eveningEndHour
    }

    /// Whether the Apex canvas should render dark for this preference and clock.
    static func isDark(
        preference: WhoopleApexAppearance,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Bool {
        switch preference {
        case .light: return false
        case .dark: return true
        case .auto: return isEveningHour(now, calendar: calendar)
        }
    }

    /// Parse `-WhoopleRestyleAppearance light|dark|auto`. Unknown values are ignored.
    static func preference(fromLaunchArguments args: [String]) -> WhoopleApexAppearance? {
        guard let idx = args.firstIndex(of: launchArgument), idx + 1 < args.count else { return nil }
        let raw = args[idx + 1].lowercased()
        if raw == "system" { return .auto }
        return WhoopleApexAppearance(rawValue: raw)
    }

    static func applyLaunchArguments(
        _ args: [String] = ProcessInfo.processInfo.arguments,
        defaults: UserDefaults = .standard
    ) {
        if let pref = preference(fromLaunchArguments: args) {
            defaults.set(pref.rawValue, forKey: storageKey)
        }
    }
}
