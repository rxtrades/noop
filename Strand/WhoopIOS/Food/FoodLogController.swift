#if os(iOS)
import Foundation
import SwiftUI
import FoodLog

/// User-tunable food-log settings. Stored in UserDefaults so views can bind with @AppStorage.
enum FoodSettingsKeys {
    /// Optional daily carb target in grams. 0 = off (no bar target shown).
    static let dailyCarbTarget = "whoople.food.dailyCarbTarget"
    /// A single meal over this many grams of carbs gets an amber flag. 0 = off.
    static let mealCarbThreshold = "whoople.food.mealCarbThreshold"
    static let mealCarbThresholdDefault: Double = 45
    /// Write logged meals to Apple Health. OFF by default; permission is requested only when turned on.
    static let healthWriteback = "whoople.food.healthWriteback"
}

/// App-side owner of the photo food log: the meal store, the recognizer and the hand-off to
/// metricSeries (Insights) and, when the user opts in, Apple Health. All food math lives in the
/// FoodLog package; this type only sequences I/O.
@MainActor
final class FoodLogController: ObservableObject {
    static let shared = FoodLogController()

    @Published private(set) var meals: [Meal] = []   // newest first
    let table: FoodTable
    let store: MealStore
    /// Swappable: any `FoodRecognizer` (e.g. a future cloud one) can replace the on-device default.
    var recognizer: any FoodRecognizer
    private let healthWriter = FoodHealthWriter()

    init(store: MealStore? = nil, recognizer: (any FoodRecognizer)? = nil) {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("FoodLog", isDirectory: true)
        self.store = store ?? MealStore(directory: dir)
        self.recognizer = recognizer ?? VisionFoodRecognizer()
        self.table = (try? FoodTable.bundled()) ?? FoodTable(foods: [])
        #if DEBUG
        FoodDemo.seed(store: self.store, table: self.table)
        #endif
        reload()
    }

    var matcher: FoodMatcher { FoodMatcher(table: table) }

    func reload() { meals = (try? store.all()) ?? [] }

    func meals(on date: Date) -> [Meal] {
        let cal = Calendar.current
        return meals.filter { cal.isDate($0.date, inSameDayAs: date) }.sorted { $0.date < $1.date }
    }

    func totals(on date: Date) -> Nutrients { Nutrients.sum(meals(on: date).map(\.totals)) }

    func photoURL(for meal: Meal) -> URL? { store.photoURL(for: meal) }

    /// Run recognition and turn the raw labels into an editable draft. Never throws to the UI: an
    /// undecodable image or a recognizer failure just yields an empty draft (the user adds items by hand).
    func draft(for imageData: Data) async -> MealDraftBuilder.Draft {
        let recognizer = self.recognizer
        let raw = await Self.withTimeout(seconds: 20) {
            (try? await recognizer.recognize(imageData: imageData)) ?? []
        } ?? []
        return MealDraftBuilder(matcher: matcher).draft(from: raw)
    }

    /// Returns the operation's result, or nil if it takes longer than `seconds` (the scan sheet then
    /// offers manual entry instead of spinning forever). The slow operation is left to finish detached.
    nonisolated static func withTimeout<T: Sendable>(seconds: Double, _ op: @escaping @Sendable () async -> T) async -> T? {
        let once = FoodOnce()
        return await withCheckedContinuation { (cont: CheckedContinuation<T?, Never>) in
            Task.detached { let v = await op(); if once.claim() { cont.resume(returning: v) } }
            Task.detached {
                try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
                if once.claim() { cont.resume(returning: nil) }
            }
        }
    }

    /// Persist a meal (+ its photo), refresh the day's totals in metricSeries, and mirror to Apple
    /// Health only if the user turned that on.
    @discardableResult
    func log(_ meal: Meal, photoJPEG: Data?, repo: Repository?) async -> Meal? {
        guard let saved = try? store.save(meal, photoJPEG: photoJPEG) else { return nil }
        reload()
        await publish(day: saved.date, repo: repo)
        if UserDefaults.standard.bool(forKey: FoodSettingsKeys.healthWriteback) {
            await healthWriter.write(saved)
        }
        return saved
    }

    /// Save edits to an already-logged meal (photo kept). Re-publishes the day and, if write-back is on,
    /// replaces the meal's Health samples.
    func update(_ meal: Meal, repo: Repository?) async {
        guard (try? store.save(meal)) != nil else { return }
        reload()
        await publish(day: meal.date, repo: repo)
        if UserDefaults.standard.bool(forKey: FoodSettingsKeys.healthWriteback) {
            await healthWriter.delete(mealID: meal.id)
            await healthWriter.write(meal)
        }
    }

    func delete(_ meal: Meal, repo: Repository?) async {
        _ = try? store.delete(id: meal.id)
        reload()
        await publish(day: meal.date, repo: repo)
        if UserDefaults.standard.bool(forKey: FoodSettingsKeys.healthWriteback) {
            await healthWriter.delete(mealID: meal.id)
        }
    }

    /// Re-derive one local day's totals from the store and write them under the "noop-food" source.
    func publish(day: Date, repo: Repository?) async {
        guard let repo else { return }
        let dayMeals = meals(on: day)
        let values: [String: Double]
        if dayMeals.isEmpty {
            values = [:]
        } else {
            let t = Nutrients.sum(dayMeals.map(\.totals))
            values = Dictionary(uniqueKeysWithValues: FoodDay.metricValues(t).map { ($0.key, $0.value) })
        }
        await repo.publishFoodLogDay(day: FoodDay.dayKey(day), values: values)
    }

    /// Called when the Apple Health toggle flips ON: asks for write permission right then, never earlier.
    func requestHealthWriteAccess() async -> Bool { await healthWriter.requestAuthorization() }
}

/// First-caller-wins latch for `withTimeout`.
private final class FoodOnce: @unchecked Sendable {
    private let lock = NSLock()
    private var done = false
    func claim() -> Bool { lock.lock(); defer { lock.unlock() }; if done { return false }; done = true; return true }
}

// MARK: - Settings helpers

extension UserDefaults {
    var foodMealCarbThreshold: Double {
        object(forKey: FoodSettingsKeys.mealCarbThreshold) == nil
            ? FoodSettingsKeys.mealCarbThresholdDefault
            : double(forKey: FoodSettingsKeys.mealCarbThreshold)
    }
    var foodDailyCarbTarget: Double { double(forKey: FoodSettingsKeys.dailyCarbTarget) }
}

/// Downscaled JPEG for storage (meal photos don't need full sensor resolution).
enum FoodPhotoEncoder {
    static func jpeg(from image: UIImage, maxSide: CGFloat = 1600, quality: CGFloat = 0.82) -> Data? {
        let size = image.size
        let scale = min(1, maxSide / max(size.width, size.height, 1))
        let target = CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let img = UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        return img.jpegData(compressionQuality: quality)
    }
}
#endif
