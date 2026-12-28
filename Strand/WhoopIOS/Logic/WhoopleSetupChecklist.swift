import Foundation

/// Home "Get set up" checklist backed by real state; it disappears when everything is done.
enum WhoopleSetupChecklist {
    struct Item: Equatable, Identifiable { let id: String; let title: String; let detail: String; let done: Bool }

    static func items(hasDevice: Bool, nightsScored: Int, journalDays: Int, backupDone: Bool) -> [Item] {
        [
            .init(id: "device", title: "Connect a device", detail: "Pair your WHOOP or sync an Oura ring", done: hasDevice),
            .init(id: "baseline", title: "Build your baseline", detail: "3 nights of data unlock Recovery trends (\(min(nightsScored, 3))/3)", done: nightsScored >= 3),
            .init(id: "journal", title: "Log your first journal day", detail: "Needed for What Moves You", done: journalDays >= 1),
            .init(id: "backup", title: "Back up your data", detail: "Export a copy from Settings", done: backupDone),
        ]
    }

    static func shouldShow(_ items: [Item]) -> Bool { items.contains { !$0.done } }
}
