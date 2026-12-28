#if os(iOS)
import SwiftUI

/// Circular 5x7 dot-matrix renderer. Evening mode adds a neon glow behind the digits.
struct WhoopleDotMatrixView: View {
    var text: String
    var dot: CGFloat = 5.2
    var gap: CGFloat = 2.8
    var charGap: CGFloat = 10
    var color: Color = WhoopleApexTheme.ink
    var mutedChars: String = ""
    var mutedColor: Color = WhoopleApexTheme.mutedDot
    var glow: Color? = nil

    var body: some View {
        let layout = WhoopleDotMatrix.layout(
            text,
            dot: Double(dot),
            gap: Double(gap),
            charGap: Double(charGap),
            mutedChars: mutedChars
        )
        Canvas { context, _ in
            for item in layout.dots {
                let rect = CGRect(
                    x: item.x - item.radius,
                    y: item.y - item.radius,
                    width: item.radius * 2,
                    height: item.radius * 2
                )
                context.fill(Path(ellipseIn: rect), with: .color(item.muted ? mutedColor : color))
            }
        }
        .frame(width: CGFloat(layout.width), height: CGFloat(layout.height))
        .shadow(color: glow ?? .clear, radius: glow == nil ? 0 : 8)
        .accessibilityLabel(text)
    }
}
#endif
