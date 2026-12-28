import Foundation

/// On-device meal store: `meals.json` plus a `photos/` folder, under one directory (the app passes its
/// Application Support folder). Nothing leaves the device. Thread-safe; every write is atomic.
public final class MealStore: @unchecked Sendable {
    public let directory: URL
    private let lock = NSLock()
    private var cache: [Meal]?

    public init(directory: URL) {
        self.directory = directory
    }

    public var photosDirectory: URL { directory.appendingPathComponent("photos", isDirectory: true) }
    private var mealsURL: URL { directory.appendingPathComponent("meals.json") }

    private static let encoder: JSONEncoder = {
        let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601; e.outputFormatting = [.sortedKeys]; return e
    }()
    private static let decoder: JSONDecoder = {
        let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601; return d
    }()

    /// All meals, newest first.
    public func all() throws -> [Meal] {
        lock.lock(); defer { lock.unlock() }
        return try loadLocked()
    }

    private func loadLocked() throws -> [Meal] {
        if let cache { return cache }
        guard FileManager.default.fileExists(atPath: mealsURL.path) else { cache = []; return [] }
        let meals = try Self.decoder.decode([Meal].self, from: Data(contentsOf: mealsURL))
        let sorted = meals.sorted { $0.date > $1.date }
        cache = sorted
        return sorted
    }

    private func writeLocked(_ meals: [Meal]) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let sorted = meals.sorted { $0.date > $1.date }
        try Self.encoder.encode(sorted).write(to: mealsURL, options: [.atomic])
        cache = sorted
    }

    /// Insert or replace a meal (matched by id). When `photoJPEG` is given it is written to the photo
    /// folder and the meal's `photoFileName` is set; any previous photo for that meal is replaced.
    @discardableResult
    public func save(_ meal: Meal, photoJPEG: Data? = nil) throws -> Meal {
        lock.lock(); defer { lock.unlock() }
        var m = meal
        if let photoJPEG {
            try FileManager.default.createDirectory(at: photosDirectory, withIntermediateDirectories: true)
            let name = "\(meal.id.uuidString).jpg"
            try photoJPEG.write(to: photosDirectory.appendingPathComponent(name), options: [.atomic])
            m.photoFileName = name
        }
        var meals = try loadLocked()
        if let i = meals.firstIndex(where: { $0.id == m.id }) { meals[i] = m } else { meals.append(m) }
        try writeLocked(meals)
        return m
    }

    /// Remove a meal and its photo. Returns the removed meal (nil if it wasn't there).
    @discardableResult
    public func delete(id: UUID) throws -> Meal? {
        lock.lock(); defer { lock.unlock() }
        var meals = try loadLocked()
        guard let i = meals.firstIndex(where: { $0.id == id }) else { return nil }
        let removed = meals.remove(at: i)
        if let name = removed.photoFileName {
            try? FileManager.default.removeItem(at: photosDirectory.appendingPathComponent(name))
        }
        try writeLocked(meals)
        return removed
    }

    public func photoURL(for meal: Meal) -> URL? {
        meal.photoFileName.map { photosDirectory.appendingPathComponent($0) }
    }

    /// Meals on the local calendar day containing `date`, oldest first (breakfast → dinner).
    public func meals(on date: Date, calendar: Calendar = .current) throws -> [Meal] {
        try all().filter { calendar.isDate($0.date, inSameDayAs: date) }.sorted { $0.date < $1.date }
    }

    /// Most recent meals, newest first.
    public func recent(limit: Int = 12) throws -> [Meal] {
        Array(try all().prefix(limit))
    }
}
