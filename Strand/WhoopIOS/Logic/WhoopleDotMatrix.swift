import Foundation

/// 5x7 circular-dot matrix glyphs ported from the Apex mockup spec (`GLYPHS` in
/// `uploads/build-mockups.mjs`). Layout math matches `dotText`: each lit cell is a
/// circle of radius `dot/2` on a `dot+gap` grid, with `charGap` between glyphs.
enum WhoopleDotMatrix {
    static let glyphs: [Character: [String]] = [
        "0": ["01110", "10001", "10011", "10101", "11001", "10001", "01110"],
        "1": ["00100", "01100", "00100", "00100", "00100", "00100", "01110"],
        "2": ["01110", "10001", "00001", "00110", "01000", "10000", "11111"],
        "3": ["01110", "10001", "00001", "00110", "00001", "10001", "01110"],
        "4": ["00010", "00110", "01010", "10010", "11111", "00010", "00010"],
        "5": ["11111", "10000", "11110", "00001", "00001", "10001", "01110"],
        "6": ["00110", "01000", "10000", "11110", "10001", "10001", "01110"],
        "7": ["11111", "00001", "00010", "00100", "01000", "01000", "01000"],
        "8": ["01110", "10001", "10001", "01110", "10001", "10001", "01110"],
        "9": ["01110", "10001", "10001", "01111", "00001", "00010", "01100"],
        "h": ["10000", "10000", "10110", "11001", "10001", "10001", "10001"],
        "g": ["00000", "00000", "01111", "10001", "01111", "00001", "01110"],
        "o": ["00000", "00000", "01110", "10001", "10001", "10001", "01110"],
        "f": ["00110", "01001", "01000", "11100", "01000", "01000", "01000"],
        "%": ["11001", "11010", "00010", "00100", "01000", "01011", "10011"],
        "/": ["00001", "00010", "00010", "00100", "01000", "01000", "10000"],
        "-": ["000", "000", "000", "111", "000", "000", "000"],
        ".": ["000", "000", "000", "000", "000", "010", "010"],
        " ": ["00", "00", "00", "00", "00", "00", "00"],
    ]

    struct Dot: Equatable, Sendable {
        var x: Double
        var y: Double
        var radius: Double
        var muted: Bool
    }

    struct Layout: Equatable, Sendable {
        var dots: [Dot]
        var width: Double
        var height: Double
    }

    static func glyph(for character: Character) -> [String] {
        glyphs[character] ?? glyphs[" "]!
    }

    /// Places every lit cell. `mutedChars` marks glyphs that should render in the muted fill.
    static func layout(
        _ text: String,
        dot: Double = 4.2,
        gap: Double = 2.4,
        charGap: Double = 9,
        mutedChars: String = ""
    ) -> Layout {
        let step = dot + gap
        var x = 0.0
        var dots: [Dot] = []
        for ch in text {
            let g = glyph(for: ch)
            let cols = g[0].count
            let muted = mutedChars.contains(ch)
            for (r, row) in g.enumerated() {
                for (c, bit) in row.enumerated() where bit == "1" {
                    dots.append(
                        Dot(
                            x: x + Double(c) * step + dot / 2,
                            y: Double(r) * step + dot / 2,
                            radius: dot / 2,
                            muted: muted
                        )
                    )
                }
            }
            x += Double(cols) * step + (ch == " " ? 2 : charGap)
        }
        let width = max(1, x - charGap)
        let height = 7 * step - gap
        return Layout(dots: dots, width: width, height: height)
    }

    /// Duration as `6h42` (hours + zero-padded minutes) for the hero digits.
    static func durationGlyph(_ minutes: Double?) -> String {
        guard let minutes, minutes > 0 else { return "--" }
        let total = Int(minutes.rounded())
        let h = total / 60
        let m = total % 60
        return "\(h)h\(String(format: "%02d", m))"
    }

    static func percentGlyph(_ value: Double?) -> String {
        guard let value else { return "--" }
        return "\(Int(value.rounded()))%"
    }

    static func gramsGlyph(_ grams: Double?) -> String {
        guard let grams else { return "--" }
        return "\(Int(grams.rounded()))g"
    }
}
