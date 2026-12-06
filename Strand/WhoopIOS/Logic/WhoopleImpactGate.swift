import Foundation
import WhoopStore

/// "What Moves You": a behaviour's effect only unlocks after at least 5 "yes" and 5 "no" days —
/// below that a with/without comparison is noise and we say so instead of showing a number.
enum WhoopleImpactGate {
    static let needPerSide = 5

    static func isUnlocked(yes: Int, no: Int) -> Bool { yes >= needPerSide && no >= needPerSide }

    /// 0…1 progress toward unlocking: (min(yes,5)+min(no,5)) / 10.
    static func progress(yes: Int, no: Int) -> Double {
        Double(min(yes, needPerSide) + min(no, needPerSide)) / Double(needPerSide * 2)
    }

    struct Tally: Equatable { let question: String; let yes: Int; let no: Int
        var unlocked: Bool { WhoopleImpactGate.isUnlocked(yes: yes, no: no) }
        var progress: Double { WhoopleImpactGate.progress(yes: yes, no: no) }
    }

    /// Per-question yes/no day counts. Free-text note rows (`question == "Notes"`) aren't behaviours.
    static func tally(_ entries: [JournalEntry]) -> [Tally] {
        var yes: [String: Set<String>] = [:], no: [String: Set<String>] = [:]
        for e in entries where e.question != "Notes" {
            if e.answeredYes { yes[e.question, default: []].insert(e.day) }
            else { no[e.question, default: []].insert(e.day) }
        }
        let names = Set(yes.keys).union(no.keys)
        return names.map { Tally(question: $0, yes: yes[$0]?.count ?? 0, no: no[$0]?.count ?? 0) }
            .sorted { ($0.yes + $0.no, $1.question) > ($1.yes + $1.no, $0.question) }
    }
}
