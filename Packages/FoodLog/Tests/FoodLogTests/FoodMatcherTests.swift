import XCTest
@testable import FoodLog

final class FoodMatcherTests: XCTestCase {
    var table: FoodTable!
    var matcher: FoodMatcher!

    override func setUpWithError() throws {
        table = try FoodTable.bundled()
        matcher = FoodMatcher(table: table)
    }

    func testBundledTableIsSaneAndSourced() {
        XCTAssertGreaterThanOrEqual(table.foods.count, 100)
        XCTAssertTrue(table.source.contains("USDA FoodData Central"))
        XCTAssertEqual(Set(table.foods.map(\.id)).count, table.foods.count, "ids are unique")
        for f in table.foods {
            XCTAssertGreaterThan(f.defaultPortionG, 0, f.id)
            XCTAssertNotNil(f.fdcId, f.id)
            XCTAssertLessThanOrEqual(f.per100g.sugar, f.per100g.carbs + 0.5, "\(f.id): sugar ≤ carbs")
            XCTAssertLessThanOrEqual(f.per100g.carbs + f.per100g.protein + f.per100g.fat, 101, f.id)
        }
        let salmon = table.entry(id: "salmon")
        XCTAssertEqual(salmon?.per100g.carbs, 0)
        XCTAssertEqual(table.entry(id: "white_rice")!.per100g.carbs, 28.17, accuracy: 0.01)
    }

    func testExactAndVisionStyleLabels() {
        XCTAssertEqual(matcher.match(label: "salmon")?.id, "salmon")
        XCTAssertEqual(matcher.match(label: "Broccoli")?.id, "broccoli")
        XCTAssertEqual(matcher.match(label: "baked_potato")?.id, "potato_baked")
        XCTAssertEqual(matcher.match(label: "french_fries")?.id, "french_fries")
        XCTAssertEqual(matcher.match(label: "potatoes")?.id, "potato_baked", "plural → singular")
        XCTAssertEqual(matcher.match(label: "strawberries")?.id, "strawberries")
        XCTAssertEqual(matcher.match(label: "green peas")?.id, "peas")
    }

    func testSpecificBeatsGeneral() {
        XCTAssertEqual(matcher.match(label: "sweet_potato")?.id, "sweet_potato")
        XCTAssertEqual(matcher.match(label: "brown rice")?.id, "brown_rice")
        XCTAssertEqual(matcher.match(label: "mashed potatoes")?.id, "mashed_potato")
    }

    func testGenericAndUnknownLabelsDoNotMatch() {
        XCTAssertNil(matcher.match(label: "food"))
        XCTAssertNil(matcher.match(label: "tableware"))
        XCTAssertNil(matcher.match(label: "plate"))
        XCTAssertNil(matcher.match(label: "structure"))
        XCTAssertNil(matcher.match(label: ""))
        XCTAssertNil(matcher.match(label: "bean"), "Vision's parent label must not become black beans")
        XCTAssertNil(matcher.match(label: "vegetable"))
        XCTAssertNil(matcher.match(label: "utensil"))
    }

    func testSearch() {
        let hits = table.search("pot")
        XCTAssertFalse(hits.isEmpty)
        XCTAssertTrue(hits.prefix(3).contains { $0.id == "potato_baked" })
        XCTAssertTrue(table.search("zzzz").isEmpty)
        XCTAssertEqual(table.search("").count, 40)
    }

    func testDraftBuilderMapsMergesAndPins() {
        let builder = MealDraftBuilder(matcher: matcher)
        let region = NormalizedRect(x: 0.2, y: 0.3, width: 0.2, height: 0.4)
        let draft = builder.draft(from: [
            RecognizedFood(label: "salmon", confidence: 0.9, region: nil),
            RecognizedFood(label: "salmon", confidence: 0.6, region: region),
            RecognizedFood(label: "baked_potato", confidence: 0.5),
            RecognizedFood(label: "food", confidence: 0.99),
            RecognizedFood(label: "peas", confidence: 0.05),            // below threshold
            RecognizedFood(label: "spaceship", confidence: 0.7),         // unknown
        ])
        XCTAssertEqual(draft.items.map(\.foodId), ["salmon", "potato_baked"])
        XCTAssertEqual(draft.items[0].confidence, 0.9)
        XCTAssertEqual(draft.items[0].pin, region.center, "borrowed the weaker hit's location")
        XCTAssertEqual(draft.items[1].grams, 180, "default portion applied")
        XCTAssertNotNil(draft.items[1].pin)
        XCTAssertEqual(draft.unmatchedLabels, ["spaceship"])
    }

    func testDraftBuilderEmptyInputStillWorks() {
        let draft = MealDraftBuilder(matcher: matcher).draft(from: [])
        XCTAssertTrue(draft.items.isEmpty)
        XCTAssertTrue(draft.unmatchedLabels.isEmpty)
    }
}
