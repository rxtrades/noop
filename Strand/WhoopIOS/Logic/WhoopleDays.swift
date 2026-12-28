import Foundation

/// Pure `yyyy-MM-dd` day-key arithmetic (UTC, no DST drift) shared by the Whoople logic types.
enum WhoopleDays {
    private static let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    private static func parts(_ key: String) -> DateComponents? {
        let p = key.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return DateComponents(year: p[0], month: p[1], day: p[2])
    }

    static func date(_ key: String) -> Date? {
        guard let c = parts(key) else { return nil }
        return cal.date(from: c)
    }

    static func key(_ date: Date) -> String {
        let c = cal.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// `key` shifted by `offset` days (negative = earlier). Returns `key` unchanged if it can't parse.
    static func key(_ key: String, offset: Int) -> String {
        guard let d = date(key), let s = cal.date(byAdding: .day, value: offset, to: d) else { return key }
        return Self.key(s)
    }
}
