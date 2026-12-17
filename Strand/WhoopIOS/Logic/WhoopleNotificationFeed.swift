import Combine
import Foundation

/// The Home bell and the notifications screen share this list. A row exists only while its live
/// condition is due (move break, journal reminder, wake backup). The badge is the unread count of
/// that same list, so the two cannot drift. Reading a row stores its kind for the local day.
enum WhoopleNotificationFeed {
    enum Kind: String, Equatable, Hashable, CaseIterable {
        case moveBreak
        case journal
        case wakeBackup
    }

    struct Item: Equatable, Identifiable {
        var id: Kind { kind }
        var kind: Kind
        var title: String
        var body: String
        var symbol: String
        var read: Bool
    }

    struct Inputs: Equatable {
        var seatedMinutes: Int
        var thresholdMinutes: Int
        var journalReminderOn: Bool
        var smartAlarmOn: Bool
        /// Kinds already opened today. A read kind stays out of the badge until the next local day.
        var readKinds: Set<Kind>
    }

    /// Every due reminder, read and unread, in bell order.
    static func items(from inputs: Inputs) -> [Item] {
        var list: [Item] = []
        if inputs.seatedMinutes >= inputs.thresholdMinutes {
            list.append(Item(
                kind: .moveBreak,
                title: "Move break",
                body: "You have been seated for \(inputs.seatedMinutes) min. A short walk resets the clock.",
                symbol: "figure.walk",
                read: inputs.readKinds.contains(.moveBreak)
            ))
        }
        if inputs.journalReminderOn {
            list.append(Item(
                kind: .journal,
                title: "Journal",
                body: "Log how you feel today to sharpen recovery coaching.",
                symbol: "book",
                read: inputs.readKinds.contains(.journal)
            ))
        }
        if inputs.smartAlarmOn {
            list.append(Item(
                kind: .wakeBackup,
                title: "Wake backup",
                body: "A phone notification is scheduled as backup for your strap alarm.",
                symbol: "alarm",
                read: inputs.readKinds.contains(.wakeBackup)
            ))
        }
        return list
    }

    static func unreadItems(from inputs: Inputs) -> [Item] {
        items(from: inputs).filter { !$0.read }
    }

    /// Home bell badge. Always equal to `unreadItems(from:)`.
    static func badgeCount(from inputs: Inputs) -> Int {
        unreadItems(from: inputs).count
    }
}

/// Local-day read marks for the Home bell. A kind read today is unread again tomorrow if it is still due.
enum WhoopleNotificationReads {
    static let storageKey = "whoople.notifications.readKindsByDay"

    static func localDayKey(_ date: Date = Date(), calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    static func readKinds(on day: String, defaults: UserDefaults = .standard) -> Set<WhoopleNotificationFeed.Kind> {
        guard let stored = defaults.dictionary(forKey: storageKey) as? [String: String] else { return [] }
        var kinds = Set<WhoopleNotificationFeed.Kind>()
        for (raw, storedDay) in stored where storedDay == day {
            if let kind = WhoopleNotificationFeed.Kind(rawValue: raw) {
                kinds.insert(kind)
            }
        }
        return kinds
    }

    static func markRead(
        _ kinds: Set<WhoopleNotificationFeed.Kind>,
        on day: String,
        defaults: UserDefaults = .standard
    ) {
        guard !kinds.isEmpty else { return }
        var stored = defaults.dictionary(forKey: storageKey) as? [String: String] ?? [:]
        var changed = false
        for kind in kinds where stored[kind.rawValue] != day {
            stored[kind.rawValue] = day
            changed = true
        }
        guard changed else { return }
        defaults.set(stored, forKey: storageKey)
    }

    static func clear(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: storageKey)
    }
}

/// Publishes when a bell item is marked read so the Home badge refreshes behind the sheet.
@MainActor
final class WhoopleNotificationCenter: ObservableObject {
    static let shared = WhoopleNotificationCenter()

    @Published private(set) var revision = 0

    func readKinds(on day: String, defaults: UserDefaults = .standard) -> Set<WhoopleNotificationFeed.Kind> {
        WhoopleNotificationReads.readKinds(on: day, defaults: defaults)
    }

    func markRead(
        _ kinds: Set<WhoopleNotificationFeed.Kind>,
        on day: String,
        defaults: UserDefaults = .standard
    ) {
        let before = WhoopleNotificationReads.readKinds(on: day, defaults: defaults)
        WhoopleNotificationReads.markRead(kinds, on: day, defaults: defaults)
        if WhoopleNotificationReads.readKinds(on: day, defaults: defaults) != before {
            revision += 1
        }
    }
}
