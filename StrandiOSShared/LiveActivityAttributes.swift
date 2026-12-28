#if os(iOS)
import Foundation
import ActivityKit

/// Live Activity attributes for an active live-HR / workout session. Shared between the app (which
/// starts/updates the activity) and the widget extension (which renders it on the Lock Screen and in
/// the Dynamic Island).
public struct NOOPActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        public var bpm: Int?
        public var recovery: Int?
        public var bonded: Bool
        // Effort / strain on NOOP's 0–100 axis (#446) — one more stat in the Dynamic Island expanded
        // region. OPTIONAL with a nil default so an activity started by an older build still decodes.
        public var effort: Int?
        /// The active device's battery percent (the same number the app shows), so the banner can say
        /// "Battery" for the strap's charge. `recovery` is the day's Charge SCORE, not the battery, and the
        /// two were easy to confuse on the Lock Screen. Optional with a nil default so an activity started by
        /// an older build still decodes.
        public var battery: Int?
        /// Effort already formatted on the user's chosen scale (0-21 WHOOP axis or 0-100), exactly as the app
        /// shows it, so the banner and the app never disagree. Falls back to `effort` when nil (older build).
        public var effortLabel: String?

        public init(bpm: Int?, recovery: Int?, bonded: Bool, effort: Int? = nil,
                    battery: Int? = nil, effortLabel: String? = nil) {
            self.bpm = bpm
            self.recovery = recovery
            self.bonded = bonded
            self.effort = effort
            self.battery = battery
            self.effortLabel = effortLabel
        }
    }

    /// Static title shown for the session.
    public var title: String

    public init(title: String = "Live HR") {
        self.title = title
    }
}
#endif
