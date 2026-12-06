import Foundation

/// Macronutrients for a quantity of food. Carbs and sugar come first on purpose: the food log is built
/// for a diabetic wearer, so every surface leads with carbs, sugar and net carbs.
public struct Nutrients: Codable, Equatable, Hashable, Sendable {
    public var carbs: Double
    public var sugar: Double
    public var fiber: Double
    public var protein: Double
    public var fat: Double
    public var kcal: Double

    public init(carbs: Double = 0, sugar: Double = 0, fiber: Double = 0,
                protein: Double = 0, fat: Double = 0, kcal: Double = 0) {
        self.carbs = carbs; self.sugar = sugar; self.fiber = fiber
        self.protein = protein; self.fat = fat; self.kcal = kcal
    }

    public static let zero = Nutrients()

    /// Net carbs = total carbohydrate minus dietary fiber, floored at zero.
    public var netCarbs: Double { max(0, carbs - fiber) }

    /// Every field multiplied by `factor` (negative factors clamp to zero).
    public func scaled(by factor: Double) -> Nutrients {
        let f = max(0, factor)
        return Nutrients(carbs: carbs * f, sugar: sugar * f, fiber: fiber * f,
                         protein: protein * f, fat: fat * f, kcal: kcal * f)
    }

    /// Nutrients for `grams` of a food whose values are given per 100 g.
    public func forGrams(_ grams: Double) -> Nutrients { scaled(by: grams / 100) }

    public static func + (a: Nutrients, b: Nutrients) -> Nutrients {
        Nutrients(carbs: a.carbs + b.carbs, sugar: a.sugar + b.sugar, fiber: a.fiber + b.fiber,
                  protein: a.protein + b.protein, fat: a.fat + b.fat, kcal: a.kcal + b.kcal)
    }

    public static func sum<S: Sequence>(_ items: S) -> Nutrients where S.Element == Nutrients {
        items.reduce(.zero, +)
    }
}

/// Grams of carbs, protein and fat as fractions of their combined weight (for the macro bar).
public struct MacroSplit: Equatable, Sendable {
    public let carbs: Double
    public let protein: Double
    public let fat: Double

    public init(_ n: Nutrients) {
        let total = n.carbs + n.protein + n.fat
        guard total > 0 else { carbs = 0; protein = 0; fat = 0; return }
        carbs = n.carbs / total; protein = n.protein / total; fat = n.fat / total
    }
}
