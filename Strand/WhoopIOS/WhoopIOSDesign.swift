#if os(iOS)
import SwiftUI
import StrandDesign

// MARK: - Whoople Phase 1 tokens (Mobbin-sampled WHOOP chrome; brand stays Whoople)

enum WhoopIOSDesign {
    // Background gradient stops (GAP §2)
    static let bgTop = Color(hex: "#263135")
    static let bgMid = Color(hex: "#191E22")
    static let bgBase = Color(hex: "#111619")
    static let bgBottom = Color(hex: "#030504")
    /// Flat fallback / deep canvas after the gradient band.
    static let background = bgBottom

    static let card = Color(hex: "#1F2427")
    static let cardRaised = Color(hex: "#2B2F32")
    static let cardElevated = Color(hex: "#2B2F32")
    static let surfaceList = Color(hex: "#29343A")
    static let tabBarFill = Color(hex: "#2E2E2E")
    static let cardBorder = Color(hex: "#3A4248").opacity(0.55)
    static let ringTrack = Color(hex: "#2A3238")
    static let gridLine = Color(hex: "#2A3238")

    static let textPrimary = Color.white
    static let textBody = Color(hex: "#C9CED2")
    static let textSecondary = Color(hex: "#8A9399")
    static let textTertiary = Color(hex: "#5E676D")

    static let sleepBlue = Color(hex: "#7BA1BB")
    static let strainBlue = Color(hex: "#0093E7")
    static let recoveryGreen = Color(hex: "#16EC06")
    static let recoveryYellow = Color(hex: "#ECA800")
    static let recoveryRed = Color(hex: "#D4001C")
    static let stressHigh = Color(hex: "#FF9F0A")
    static let streakFlame = Color(hex: "#FF6B2C")
    static let trendDown = Color(hex: "#FF9F0A")
    static let trendUp = Color(hex: "#16EC06")
    static let mint = Color(hex: "#00F0A0")
    static let rangeBand = Color(hex: "#88D0F0").opacity(0.15)

    static let fabGlowPurple = Color(hex: "#5E5CE6").opacity(0.55)
    static let fabGlowBlue = Color(hex: "#0093E7").opacity(0.45)

    // Rings (GAP §2)
    static let homeRingDiameter: CGFloat = 88
    static let homeRingLineWidth: CGFloat = 6
    static let homeRingGap: CGFloat = 28
    static let detailRingDiameter: CGFloat = 230
    static let detailRingLineWidth: CGFloat = 20
    static let miniRingDiameter: CGFloat = 20
    static let miniRingLineWidth: CGFloat = 3

    static let cardRadius: CGFloat = 12
    static let cardPadding: CGFloat = 16
    static let cardGap: CGFloat = 8
    static let sectionGap: CGFloat = 24
    static let pageMargin: CGFloat = 16
    static let rowHeight: CGFloat = 56

    /// Ring fill + count-up (GAP motion).
    static let ringFill = Animation.easeOut(duration: 0.80)
    static let ringSpring = Animation.easeOut(duration: 0.80)
    static let cardAppear = Animation.easeOut(duration: 0.55)
    static let sheetSpring = Animation.spring(response: 0.35, dampingFraction: 0.85)

    static func recoveryAccent(score: Double?) -> Color {
        guard let score else { return textSecondary }
        switch score {
        case 67...: return recoveryGreen
        case 34..<67: return recoveryYellow
        default: return recoveryRed
        }
    }

    /// Legacy helper — Phase 1 uses solid strain blue (no gradient on rings).
    static func strainGradient() -> AngularGradient {
        AngularGradient(
            gradient: Gradient(colors: [strainBlue, strainBlue]),
            center: .center,
            startAngle: .degrees(-90),
            endAngle: .degrees(270)
        )
    }

    static var pageBackground: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: bgTop, location: 0),
                .init(color: Color(hex: "#20272D"), location: 0.18),
                .init(color: bgMid, location: 0.35),
                .init(color: Color(hex: "#12171B"), location: 0.52),
                .init(color: bgBase, location: 0.72),
                .init(color: bgBottom, location: 1)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

// MARK: - Type scale (GAP §2)

enum WhoopType {
    static func hero(_ size: CGFloat = 64) -> Font { .system(size: size, weight: .bold, design: .rounded) }
    static func metric(_ size: CGFloat = 34) -> Font { .system(size: size, weight: .bold, design: .rounded) }
    static func ringValue(_ size: CGFloat = 28) -> Font { .system(size: size, weight: .bold, design: .rounded) }
    static func ringValueLight(_ size: CGFloat = 28) -> Font { .system(size: size, weight: .light, design: .rounded) }
    static func title(_ size: CGFloat = 22) -> Font { .system(size: size, weight: .bold) }
    static func cardTitle(_ size: CGFloat = 17) -> Font { .system(size: size, weight: .semibold) }
    static func body(_ size: CGFloat = 16) -> Font { .system(size: size, weight: .regular) }
    static func rowCaps(_ size: CGFloat = 13) -> Font { .system(size: size, weight: .semibold) }
    static func labelCaps(_ size: CGFloat = 12) -> Font { .system(size: size, weight: .semibold) }
    static func caption(_ size: CGFloat = 11) -> Font { .system(size: size, weight: .medium) }
    static func tab(_ size: CGFloat = 10) -> Font { .system(size: size, weight: .medium) }
    static let rowTracking: CGFloat = 1.2
    static let labelTracking: CGFloat = 1.5
}

