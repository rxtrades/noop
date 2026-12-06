import Foundation

/// One food in the bundled table: values per 100 g edible portion plus a typical serving.
public struct FoodEntry: Codable, Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let name: String
    /// USDA FoodData Central id the values were taken from (nil for user-defined items).
    public let fdcId: Int?
    public let usdaDescription: String?
    public let per100g: Nutrients
    public let defaultPortionG: Double
    public let aliases: [String]
    /// True when USDA has no total-sugars value for this food (stored as 0, shown as "n/a").
    public let sugarMissing: Bool
    public let fiberMissing: Bool

    public init(id: String, name: String, fdcId: Int? = nil, usdaDescription: String? = nil,
                per100g: Nutrients, defaultPortionG: Double, aliases: [String] = [],
                sugarMissing: Bool = false, fiberMissing: Bool = false) {
        self.id = id; self.name = name; self.fdcId = fdcId; self.usdaDescription = usdaDescription
        self.per100g = per100g; self.defaultPortionG = defaultPortionG; self.aliases = aliases
        self.sugarMissing = sugarMissing; self.fiberMissing = fiberMissing
    }
}

/// The bundled nutrition table (USDA FoodData Central SR Legacy values; see `source`).
public struct FoodTable: Sendable {
    public let source: String
    public let foods: [FoodEntry]
    private let byId: [String: FoodEntry]

    public init(source: String = "", foods: [FoodEntry]) {
        self.source = source
        self.foods = foods
        var map: [String: FoodEntry] = [:]
        for f in foods where map[f.id] == nil { map[f.id] = f }
        byId = map
    }

    private struct File: Decodable { let source: String; let foods: [FoodEntry] }

    public init(jsonData: Data) throws {
        let f = try JSONDecoder().decode(File.self, from: jsonData)
        self.init(source: f.source, foods: f.foods)
    }

    /// The table shipped inside the package.
    public static func bundled() throws -> FoodTable {
        guard let url = Bundle.module.url(forResource: "nutrition", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try FoodTable(jsonData: Data(contentsOf: url))
    }

    public func entry(id: String) -> FoodEntry? { byId[id] }

    /// Case-insensitive search over names and aliases; name-prefix hits first, then alphabetical.
    public func search(_ query: String, limit: Int = 40) -> [FoodEntry] {
        let q = FoodMatcher.normalize(query)
        guard !q.isEmpty else { return Array(foods.sorted { $0.name < $1.name }.prefix(limit)) }
        func rank(_ f: FoodEntry) -> Int? {
            let name = FoodMatcher.normalize(f.name)
            if name.hasPrefix(q) { return 0 }
            if f.aliases.contains(where: { FoodMatcher.normalize($0).hasPrefix(q) }) { return 1 }
            if name.contains(q) || f.aliases.contains(where: { FoodMatcher.normalize($0).contains(q) }) { return 2 }
            return nil
        }
        return foods.compactMap { f in rank(f).map { (f, $0) } }
            .sorted { ($0.1, $0.0.name) < ($1.1, $1.0.name) }
            .prefix(limit).map(\.0)
    }
}
