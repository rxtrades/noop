import XCTest
@testable import FoodLog

final class NutritionMathTests: XCTestCase {
    let potato = Nutrients(carbs: 21.15, sugar: 1.18, fiber: 2.2, protein: 2.5, fat: 0.13, kcal: 93)

    func testScalesPerGram() {
        let n = potato.forGrams(180)
        XCTAssertEqual(n.carbs, 38.07, accuracy: 0.001)
        XCTAssertEqual(n.sugar, 2.124, accuracy: 0.001)
        XCTAssertEqual(n.fiber, 3.96, accuracy: 0.001)
        XCTAssertEqual(n.kcal, 167.4, accuracy: 0.001)
        XCTAssertEqual(potato.forGrams(0), .zero)
        XCTAssertEqual(potato.scaled(by: -1), .zero, "negative grams clamp to zero")
    }

    func testNetCarbsIsCarbsMinusFiberFlooredAtZero() {
        XCTAssertEqual(potato.netCarbs, 18.95, accuracy: 0.0001)
        XCTAssertEqual(Nutrients(carbs: 2, fiber: 5).netCarbs, 0)
    }

    func testMealTotalsSumItems() {
        let salmon = MealItem(foodId: "salmon", name: "Salmon", grams: 140,
                              per100g: Nutrients(protein: 22.1, fat: 12.35, kcal: 206))
        let pot = MealItem(foodId: "potato", name: "Potatoes", grams: 180, per100g: potato)
        let meal = Meal(date: Date(), items: [salmon, pot])
        XCTAssertEqual(meal.totals.carbs, 38.07, accuracy: 0.001)
        XCTAssertEqual(meal.totals.protein, 30.94 + 4.5, accuracy: 0.001)
        XCTAssertEqual(meal.totals.kcal, 288.4 + 167.4, accuracy: 0.001)
        XCTAssertEqual(meal.totalGrams, 320)
        XCTAssertEqual(meal.title, "Salmon, potatoes")
    }

    func testEditingGramsRescales() {
        var item = MealItem(foodId: "potato", name: "Potatoes", grams: 100, per100g: potato)
        item.grams = 50
        XCTAssertEqual(item.nutrients.carbs, 10.575, accuracy: 0.0001)
    }

    func testCustomItemRoundTripsTotals() {
        let item = MealItem.custom(name: "Grandma's stew", grams: 250,
                                   totals: Nutrients(carbs: 30, sugar: 6, fiber: 4, protein: 20, fat: 10, kcal: 300))
        XCTAssertEqual(item.nutrients.carbs, 30, accuracy: 0.0001)
        XCTAssertEqual(item.nutrients.kcal, 300, accuracy: 0.0001)
        XCTAssertNil(item.foodId)
    }

    func testCarbThresholdFlag() {
        let meal = Meal(date: Date(), items: [MealItem(foodId: nil, name: "Rice", grams: 200,
                                                       per100g: Nutrients(carbs: 28.17))])
        XCTAssertEqual(meal.totals.carbs, 56.34, accuracy: 0.001)
        XCTAssertTrue(meal.isOverCarbThreshold(45))
        XCTAssertFalse(meal.isOverCarbThreshold(60))
        XCTAssertFalse(meal.isOverCarbThreshold(56.34), "exactly at the threshold is not over")
        XCTAssertFalse(meal.isOverCarbThreshold(0), "threshold 0 means off")
    }

    func testMealTypeFromHour() {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "America/New_York")!
        func at(_ h: Int) -> Date { cal.date(from: DateComponents(year: 2026, month: 12, day: 5, hour: h))! }
        XCTAssertEqual(MealType.from(date: at(7), calendar: cal), .breakfast)
        XCTAssertEqual(MealType.from(date: at(12), calendar: cal), .lunch)
        XCTAssertEqual(MealType.from(date: at(20), calendar: cal), .dinner)
        XCTAssertEqual(MealType.from(date: at(23), calendar: cal), .snack)
        XCTAssertEqual(MealType.from(date: at(2), calendar: cal), .snack)
    }

    func testDayTotalsAndMetricKeys() {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "America/New_York")!
        let d1 = cal.date(from: DateComponents(year: 2026, month: 12, day: 5, hour: 8))!
        let d2 = cal.date(from: DateComponents(year: 2026, month: 12, day: 5, hour: 19))!
        let d3 = cal.date(from: DateComponents(year: 2026, month: 12, day: 6, hour: 9))!
        let item = MealItem(foodId: nil, name: "x", grams: 100, per100g: Nutrients(carbs: 10, sugar: 2, fiber: 1))
        let totals = FoodDay.totalsByDay([Meal(date: d1, items: [item]), Meal(date: d2, items: [item]),
                                          Meal(date: d3, items: [item])], calendar: cal)
        XCTAssertEqual(totals["2026-12-05"]?.carbs, 20)
        XCTAssertEqual(totals["2026-12-06"]?.sugar, 2)
        let keys = FoodDay.metricValues(totals["2026-12-05"]!).map(\.key)
        XCTAssertEqual(keys, ["carbs_g", "sugar_g", "fiber_g", "protein_g", "fat_g", "calories_in"])
        XCTAssertEqual(FoodDay.progress(150, target: 200), 0.75)
        XCTAssertNil(FoodDay.progress(150, target: 0))
    }

    func testMacroSplit() {
        let s = MacroSplit(Nutrients(carbs: 40, protein: 40, fat: 20))
        XCTAssertEqual(s.carbs, 0.4, accuracy: 1e-9); XCTAssertEqual(s.fat, 0.2, accuracy: 1e-9)
        XCTAssertEqual(MacroSplit(.zero).carbs, 0)
    }
}
