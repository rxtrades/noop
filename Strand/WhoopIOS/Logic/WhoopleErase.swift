import Foundation

/// "Erase local data" (replaces the meaningless Logout — there is no account). Wipes recordings and
/// derived rows for every source; device pairings, settings and the Coach key stay.
enum WhoopleErase {
    /// Sources written outside the device registry (imports, Apple Health, Oura API, Whoop CSV).
    static let importedSourceIds = ["my-whoop", "my-whoop-noop", "oura-api", "oura-import",
                                    "fitbit-import", "garmin-import", "xiaomi-band"]

    static func dataIds(registryIds: [String], appleId: String) -> [String] {
        Array(Set(registryIds + importedSourceIds + [appleId]).subtracting([""])).sorted()
    }

    static let confirmationMessage =
        "This permanently deletes every recording, score, workout and journal entry stored on this iPhone. " +
        "Your paired devices, settings and Coach key are kept. It cannot be undone."
}
