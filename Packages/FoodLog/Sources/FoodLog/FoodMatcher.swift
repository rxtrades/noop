import Foundation

/// Maps a free-text classifier label (e.g. Vision's "baked_potato", "broccoli", "salmon") to a table
/// entry. Exact alias/name match wins; otherwise the longest alias whose words all appear in the label.
/// Generic labels ("food", "dish", "plate") never match.
public struct FoodMatcher: Sendable {
    public let table: FoodTable
    private let index: [(alias: String, words: [String], entry: FoodEntry)]

    static let generic: Set<String> = [
        "food", "dish", "meal", "plate", "tableware", "cuisine", "dinner", "lunch", "breakfast",
        "produce", "ingredient", "vegetable", "fruit", "dessert", "snack", "recipe", "bowl", "table",
        "cutlery", "fork", "knife", "spoon", "kitchen", "restaurant", "platter", "utensil", "structure",
        "wood processed", "wood", "bean", "seafood", "meat", "citrus fruit", "baked goods", "grain", "indoor", "outdoor", "container", "liquid", "people", "adult", "material",
    ]

    public init(table: FoodTable) {
        self.table = table
        var idx: [(String, [String], FoodEntry)] = []
        for f in table.foods {
            for a in [f.name] + f.aliases {
                let n = Self.normalize(a)
                guard !n.isEmpty else { continue }
                idx.append((n, n.split(separator: " ").map(String.init), f))
            }
        }
        // Longer (more specific) aliases first so "sweet potato" beats "potato".
        index = idx.sorted { $0.0.count > $1.0.count }
    }

    /// Lowercase, underscores/hyphens/punctuation → spaces, collapse whitespace, singularize each word.
    public static func normalize(_ s: String) -> String {
        let lowered = s.lowercased()
        var chars = ""
        for ch in lowered {
            chars.append(ch.isLetter || ch.isNumber ? ch : " ")
        }
        return chars.split(separator: " ").map { singular(String($0)) }.joined(separator: " ")
    }

    static func singular(_ w: String) -> String {
        guard w.count > 3 else { return w }
        if w.hasSuffix("ies") { return String(w.dropLast(3)) + "y" }
        if w.hasSuffix("oes") { return String(w.dropLast(2)) }          // potatoes → potato
        if w.hasSuffix("ches") || w.hasSuffix("shes") { return String(w.dropLast(2)) }
        if w.hasSuffix("ss") || w.hasSuffix("us") { return w }
        if w.hasSuffix("s") { return String(w.dropLast()) }
        return w
    }

    public func match(label: String) -> FoodEntry? {
        let n = Self.normalize(label)
        guard !n.isEmpty, !Self.generic.contains(n) else { return nil }
        if let exact = index.first(where: { $0.alias == n }) { return exact.entry }
        let words = Set(n.split(separator: " ").map(String.init))
        return index.first(where: { cand in
            cand.words.allSatisfy { words.contains($0) } && !Self.generic.contains(cand.alias)
        })?.entry
    }
}
