#if os(iOS) && DEBUG
import SwiftUI
import FoodLog

/// DEBUG-only harness for Simulator screenshots (`-WhoopleFoodDemo YES`). Seeds a sample day from a
/// photo placed at Documents/WhoopleFoodDemo/meal.jpg (copied in by the screenshot script; no photo is
/// bundled). Compiled out of Release builds entirely.
enum FoodDemo {
    static var isActive: Bool { UserDefaults.standard.bool(forKey: "WhoopleFoodDemo") }
    static let dinnerID = UUID(uuidString: "F00D0000-0000-4000-8000-000000000001")!
    static let breakfastID = UUID(uuidString: "F00D0000-0000-4000-8000-000000000002")!
    static let lunchID = UUID(uuidString: "F00D0000-0000-4000-8000-000000000003")!

    static var folder: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("WhoopleFoodDemo", isDirectory: true)
    }
    static var photoData: Data? { try? Data(contentsOf: folder.appendingPathComponent("meal.jpg")) }

    /// Copies the bundled placeholder into Documents when the screenshot harness has not dropped a photo.
    static func ensureMealPhoto() {
        let dest = folder.appendingPathComponent("meal.jpg")
        guard !FileManager.default.fileExists(atPath: dest.path) else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if let bundled = Bundle.main.url(forResource: "WhoopleMealPlaceholder", withExtension: "jpg"),
           let data = try? Data(contentsOf: bundled) {
            try? data.write(to: dest)
        }
    }

    static func seed(store: MealStore, table: FoodTable) {
        ensureMealPhoto()
        guard isActive, ((try? store.all()) ?? []).first(where: { $0.id == dinnerID }) == nil else { return }
        let cal = Calendar.current
        let now = Date()
        func today(_ h: Int, _ m: Int) -> Date { cal.date(bySettingHour: h, minute: m, second: 0, of: now)! }
        func item(_ id: String, _ g: Double, _ x: Double? = nil, _ y: Double? = nil) -> MealItem? {
            table.entry(id: id).map { MealItem(entry: $0, grams: g, pin: x.map { NormalizedPoint(x: $0, y: y ?? 0.5) }) }
        }
        let dinner = Meal(id: dinnerID, date: min(now, today(19, 10)), type: .dinner,
                          items: [item("salmon", 140, 0.36, 0.45), item("potato_baked", 180, 0.64, 0.66),
                                  item("peas", 80, 0.66, 0.30)].compactMap { $0 })
        let breakfast = Meal(id: breakfastID, date: today(8, 5), type: .breakfast,
                             items: [item("oatmeal", 40), item("blueberries", 75), item("coffee", 240)].compactMap { $0 })
        let lunch = Meal(id: lunchID, date: cal.date(byAdding: .day, value: -1, to: today(12, 40))!, type: .lunch,
                         items: [item("chicken_breast", 120), item("white_rice", 150), item("broccoli", 80)].compactMap { $0 })
        _ = try? store.save(lunch, photoJPEG: photoData)
        _ = try? store.save(breakfast)
        _ = try? store.save(dinner, photoJPEG: photoData)
    }

    /// Capture-result demo: real Vision on the sample photo; if Vision returns nothing in the Simulator,
    /// replay the labels real Vision produced for this photo on macOS. Which one ran is written to
    /// Documents/WhoopleFoodDemo/recognizer.txt.
    static func captureScreen() -> AnyView {
        guard let data = photoData, let image = UIImage(data: data) else {
            return AnyView(Text("Put meal.jpg in Documents/WhoopleFoodDemo").foregroundStyle(.white))
        }
        return AnyView(FoodScanView(image: image, jpeg: data, makeDraft: { jpeg in
            let ctl = await FoodLogController.shared
            var draft = await ctl.draft(for: jpeg)
            var used = "vision"
            if draft.items.isEmpty {
                used = "fixture (macOS Vision replay)"
                let replay = [RecognizedFood(label: "pea", confidence: 0.52, region: .init(x: 0.38, y: 0.02, width: 0.56, height: 0.53)),
                              RecognizedFood(label: "asparagus", confidence: 0.18, region: .init(x: 0.0, y: 0.38, width: 0.56, height: 0.53)),
                              RecognizedFood(label: "salmon", confidence: 0.16, region: .init(x: 0.19, y: 0.20, width: 0.56, height: 0.53))]
                draft = await MealDraftBuilder(matcher: ctl.matcher).draft(from: replay)
            }
            let desc = "\(used): " + draft.items.map { "\($0.name) \(Int($0.grams))g" }.joined(separator: ", ")
            try? desc.write(to: folder.appendingPathComponent("recognizer.txt"), atomically: true, encoding: .utf8)
            return draft
        }, onClose: {}, onLogged: { _ in }))
    }
}
#endif
