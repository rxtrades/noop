import Foundation

/// One thing a recognizer saw: a raw label, its confidence, and (optionally) where it is.
public struct RecognizedFood: Equatable, Sendable {
    public let label: String
    public let confidence: Double
    public let region: NormalizedRect?
    public init(label: String, confidence: Double, region: NormalizedRect? = nil) {
        self.label = label; self.confidence = confidence; self.region = region
    }
}

/// The seam between a photo and food labels. The shipped implementation is on-device Apple Vision
/// (`VisionFoodRecognizer`); a cloud recognizer can conform later without touching the UI or store.
public protocol FoodRecognizer: Sendable {
    func recognize(imageData: Data) async throws -> [RecognizedFood]
}

/// Turns raw recognizer output into editable meal items: maps labels to table foods, drops generic or
/// unknown labels and low-confidence noise, merges duplicates (keeping the most confident), applies the
/// food's default portion, and places a label pin (the region's centre, or a spread around the plate).
public struct MealDraftBuilder: Sendable {
    public let matcher: FoodMatcher
    public let minConfidence: Double
    public let maxItems: Int

    public init(matcher: FoodMatcher, minConfidence: Double = 0.1, maxItems: Int = 4) {
        self.matcher = matcher; self.minConfidence = minConfidence; self.maxItems = maxItems
    }

    public struct Draft: Equatable, Sendable {
        public var items: [MealItem]
        /// Labels the recognizer was fairly sure about that the table has no entry for.
        public var unmatchedLabels: [String]
    }

    /// Fallback pin spots, clockwise around the plate centre.
    static let spread: [NormalizedPoint] = [
        .init(x: 0.34, y: 0.52), .init(x: 0.64, y: 0.36), .init(x: 0.66, y: 0.64),
        .init(x: 0.40, y: 0.30), .init(x: 0.46, y: 0.70),
    ]

    public func draft(from recognized: [RecognizedFood]) -> Draft {
        var best: [String: (RecognizedFood, FoodEntry)] = [:]
        var order: [String] = []
        var unmatched: [String] = []
        for r in recognized.sorted(by: { $0.confidence > $1.confidence }) where r.confidence >= minConfidence {
            guard let entry = matcher.match(label: r.label) else {
                let n = FoodMatcher.normalize(r.label)
                if r.confidence >= 0.3, !FoodMatcher.generic.contains(n), !unmatched.contains(n) { unmatched.append(n) }
                continue
            }
            if let existing = best[entry.id] {
                // Keep the most confident label, but borrow a location if only the weaker hit had one.
                if existing.0.region == nil, let region = r.region {
                    best[entry.id] = (RecognizedFood(label: existing.0.label, confidence: existing.0.confidence,
                                                     region: region), entry)
                }
            } else {
                order.append(entry.id); best[entry.id] = (r, entry)
            }
        }
        var items: [MealItem] = []
        for (i, id) in order.prefix(maxItems).enumerated() {
            guard let (r, entry) = best[id] else { continue }
            let pin = r.region?.center ?? Self.spread[i % Self.spread.count]
            items.append(MealItem(entry: entry, confidence: r.confidence, pin: pin))
        }
        return Draft(items: items, unmatchedLabels: unmatched)
    }
}
