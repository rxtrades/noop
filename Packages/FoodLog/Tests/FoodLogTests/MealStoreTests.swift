import XCTest
@testable import FoodLog

final class MealStoreTests: XCTestCase {
    var dir: URL!

    override func setUp() {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("foodlog-\(UUID().uuidString)")
    }
    override func tearDown() { try? FileManager.default.removeItem(at: dir) }

    func item(_ c: Double) -> MealItem { MealItem(foodId: nil, name: "x", grams: 100, per100g: Nutrients(carbs: c, sugar: c / 4)) }

    func testEmptyStore() throws {
        XCTAssertEqual(try MealStore(directory: dir).all(), [])
    }

    func testSavePersistsAcrossInstancesWithPhoto() throws {
        let store = MealStore(directory: dir)
        let jpeg = Data([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3])
        let saved = try store.save(Meal(date: Date(), items: [item(30)]), photoJPEG: jpeg)
        XCTAssertNotNil(saved.photoFileName)
        let reopened = MealStore(directory: dir)
        let all = try reopened.all()
        XCTAssertEqual(all.count, 1)
        XCTAssertEqual(all[0].items[0].per100g.sugar, 7.5)
        XCTAssertEqual(try Data(contentsOf: reopened.photoURL(for: all[0])!), jpeg)
    }

    func testSaveReplacesById() throws {
        let store = MealStore(directory: dir)
        var meal = try store.save(Meal(date: Date(), items: [item(10)]))
        meal.items.append(item(20))
        try store.save(meal)
        let all = try MealStore(directory: dir).all()
        XCTAssertEqual(all.count, 1)
        XCTAssertEqual(all[0].totals.carbs, 30)
    }

    func testDeleteRemovesMealAndPhoto() throws {
        let store = MealStore(directory: dir)
        let m = try store.save(Meal(date: Date(), items: [item(10)]), photoJPEG: Data([1, 2]))
        let url = store.photoURL(for: m)!
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        XCTAssertEqual(try store.delete(id: m.id)?.id, m.id)
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
        XCTAssertEqual(try MealStore(directory: dir).all(), [])
        XCTAssertNil(try store.delete(id: m.id))
    }

    func testMealsOnDayOldestFirstAndRecentNewestFirst() throws {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "America/New_York")!
        func at(_ d: Int, _ h: Int) -> Date { cal.date(from: DateComponents(year: 2026, month: 12, day: d, hour: h))! }
        let store = MealStore(directory: dir)
        try store.save(Meal(date: at(5, 19), items: [item(1)], calendar: cal))
        try store.save(Meal(date: at(5, 8), items: [item(2)], calendar: cal))
        try store.save(Meal(date: at(4, 12), items: [item(3)], calendar: cal))
        let day = try store.meals(on: at(5, 12), calendar: cal)
        XCTAssertEqual(day.map(\.type), [.breakfast, .dinner])
        XCTAssertEqual(try store.recent(limit: 2).map { $0.totals.carbs }, [1, 2])
    }
}