struct WhoopleWordmark: View {
    var size: CGFloat = 18

    var body: some View {
        Text(WhoopleBranding.wordmark)
            .font(.system(size: size, weight: .light, design: .default))
            .tracking(3)
            .foregroundStyle(WhoopIOSDesign.textPrimary)
    }
}

/// Lowercase Whoople mark from mock 01 (22.5×15.5pt).
struct WhoopleMarkShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var path = Path()
        path.move(to: CGPoint(x: 0, y: h * 0.16))
        path.addCurve(
            to: CGPoint(x: w * 0.25, y: h * 0.94),
            control1: CGPoint(x: w * 0.03, y: h * 0.42),
            control2: CGPoint(x: w * 0.11, y: h * 0.94)
        )
        path.addCurve(
            to: CGPoint(x: w * 0.5, y: h * 0.5),
            control1: CGPoint(x: w * 0.39, y: h * 0.94),
            control2: CGPoint(x: w * 0.43, y: h * 0.58)
        )
        path.addCurve(
            to: CGPoint(x: w * 0.75, y: h * 0.94),
            control1: CGPoint(x: w * 0.57, y: h * 0.58),
            control2: CGPoint(x: w * 0.61, y: h * 0.94)
        )
        path.addCurve(
            to: CGPoint(x: w, y: h * 0.16),
            control1: CGPoint(x: w * 0.89, y: h * 0.94),
            control2: CGPoint(x: w * 0.97, y: h * 0.42)
        )
        return path
    }
}

struct WhoopleMark: View {
    /// Cap height in points (mock 15.5); width is 22.5pt at that size.
    var size: CGFloat = 15.5

    private var markWidth: CGFloat { size * (22.5 / 15.5) }
    private var strokeWidth: CGFloat { max(1.25, size * 0.115) }
    private var dot: CGFloat { max(2.1, size * 0.17) }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            WhoopleMarkShape()
                .stroke(
                    Color.white,
                    style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round, lineJoin: .round)
                )
                .frame(width: markWidth, height: size)
            HStack(spacing: dot * 0.85) {
                Circle().fill(Color.white).frame(width: dot, height: dot)
                Circle().fill(Color.white).frame(width: dot, height: dot)
            }
            .offset(x: dot * 0.15, y: -dot * 0.55)
        }
        .frame(width: markWidth, height: size, alignment: .bottomLeading)
        .accessibilityLabel("Whoople")
    }
}

struct WhoopCardAppearModifier: ViewModifier {
    var index: Int
    var visible: Bool

    func body(content: Content) -> some View {
        content
            .opacity(visible ? 1 : 0)
            .offset(y: visible ? 0 : 18)
            .animation(WhoopIOSDesign.cardAppear.delay(Double(index) * 0.06), value: visible)
    }
}

struct WhoopPageBackground: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.whoopleRestyleActive) private var whoopleRestyleActive

    func body(content: Content) -> some View {
        content
            .background {
                if whoopleRestyleActive {
                    ZStack {
                        WhoopleRestylePalette.canvasBackground(colorScheme).ignoresSafeArea()
                        VStack(spacing: 0) {
                            WhoopleHeroBackground()
                                .frame(height: 220)
                                .ignoresSafeArea(edges: .top)
                            Spacer(minLength: 0)
                        }
                    }
                } else {
                    WhoopIOSDesign.pageBackground.ignoresSafeArea()
                }
            }
            .toolbarColorScheme(whoopleRestyleActive ? .automatic : .dark, for: .navigationBar)
    }
}

extension View {
    func whoopCardAppear(index: Int, visible: Bool) -> some View {
        modifier(WhoopCardAppearModifier(index: index, visible: visible))
    }
    func whoopPageBackground() -> some View {
        modifier(WhoopPageBackground())
    }
}

extension WhoopIOSDesign {
    static func inkPrimary(_ colorScheme: ColorScheme, whoople: Bool) -> Color {
        whoople ? WhoopleRestylePalette.primaryText(colorScheme) : textPrimary
    }

    static func inkSecondary(_ colorScheme: ColorScheme, whoople: Bool) -> Color {
        whoople ? WhoopleRestylePalette.secondaryText(colorScheme) : textSecondary
    }

    static func inkTertiary(_ colorScheme: ColorScheme, whoople: Bool) -> Color {
        whoople ? WhoopleRestylePalette.secondaryText(colorScheme).opacity(0.82) : textTertiary
    }

    static func inkBody(_ colorScheme: ColorScheme, whoople: Bool) -> Color {
        whoople ? WhoopleRestylePalette.primaryText(colorScheme).opacity(0.92) : textBody
    }

    static func inkValue(_ colorScheme: ColorScheme, whoople: Bool) -> Color {
        whoople ? WhoopleRestylePalette.primaryText(colorScheme) : .white
    }

    static func stressMediumTint(whoople: Bool) -> Color {
        whoople ? WhoopleRestylePalette.ringRecovery : recoveryGreen
    }
}

#endif
