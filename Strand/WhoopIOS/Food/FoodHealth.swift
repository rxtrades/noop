#if os(iOS)
import Foundation
import HealthKit
import FoodLog

/// Optional Apple Health write-back for logged meals. OFF by default. Authorization is requested only
/// when the user turns the setting on (never at launch), and only for the dietary types written here.
/// Uses its own HKHealthStore so the app's existing HealthKit read flow is untouched.
actor FoodHealthWriter {
    private let store = HKHealthStore()
    static let metadataMealID = "NOOPFoodLogMealID"

    private static let quantityTypes: [(HKQuantityTypeIdentifier, KeyPath<Nutrients, Double>, HKUnit)] = [
        (.dietaryCarbohydrates, \.carbs, .gram()),
        (.dietarySugar, \.sugar, .gram()),
        (.dietaryFiber, \.fiber, .gram()),
        (.dietaryProtein, \.protein, .gram()),
        (.dietaryFatTotal, \.fat, .gram()),
        (.dietaryEnergyConsumed, \.kcal, .kilocalorie()),
    ]

    private var shareTypes: Set<HKSampleType> {
        var s = Set<HKSampleType>(Self.quantityTypes.compactMap { HKQuantityType.quantityType(forIdentifier: $0.0) })
        if let food = HKCorrelationType.correlationType(forIdentifier: .food) { s.insert(food) }
        return s
    }

    func requestAuthorization() async -> Bool {
        guard HKHealthStore.isHealthDataAvailable() else { return false }
        do {
            try await store.requestAuthorization(toShare: shareTypes, read: [])
            return true
        } catch {
            return false
        }
    }

    /// One HKCorrelation(.food) per meal, holding the per-nutrient samples, tagged with the meal id so a
    /// later delete can find it. Zero-valued nutrients are skipped.
    func write(_ meal: Meal) async {
        guard HKHealthStore.isHealthDataAvailable(),
              let foodType = HKCorrelationType.correlationType(forIdentifier: .food) else { return }
        let meta: [String: Any] = [Self.metadataMealID: meal.id.uuidString, HKMetadataKeyFoodType: meal.title]
        let totals = meal.totals
        var samples = Set<HKSample>()
        for (id, kp, unit) in Self.quantityTypes {
            let v = totals[keyPath: kp]
            guard v > 0, let type = HKQuantityType.quantityType(forIdentifier: id),
                  store.authorizationStatus(for: type) == .sharingAuthorized else { continue }
            samples.insert(HKQuantitySample(type: type, quantity: HKQuantity(unit: unit, doubleValue: v),
                                            start: meal.date, end: meal.date, metadata: meta))
        }
        guard !samples.isEmpty else { return }
        let correlation = HKCorrelation(type: foodType, start: meal.date, end: meal.date, objects: samples, metadata: meta)
        try? await store.save(correlation)
    }

    func delete(mealID: UUID) async {
        guard HKHealthStore.isHealthDataAvailable(),
              let foodType = HKCorrelationType.correlationType(forIdentifier: .food),
              store.authorizationStatus(for: foodType) == .sharingAuthorized else { return }
        let predicate = HKQuery.predicateForObjects(withMetadataKey: Self.metadataMealID, allowedValues: [mealID.uuidString])
        for (id, _, _) in Self.quantityTypes {
            if let t = HKQuantityType.quantityType(forIdentifier: id) {
                _ = try? await store.deleteObjects(of: t, predicate: predicate)
            }
        }
        _ = try? await store.deleteObjects(of: foodType, predicate: predicate)
    }
}

/// Blood glucose around a meal, read from Apple Health. The read permission is requested lazily, only
/// when the meal detail would show the chart. Returns only real samples; callers hide the chart when
/// there are too few. Never synthesizes data.
actor GlucoseAfterMealReader {
    struct Point: Identifiable, Sendable { let date: Date; let mgdl: Double; var id: Date { date } }
    private let store = HKHealthStore()
    static let window: (before: TimeInterval, after: TimeInterval) = (30 * 60, 3 * 3600)
    static let minimumSamples = 3

    func points(around mealDate: Date) async -> [Point] {
        guard HKHealthStore.isHealthDataAvailable(),
              let type = HKQuantityType.quantityType(forIdentifier: .bloodGlucose) else { return [] }
        do { try await store.requestAuthorization(toShare: [], read: [type]) } catch { return [] }
        let start = mealDate.addingTimeInterval(-Self.window.before)
        let end = mealDate.addingTimeInterval(Self.window.after)
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end)
        let descriptor = HKSampleQueryDescriptor(predicates: [.quantitySample(type: type, predicate: predicate)],
                                                 sortDescriptors: [SortDescriptor(\.startDate)])
        let mgdl = HKUnit.gramUnit(with: .milli).unitDivided(by: .literUnit(with: .deci))
        guard let samples = try? await descriptor.result(for: store) else { return [] }
        let pts = samples.map { Point(date: $0.startDate, mgdl: $0.quantity.doubleValue(for: mgdl)) }
        return pts.count >= Self.minimumSamples ? pts : []
    }

    /// Most recent blood-glucose sample from the last 18 hours, in mg/dL. Nil when Health has none.
    func latestMgdl() async -> Double? {
        guard HKHealthStore.isHealthDataAvailable(),
              let type = HKQuantityType.quantityType(forIdentifier: .bloodGlucose) else { return nil }
        do { try await store.requestAuthorization(toShare: [], read: [type]) } catch { return nil }
        let start = Date().addingTimeInterval(-18 * 3600)
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date())
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: type, predicate: predicate)],
            sortDescriptors: [SortDescriptor(\.startDate, order: .reverse)]
        )
        let mgdl = HKUnit.gramUnit(with: .milli).unitDivided(by: .literUnit(with: .deci))
        guard let sample = try? await descriptor.result(for: store).first else { return nil }
        return sample.quantity.doubleValue(for: mgdl)
    }
}
#endif
