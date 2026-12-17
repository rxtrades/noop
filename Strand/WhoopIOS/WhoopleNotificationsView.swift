#if os(iOS)
import SwiftUI
import StrandDesign

/// Live inputs for the Home bell. The screen and the badge both call this, then
/// `WhoopleNotificationFeed`, so the count and the rows are one list.
@MainActor
enum WhoopleNotificationInputs {
    static func make(center: WhoopleNotificationCenter, now: Date = Date()) -> WhoopleNotificationFeed.Inputs {
        let day = WhoopleNotificationReads.localDayKey(now)
        return WhoopleNotificationFeed.Inputs(
            seatedMinutes: WhoopleSeatedMinutes.current(now: now),
            thresholdMinutes: InactivityPrefs.loadConfig().thresholdMinutes,
            journalReminderOn: PuffinExperiment.journalReminderEnabled,
            smartAlarmOn: UserDefaults.standard.bool(forKey: "behavior.smartAlarmEnabled"),
            readKinds: center.readKinds(on: day)
        )
    }
}

/// Restyled notifications list. Rows are the unread items `WhoopleNotificationFeed` counts for the bell.
struct WhoopleNotificationsView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject private var notifications = WhoopleNotificationCenter.shared

    /// Kinds still on screen. The Home sheet marks these read on dismiss so the bell drops after you look.
    @Binding var visibleKinds: Set<WhoopleNotificationFeed.Kind>
    var onOpen: (WhoopleNotificationFeed.Kind) -> Void = { _ in }

    @State private var shown: [WhoopleNotificationFeed.Item] = []
    @State private var dayKey = ""

    var body: some View {
        WhoopleListPage(contextLine: "NOTIFICATIONS") {
            if shown.isEmpty {
                emptyState
            } else {
                ForEach(shown) { item in
                    Button {
                        open(item)
                    } label: {
                        WhoopleNotificationRow(item: item)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("WhoopleNotification.\(item.kind.rawValue)")
                }
            }
        }
        .accessibilityIdentifier("WhoopleNotifications")
        .onAppear { reload() }
        .onChange(of: notifications.revision) { _, _ in reload() }
    }

    /// Unread rows from the same feed as the bell.
    private func reload() {
        dayKey = WhoopleNotificationReads.localDayKey()
        shown = WhoopleNotificationFeed.unreadItems(
            from: WhoopleNotificationInputs.make(center: notifications)
        )
        let kinds = Set(shown.map(\.kind))
        if visibleKinds != kinds {
            visibleKinds = kinds
        }
    }

    private var emptyState: some View {
        WhoopleCreamCard {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: "bell")
                    .font(.system(size: 22, weight: .regular, design: .rounded))
                    .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                    .accessibilityHidden(true)
                Text("You're all caught up.")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                Text("Move breaks, journal reminders and wake backup land here when they are due.")
                    .font(.system(size: 14, weight: .regular, design: .rounded))
                    .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityIdentifier("WhoopleNotificationsEmpty")
    }

    private func open(_ item: WhoopleNotificationFeed.Item) {
        notifications.markRead([item.kind], on: dayKey)
        shown.removeAll { $0.kind == item.kind }
        visibleKinds = Set(shown.map(\.kind))
        onOpen(item.kind)
    }
}

/// Insight-row shape (cream card, icon circle, chevron) with SF Rounded type.
private struct WhoopleNotificationRow: View {
    @Environment(\.colorScheme) private var colorScheme
    let item: WhoopleNotificationFeed.Item

    var body: some View {
        WhoopleCreamCard {
            HStack(alignment: .center, spacing: 14) {
                Image(systemName: item.symbol)
                    .font(.system(size: 17, weight: .medium, design: .rounded))
                    .foregroundStyle(colorScheme == .dark ? Color.white.opacity(0.9) : WhoopleRestylePalette.ink.opacity(0.75))
                    .frame(width: 44, height: 44)
                    .background(
                        Circle().fill(
                            colorScheme == .dark ? Color.white.opacity(0.12) : Color.black.opacity(0.06)
                        )
                    )
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.title)
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                    Text(item.body)
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("\(item.title). \(item.body)")
    }
}

#endif
