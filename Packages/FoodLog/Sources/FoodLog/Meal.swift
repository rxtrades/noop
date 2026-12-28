import Foundation

/// A point in the photo, 0…1 from the top-left (UIKit convention).
public struct NormalizedPoint: Codable, Equatable, Hashable, Sendable {
    public var x: Double
    public var y: Double
    public init(x: Double, y: Double) { self.x = x; self.y = y }
}

/// A box in the photo, 0…1 from the top-left.
public struct NormalizedRect: Codable, Equatable, Hashable, Sendable {
    public var x: Double, y: Double, width: Double, height: Double
    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x; self.y = y; self.width = width; self.height = height
    }
    public var center: NormalizedPoint { .init(x: x + width / 2, y: y + height / 2) }
}

/// One food on a plate. Values are stored per 100 g so editing grams rescales everything.
public struct MealItem: Codable, Identifiable, Equatable, Hashable, Sendable {
    public var id: UUID
    public var foodId: String?
    public var name: String
    public var grams: Double
    public var per100g: Nutrients
    /// Recognizer confidence 0…1 (nil when added by hand).
    public var confidence: Double?
    /// Where the label pin sits on the photo (nil = not placed).
    public var pin: NormalizedPoint?

    public init(id: UUID = UUID(), foodId: String?, name: String, grams: Double, per100g: Nutrients,
                confidence: Double? = nil, pin: NormalizedPoint? = nil) {
        self.id = id; self.foodId = foodId; self.name = name; self.grams = max(0, grams)
        self.per100g = per100g; self.confidence = confidence; self.pin = pin
    }

    public init(entry: FoodEntry, grams: Double? = nil, confidence: Double? = nil, pin: NormalizedPoint? = nil) {
        self.init(foodId: entry.id, name: entry.name, grams: grams ?? entry.defaultPortionG,
                  per100g: entry.per100g, confidence: confidence, pin: pin)
    }

    /// A hand-entered item: the user typed the totals for the whole portion.
    public static func custom(name: String, grams: Double, totals: Nutrients) -> MealItem {
        let g = max(1, grams)
        return MealItem(foodId: nil, name: name, grams: g, per100g: totals.scaled(by: 100 / g))
    }

    public var nutrients: Nutrients { per100g.forGrams(grams) }
}

public enum MealType: String, Codable, CaseIterable, Sendable {
    case breakfast, lunch, dinner, snack

    /// From the local hour: 4–10 breakfast, 11–15 lunch, 16–21 dinner, otherwise snack.
    public static func from(date: Date, calendar: Calendar = .current) -> MealType {
        switch calendar.component(.hour, from: date) {
        case 4..<11: return .breakfast
        case 11..<16: return .lunch
        case 16..<22: return .dinner
        default: return .snack
        }
    }

    public var title: String {
        switch self {
        case .breakfast: return "Breakfast"
        case .lunch: return "Lunch"
        case .dinner: return "Dinner"
        case .snack: return "Snack"
        }
    }
}

public struct Meal: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var date: Date
    public var type: MealType
    public var items: [MealItem]
    /// File name of the saved photo inside the store's photo folder (nil = no photo).
    public var photoFileName: String?

    public init(id: UUID = UUID(), date: Date, type: MealType? = nil, items: [MealItem],
                photoFileName: String? = nil, calendar: Calendar = .current) {
        self.id = id; self.date = date
        self.type = type ?? MealType.from(date: date, calendar: calendar)
        self.items = items; self.photoFileName = photoFileName
    }

    public var totals: Nutrients { Nutrients.sum(items.map(\.nutrients)) }
    public var totalGrams: Double { items.reduce(0) { $0 + $1.grams } }

    /// Short title from the item names, e.g. "Salmon, potatoes, peas".
    public var title: String {
        guard let first = items.first else { return type.title }
        let rest = items.dropFirst().map { $0.name.lowercased() }
        return ([first.name] + rest).joined(separator: ", ")
    }

    /// True when the meal's total carbs exceed the per-meal threshold (grams). A threshold ≤ 0 is off.
    public func isOverCarbThreshold(_ threshold: Double) -> Bool {
        threshold > 0 && totals.carbs > threshold
    }
}
