#if os(iOS)
import SwiftUI
import StrandDesign
import WhoopStore

/// Restyled notifications inbox for move reminders, journal nudges and wake backup.
struct WhoopleNotificationsView: View {
    @Environment(\.colorScheme) private var colorScheme

    @AppStorage(PuffinExperiment.journalReminderKey) private var journalReminderOn = true
    @AppStorage("behavior.smartAlarmEnabled") private var smartAlarmOn = false
    @State private var items: [Item] = []

    struct Item: Identifiable {
        let id = UUID()
        let title: String
        let body: String
        let symbol: String
    }

    static func badgeCount() -> Int {
        var n = 0
        if WhoopleSeatedMinutes.current() >= InactivityPrefs.loadConfig().thresholdMinutes { n += 1 }
        if PuffinExperiment.journalReminderEnabled { n += 1 }
        if UserDefaults.standard.bool(forKey: "behavior.smartAlarmEnabled") { n += 1 }
        return n
    }

    var body: some View {
        WhoopleListPage(contextLine: "NOTIFICATIONS") {
            if items.isEmpty {
                WhoopleCreamCard {
                    Text("No alerts right now. Reminders for move breaks, journal and wake backup show here when they are due.")
                        .font(WhoopType.body(14))
                        .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                }
            } else {
                ForEach(items) { item in
                    WhoopleCreamCard {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: item.symbol)
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(WhoopleRestylePalette.accentCyan)
                                .frame(width: 28)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.title)
                                    .font(WhoopType.cardTitle(16))
                                    .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                                Text(item.body)
                                    .font(WhoopType.body(14))
                                    .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                            }
                        }
                    }
                }
            }
        }
        .onAppear { refresh() }
    }

    private func refresh() {
        var list: [Item] = []
        let seated = WhoopleSeatedMinutes.current()
        let threshold = InactivityPrefs.loadConfig().thresholdMinutes
        if seated >= threshold {
            list.append(Item(
                title: "Move break",
                body: "You have been seated for \(seated) min. A short walk resets the clock.",
                symbol: "figure.walk"
            ))
        }
        if journalReminderOn {
            list.append(Item(
                title: "Journal",
                body: "Log how you feel today to sharpen recovery coaching.",
                symbol: "book"
            ))
        }
        if smartAlarmOn {
            list.append(Item(
                title: "Wake backup",
                body: "A phone notification is scheduled as backup for your strap alarm.",
                symbol: "alarm"
            ))
        }
        items = list
    }
}

#endif