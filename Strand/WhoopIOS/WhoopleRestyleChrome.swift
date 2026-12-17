#if os(iOS)
import SwiftUI
import UIKit
import StrandDesign

/// Extra bottom padding for scroll content above the floating tab bar.
private struct WhoopleTabBarBottomInsetKey: EnvironmentKey {
    static let defaultValue: CGFloat = 0
}

extension EnvironmentValues {
    var whoopleTabBarBottomInset: CGFloat {
        get { self[WhoopleTabBarBottomInsetKey.self] }
        set { self[WhoopleTabBarBottomInsetKey.self] = newValue }
    }
}

enum WhoopleRestyleLayout {
    static let cardStackSpacing: CGFloat = 10
    static let sectionHeaderTop: CGFloat = 22
    static let sheetCardBorder = Color(hex: "#DAD5CB")
}

/// Cross-tab pending scroll into Insights (survives tab switch; consumed when the sheet scroll view appears).
enum WhoopleInsightsNavigation {
    private static let targetKey = "whoople.insights.scrollTarget"
    private static let tokenKey = "whoople.insights.scrollToken"

    static let ringsAnchorID = "insightsRings"

    static var scrollToken: Int { UserDefaults.standard.integer(forKey: tokenKey) }

    static func requestScroll(to anchorID: String) {
        UserDefaults.standard.set(anchorID, forKey: targetKey)
        UserDefaults.standard.set(scrollToken + 1, forKey: tokenKey)
    }

    static func consumePendingTarget() -> String? {
        guard let id = UserDefaults.standard.string(forKey: targetKey), !id.isEmpty else { return nil }
        UserDefaults.standard.removeObject(forKey: targetKey)
        return id
    }
}

private struct WhoopleSelectMainTabKey: EnvironmentKey {
    static let defaultValue: ((Int) -> Void)? = nil
}

extension EnvironmentValues {
    var whoopleSelectMainTab: ((Int) -> Void)? {
        get { self[WhoopleSelectMainTabKey.self] }
        set { self[WhoopleSelectMainTabKey.self] = newValue }
    }
}

private struct WhoopleRestyleActiveKey: EnvironmentKey {
    static let defaultValue = false
}

private struct WhoopleOpenQuickAddKey: EnvironmentKey {
    static let defaultValue: (() -> Void)? = nil
}

extension EnvironmentValues {
    var whoopleRestyleActive: Bool {
        get { self[WhoopleRestyleActiveKey.self] }
        set { self[WhoopleRestyleActiveKey.self] = newValue }
    }

    var whoopleOpenQuickAdd: (() -> Void)? {
        get { self[WhoopleOpenQuickAddKey.self] }
        set { self[WhoopleOpenQuickAddKey.self] = newValue }
    }
}

enum WhoopleRestyleChromeMetrics {
    /// Full-width fade behind the floating tab bar (matches `.safeAreaInset` chrome zone height).
    static let tabBarFadeHeight: CGFloat = 100
    static let floatingChromeRowHeight: CGFloat = 72
    /// Scroll fade strip directly under the glass pill (not the full inset zone).
    static let tabBarScrollFadeStripHeight: CGFloat = floatingChromeRowHeight + 20
    /// Small tail margin inside scroll views (bar zone is reserved by the tab shell inset).
    static let scrollContentTailMargin: CGFloat = 16
    static var floatingTabBarInset: CGFloat { tabBarFadeHeight }
    static var scrollBottomPadding: CGFloat { scrollContentTailMargin }
}

extension View {
    /// Small tail margin when the tab shell already reserves the fade zone (Home insights).
    func whoopleScrollTabBarClearance() -> some View {
        contentMargins(.bottom, WhoopleRestyleChromeMetrics.scrollContentTailMargin, for: .scrollContent)
    }

    /// Cream sheets that extend under the bar: fade strip + 16pt tail.
    func whoopleScrollTabBarOverlayClearance() -> some View {
        contentMargins(
            .bottom,
            WhoopleRestyleChromeMetrics.tabBarScrollFadeStripHeight + WhoopleRestyleChromeMetrics.scrollContentTailMargin,
            for: .scrollContent
        )
    }

    /// Health / Insights: reserve full inset zone so rows sit above the glass pill.
    func whoopleScrollTabBarStrongOverlayClearance() -> some View {
        contentMargins(
            .bottom,
            WhoopleRestyleChromeMetrics.tabBarFadeHeight + WhoopleRestyleChromeMetrics.scrollContentTailMargin,
            for: .scrollContent
        )
    }

    /// Draws the cream/dusk fade above scroll content, below the glass tab bar.
    func whoopleTabBarContentVeil() -> some View {
        overlay(alignment: .bottom) {
            WhoopleTabBarZoneBackdrop()
                .frame(height: WhoopleRestyleChromeMetrics.tabBarFadeHeight)
                .allowsHitTesting(false)
        }
    }

    /// Opaque mask for Health / Insights (clears content behind clear glass tab bar).
    func whoopleTabBarStrongContentVeil() -> some View {
        overlay(alignment: .bottom) {
            WhoopleTabBarZoneBackdropStrong()
                .frame(height: WhoopleRestyleChromeMetrics.tabBarFadeHeight)
                .allowsHitTesting(false)
        }
    }

    /// Narrow fade at the bottom of a scroll view (directly behind the tab pill).
    func whoopleTabBarScrollFadeOverlay() -> some View {
        overlay(alignment: .bottom) {
            WhoopleTabBarScrollFadeStrip()
                .frame(height: WhoopleRestyleChromeMetrics.tabBarScrollFadeStripHeight)
                .allowsHitTesting(false)
        }
    }
}

// MARK: - Whoople restyle v1 tokens (STYLE.md)

enum WhoopleRestylePalette {
    static let cream = Color(hex: "#F5F2EC")
    static let ink = Color(hex: "#1C2224")
    static let secondary = Color(hex: "#80857F")
    static let accentCyan = Color(hex: "#1590DB")

    static let heroTeal = Color(hex: "#3D9B8F")
    /// Mock light hero left (~rgb 51, 109, 111).
    static let heroTealDeep = Color(hex: "#336D6F")
    static let heroAmber = Color(hex: "#E8B86D")
    static let heroAmberSoft = Color(hex: "#F0D4A0")
    /// Mock light hero glass over sand (~rgb 214,187,146 / 218,191,150).
    static let heroGlassWarmSand = Color(hex: "#DABF96")
    static let heroGlassWarmSandSoft = Color(hex: "#D6BB92")
    static let heroGlassWarmSandLight = Color(hex: "#E2CBA4")

    static let sheetDark = Color(hex: "#17161F")
    static let duskPurple = Color(hex: "#1E182C")
    static let duskViolet = Color(hex: "#3D2F5A")
    static let duskInk = Color(hex: "#121018")

    static let ringSleep = Color(hex: "#CFE6F5")
    /// Warm amber recovery accent (not green). Distinct from sleep cyan and strain blue in light, dusk and widgets.
    static let ringRecovery = heroAmber
    static let ringStrain = Color(hex: "#86D7FF")

    static func glassFill(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.13) : Color.white.opacity(0.38)
    }

    static func glassBorder(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.22) : Color.white.opacity(0.55)
    }
    static let glassRadius: CGFloat = 25

    static let sheetTopRadius: CGFloat = 36

    static func canvasBackground(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? duskInk : cream
    }

    static func sheetBackground(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? sheetDark : cream
    }

    static func primaryText(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white : ink
    }

    static func secondaryText(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.62) : secondary
    }

    static func tabCapsuleFill(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.08) : Color.white.opacity(0.55)
    }

    static func tabSelectedPill(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.18) : Color.white
    }
}

// MARK: - Hero + grain

struct WhoopleHeroBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            if colorScheme == .dark {
                LinearGradient(
                    colors: [WhoopleRestylePalette.duskViolet, WhoopleRestylePalette.duskPurple, WhoopleRestylePalette.duskInk],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                RadialGradient(
                    colors: [
                        Color(hex: "#FF8A65").opacity(0.55),
                        WhoopleRestylePalette.heroAmber.opacity(0.35),
                        .clear,
                    ],
                    center: UnitPoint(x: 0.92, y: 0.08),
                    startRadius: 8,
                    endRadius: 380
                )
            } else {
                LinearGradient(
                    colors: [
                        WhoopleRestylePalette.heroTealDeep,
                        WhoopleRestylePalette.heroTealDeep,
                        WhoopleRestylePalette.heroTeal,
                        WhoopleRestylePalette.heroTeal.opacity(0.88),
                    ],
                    startPoint: UnitPoint(x: 0, y: 0.25),
                    endPoint: UnitPoint(x: 0.42, y: 0.55)
                )
                LinearGradient(
                    colors: [
                        .clear,
                        WhoopleRestylePalette.heroAmber.opacity(0.58),
                        WhoopleRestylePalette.heroAmberSoft.opacity(0.42),
                        .clear,
                    ],
                    startPoint: UnitPoint(x: 1.0, y: 0.02),
                    endPoint: UnitPoint(x: 0.32, y: 0.52)
                )
            }
        }
        .blur(radius: colorScheme == .dark ? 28 : 6)
        .overlay {
            if colorScheme == .dark {
                WhoopleGrainOverlay().blendMode(.overlay)
            } else {
                WhoopleGrainOverlay(opacity: 0.05).blendMode(.overlay)
            }
        }
        .overlay(alignment: .topLeading) {
            if colorScheme == .light {
                LinearGradient(
                    colors: [
                        WhoopleRestylePalette.heroTealDeep,
                        WhoopleRestylePalette.heroTealDeep.opacity(0.92),
                        WhoopleRestylePalette.heroTealDeep.opacity(0.35),
                        .clear,
                    ],
                    startPoint: UnitPoint(x: 0, y: 0.12),
                    endPoint: UnitPoint(x: 0.78, y: 0.62)
                )
                .allowsHitTesting(false)
            }
        }
        .clipped()
    }
}

struct WhoopleGrainOverlay: View {
    @Environment(\.colorScheme) private var colorScheme
    var opacity: Double?

    private var resolvedOpacity: Double {
        if let opacity { return opacity }
        return colorScheme == .dark ? 0.14 : 0.05
    }

    var body: some View {
        let grainOpacity = resolvedOpacity
        return Canvas { context, size in
            var rng = WhoopleGrainRNG(seed: 0xFACEFEED)
            let step: CGFloat = 3
            var y: CGFloat = 0
            while y < size.height {
                var x: CGFloat = 0
                while x < size.width {
                    let n = rng.nextUnit()
                    let shade = 0.35 + n * 0.65
                    let rect = CGRect(x: x, y: y, width: step, height: step)
                    context.fill(Path(rect), with: .color(Color.white.opacity(shade * grainOpacity)))
                    x += step
                }
                y += step
            }
        }
        .allowsHitTesting(false)
    }
}

/// Deterministic pseudo-random for stable grain (no runtime flicker).
private struct WhoopleGrainRNG {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func nextUnit() -> Double {
        state &*= 6_364_136_223_847_930_177
        state &+= 1
        return Double(state % 10_000) / 10_000.0
    }
}

// MARK: - Liquid Glass (iOS 26+)

private struct WhoopleClearGlassModifier<S: InsettableShape>: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    let shape: S
    var interactive: Bool
    var legibilityTint: Bool
    var heroEdgeHighlight: Bool

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            let glass = whoopleClearGlassStyle(
                interactive: interactive,
                legibilityTint: legibilityTint && !heroEdgeHighlight,
                heroEdgeHighlight: heroEdgeHighlight
            )
            content
                .background {
                    if heroEdgeHighlight {
                        shape.fill(Color.white.opacity(0.15))
                    }
                }
                .glassEffect(glass, in: shape)
                .overlay {
                    if heroEdgeHighlight {
                        shape.stroke(Color.white.opacity(0.20), lineWidth: 1)
                    }
                }
        } else {
            content.background {
                if heroEdgeHighlight {
                    shape
                        .fill(Color.white.opacity(0.15))
                        .overlay(shape.stroke(Color.white.opacity(0.20), lineWidth: 1))
                } else {
                    shape
                        .fill(Color.white.opacity(0.15))
                        .background(shape.fill(WhoopleRestylePalette.glassFill(colorScheme)))
                        .overlay(shape.stroke(WhoopleRestylePalette.glassBorder(colorScheme), lineWidth: 0.8))
                }
            }
        }
    }

    @available(iOS 26.0, *)
    private func whoopleClearGlassStyle(interactive: Bool, legibilityTint: Bool, heroEdgeHighlight: Bool) -> Glass {
        if heroEdgeHighlight {
            return interactive ? Glass.clear.interactive() : Glass.clear
        }
        if legibilityTint {
            return interactive
                ? Glass.clear.tint(.white.opacity(0.05)).interactive()
                : Glass.clear.tint(.white.opacity(0.05))
        }
        return interactive ? Glass.clear.interactive() : Glass.clear
    }
}

extension View {
    func whoopleClearGlass<S: InsettableShape>(
        in shape: S,
        interactive: Bool = false,
        legibilityTint: Bool = true,
        heroEdgeHighlight: Bool = false
    ) -> some View {
        modifier(WhoopleClearGlassModifier(
            shape: shape,
            interactive: interactive,
            legibilityTint: legibilityTint,
            heroEdgeHighlight: heroEdgeHighlight
        ))
    }

    func whoopleClearGlassCapsule(
        interactive: Bool = false,
        legibilityTint: Bool = true,
        heroEdgeHighlight: Bool = false
    ) -> some View {
        whoopleClearGlass(
            in: Capsule(style: .continuous),
            interactive: interactive,
            legibilityTint: legibilityTint,
            heroEdgeHighlight: heroEdgeHighlight
        )
    }

    func whoopleClearGlassCircle(interactive: Bool = false, legibilityTint: Bool = true) -> some View {
        whoopleClearGlass(in: Circle(), interactive: interactive, legibilityTint: legibilityTint)
    }

    func whoopleClearGlassCard(
        cornerRadius: CGFloat = WhoopleRestylePalette.glassRadius,
        interactive: Bool = false,
        heroEdgeHighlight: Bool = false
    ) -> some View {
        whoopleClearGlass(
            in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous),
            interactive: interactive,
            legibilityTint: !heroEdgeHighlight,
            heroEdgeHighlight: heroEdgeHighlight
        )
    }

    /// Labels/icons on clear glass over bright hero gradients.
    func whoopleHeroGlassLegibility() -> some View {
        shadow(color: Color.black.opacity(0.12), radius: 1.5, y: 0.5)
    }
}

// MARK: - Quick-add backdrop

/// Blurs and dims live Home behind quick-add while keeping teal/sand colour (mock 02).
struct WhoopleQuickAddBackdrop: View {
    var body: some View {
        ZStack {
            WhoopleUIKitHeavyBlur(style: .systemUltraThinMaterialDark)
            RadialGradient(
                colors: [
                    Color(hex: "#A08E6C").opacity(0.9),
                    Color(hex: "#8A7B5F").opacity(0.32),
                    .clear,
                ],
                center: UnitPoint(x: 0.9, y: 0.1),
                startRadius: 18,
                endRadius: 510
            )
            Color.black.opacity(0.14)
        }
    }
}

private struct WhoopleUIKitHeavyBlur: UIViewRepresentable {
    var style: UIBlurEffect.Style

    func makeUIView(context: Context) -> UIVisualEffectView {
        UIVisualEffectView(effect: UIBlurEffect(style: style))
    }

    func updateUIView(_ uiView: UIVisualEffectView, context: Context) {
        uiView.effect = UIBlurEffect(style: style)
    }
}

// MARK: - Quick-add dark glass

extension View {
    /// Dark clear glass rows on the quick-add sheet (mock 02).
    func whoopleQuickAddDarkGlassCard(
        cornerRadius: CGFloat = WhoopleRestylePalette.glassRadius,
        interactive: Bool = false
    ) -> some View {
        padding(16)
            .whoopleQuickAddDarkGlass(in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous), interactive: interactive)
    }

    func whoopleQuickAddDarkGlassCapsule(interactive: Bool = false) -> some View {
        whoopleQuickAddDarkGlass(in: Capsule(style: .continuous), interactive: interactive)
    }

    private func whoopleQuickAddDarkGlass<S: InsettableShape>(in shape: S, interactive: Bool) -> some View {
        modifier(WhoopleQuickAddDarkGlassModifier(shape: shape, interactive: interactive))
    }
}

private struct WhoopleQuickAddDarkGlassModifier<S: InsettableShape>: ViewModifier {
    let shape: S
    var interactive: Bool

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            let glass = interactive
                ? Glass.clear.tint(.black.opacity(0.38)).interactive()
                : Glass.clear.tint(.black.opacity(0.38))
            content
                .glassEffect(glass, in: shape)
                .overlay(shape.stroke(Color.white.opacity(0.22), lineWidth: 0.5))
        } else {
            content.background {
                shape
                    .fill(Color.black.opacity(0.42))
                    .overlay(shape.stroke(Color.white.opacity(0.22), lineWidth: 0.5))
            }
        }
    }
}

// MARK: - Glass + cream sheet

struct WhoopleGlassCard<Content: View>: View {
    var cornerRadius: CGFloat
    var interactive: Bool
    var heroEdgeHighlight: Bool
    @ViewBuilder var content: () -> Content

    init(
        cornerRadius: CGFloat = WhoopleRestylePalette.glassRadius,
        interactive: Bool = false,
        heroEdgeHighlight: Bool = false,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.cornerRadius = cornerRadius
        self.interactive = interactive
        self.heroEdgeHighlight = heroEdgeHighlight
        self.content = content
    }

    var body: some View {
        content()
            .padding(16)
            .whoopleClearGlassCard(
                cornerRadius: cornerRadius,
                interactive: interactive,
                heroEdgeHighlight: heroEdgeHighlight
            )
    }
}

private enum WhoopleSheetChrome {
    static var topShape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(
            topLeadingRadius: WhoopleRestylePalette.sheetTopRadius,
            bottomLeadingRadius: 0,
            bottomTrailingRadius: 0,
            topTrailingRadius: WhoopleRestylePalette.sheetTopRadius,
            style: .continuous
        )
    }
}

/// Paints `fill` downward from a 1pt anchor through the bottom safe area only.
/// The anchor stays on the sheet's bottom edge, so the rounded top cannot move up.
private struct WhoopleBottomContainerBleed: View {
    var fill: Color

    var body: some View {
        fill
            .frame(maxWidth: .infinity)
            .frame(height: 1)
            .background(alignment: .top) {
                // Proposed height is the 1pt anchor plus the bottom container inset,
                // so the fill grows down into the home-indicator band and not up.
                fill
                    .frame(maxWidth: .infinity, alignment: .top)
                    .ignoresSafeArea(.container, edges: .bottom)
            }
            .background(fill, ignoresSafeAreaEdges: .bottom)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

struct WhoopleCreamSheet<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    var topPadding: CGFloat = 20
    var showsHomeLiftShadow: Bool = false
    private var content: () -> Content

    init(
        topPadding: CGFloat = 20,
        showsHomeLiftShadow: Bool = false,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.topPadding = topPadding
        self.showsHomeLiftShadow = showsHomeLiftShadow
        self.content = content
    }

    var body: some View {
        let shape = WhoopleSheetChrome.topShape
        let fill = WhoopleRestylePalette.sheetBackground(colorScheme)
        content()
            .padding(.horizontal, 20)
            .padding(.top, topPadding)
            .padding(.bottom, 28)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(alignment: .top) {
                shape
                    .fill(fill)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            .background(alignment: .bottom) {
                WhoopleBottomContainerBleed(fill: fill)
            }
            .shadow(
                color: Color.black.opacity(showsHomeLiftShadow ? 0.18 : 0),
                radius: showsHomeLiftShadow ? 20 : 0,
                x: 0,
                y: showsHomeLiftShadow ? -10 : 0
            )
    }
}

struct WhoopleSectionHeader: View {
    @Environment(\.colorScheme) private var colorScheme
    var title: LocalizedStringKey

    var body: some View {
        Text(title)
            .font(WhoopType.labelCaps())
            .tracking(WhoopType.labelTracking)
            .textCase(.uppercase)
            .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct WhoopleInsightCard: View {
    @Environment(\.colorScheme) private var colorScheme
    var title: LocalizedStringKey
    var subtitle: LocalizedStringKey?
    var systemImage: String
    var trailing: String?

    var body: some View {
        WhoopleCreamCard {
            HStack(alignment: .center, spacing: 14) {
                Image(systemName: systemImage)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(colorScheme == .dark ? .white.opacity(0.9) : WhoopleRestylePalette.ink.opacity(0.75))
                    .frame(width: 44, height: 44)
                    .background(
                        Circle().fill(
                            colorScheme == .dark ? Color.white.opacity(0.12) : Color.black.opacity(0.06)
                        )
                    )
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(WhoopType.cardTitle(16))
                        .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                    if let subtitle {
                        Text(subtitle)
                            .font(WhoopType.caption(12))
                            .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 8)
                if let trailing {
                    Text(trailing)
                        .font(WhoopType.labelCaps(11))
                        .textCase(.uppercase)
                        .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
            }
        }
    }
}

// MARK: - Rings + streak row

/// Thin pastel arcs for restyle home (mockup 01).
struct WhoopleRestyleMetricRing: View {
    @Environment(\.colorScheme) private var colorScheme
    var fraction: Double
    var displayValue: Double
    var format: (Double) -> String
    var accent: Color
    var valueSuffix: String?
    var diameter: CGFloat = 88
    var lineWidth: CGFloat = 3.5
    var animationToken: Int = 0
    /// Glass hero (Home / Move / Hydration hero); cream sheet uses ink text and sand track when false.
    var onHeroGlass: Bool = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var animatedFraction: Double = 0
    @State private var shownValue: Double = 0

    private var centerText: String { format(shownValue) }
    private var isEmptyCenter: Bool { centerText == WhoopleRestyleCopy.noData }

    private var track: Color {
        if onHeroGlass {
            return colorScheme == .dark ? Color.white.opacity(0.14) : Color.white.opacity(0.52)
        }
        return WhoopleRestyleLayout.sheetCardBorder.opacity(colorScheme == .dark ? 0.55 : 1)
    }

    private var valueColor: Color {
        onHeroGlass ? .white : WhoopleRestylePalette.primaryText(colorScheme)
    }

    private var suffixColor: Color {
        onHeroGlass
            ? Color.white.opacity(0.92)
            : WhoopleRestylePalette.primaryText(colorScheme).opacity(0.88)
    }

    private var centerFont: Font {
        if isEmptyCenter {
            return .system(size: 14, weight: .medium, design: .rounded)
        }
        return WhoopType.ringValueLight(28)
    }

    private var targetFraction: Double { min(max(fraction, 0), 1) }

    @ViewBuilder private var centerValueLabel: some View {
        let text = Text(centerText)
            .font(centerFont)
            .foregroundStyle(valueColor)
            .minimumScaleFactor(isEmptyCenter ? 0.85 : 0.5)
            .lineLimit(isEmptyCenter ? 2 : 1)
            .multilineTextAlignment(.center)
            .padding(.horizontal, isEmptyCenter ? 10 : 0)
        if isEmptyCenter {
            text
        } else {
            text.monospacedDigit()
        }
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(track, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
            Circle()
                .trim(from: 0, to: max(0.001, animatedFraction))
                .stroke(accent, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            HStack(alignment: .firstTextBaseline, spacing: 1) {
                centerValueLabel
                if let valueSuffix {
                    Text(valueSuffix)
                        .font(WhoopType.ringValueLight(14))
                        .foregroundStyle(suffixColor)
                }
            }
        }
        .frame(width: diameter, height: diameter)
        .onAppear { animateToTarget() }
        .onChange(of: animationToken) { _, _ in animateToTarget() }
        .onChange(of: targetFraction) { _, _ in animateToTarget() }
        .onChange(of: displayValue) { _, _ in animateToTarget() }
    }

    private func animateToTarget() {
        shownValue = displayValue
        if reduceMotion || WhoopleRestyleDemo.isActive {
            animatedFraction = targetFraction
            return
        }
        animatedFraction = 0
        withAnimation(WhoopIOSDesign.ringFill) {
            animatedFraction = targetFraction
        }
    }
}

struct WhoopleRestyleRingColumn: View {
    @Environment(\.colorScheme) private var colorScheme
    var label: LocalizedStringKey
    var fraction: Double
    var displayValue: Double
    var format: (Double) -> String
    var accent: Color
    var valueSuffix: String?
    var animationToken: Int = 0
    /// White caps on glass hero (Home); cream-sheet labels when false.
    var onHeroGlass: Bool = false

    var body: some View {
        VStack(spacing: 10) {
            WhoopleRestyleMetricRing(
                fraction: fraction,
                displayValue: displayValue,
                format: format,
                accent: accent,
                valueSuffix: valueSuffix,
                animationToken: animationToken,
                onHeroGlass: onHeroGlass
            )
            Text(label)
                .font(WhoopType.labelCaps())
                .tracking(WhoopType.labelTracking)
                .textCase(.uppercase)
                .foregroundStyle(
                    onHeroGlass
                        ? Color.white.opacity(0.88)
                        : WhoopleRestylePalette.primaryText(colorScheme).opacity(0.92)
                )
        }
        .frame(maxWidth: .infinity)
    }

    static func sleepColumn(fraction: Double, hours: Double) -> WhoopleRestyleRingColumn {
        WhoopleRestyleRingColumn(
            label: "Sleep",
            fraction: fraction,
            displayValue: hours,
            format: { String(format: "%.1f", $0) },
            accent: WhoopleRestylePalette.ringSleep,
            valueSuffix: "h"
        )
    }

    static func recoveryColumn(score: Double) -> WhoopleRestyleRingColumn {
        WhoopleRestyleRingColumn(
            label: "Recovery",
            fraction: min(max(score / 100, 0), 1),
            displayValue: score,
            format: { String(format: "%.0f", $0) },
            accent: WhoopleRestylePalette.ringRecovery,
            valueSuffix: "%"
        )
    }

    static func strainColumn(fraction: Double, value: Double) -> WhoopleRestyleRingColumn {
        WhoopleRestyleRingColumn(
            label: "Strain",
            fraction: fraction,
            displayValue: value,
            format: { String(format: "%.1f", $0) },
            accent: WhoopleRestylePalette.ringStrain
        )
    }
}

struct WhoopleMoveBreakStreakRow: View {
    @Environment(\.colorScheme) private var colorScheme
    /// Monday-first weekday letters; `completed` masks which days show a check (index 0 = Monday).
    var completed: [Bool]
    var labels: [String] = ["M", "T", "W", "T", "F", "S", "S"]
    /// Mock 01: white nodes on glass hero; dusk keeps cyan fills when false.
    var homeHeroStyle: Bool = false

    private let nodeSize: CGFloat = 30

    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<min(7, completed.count), id: \.self) { idx in
                VStack(spacing: 8) {
                    Text(labels[idx])
                        .font(WhoopType.caption(10))
                        .foregroundStyle(labelColor)
                    streakNode(idx)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .background {
            GeometryReader { geo in
                Rectangle()
                    .fill(connectorColor.opacity(0.85))
                    .frame(width: geo.size.width - nodeSize, height: 1)
                    .position(
                        x: geo.size.width / 2,
                        y: geo.size.height - nodeSize / 2
                    )
            }
        }
        .padding(.top, 2)
    }

    private var connectorColor: Color {
        homeHeroStyle || colorScheme == .light ? .white : WhoopleRestylePalette.secondaryText(colorScheme).opacity(0.35)
    }

    private var labelColor: Color {
        homeHeroStyle ? Color.white.opacity(0.85) : WhoopleRestylePalette.secondaryText(colorScheme)
    }

    @ViewBuilder private func streakNode(_ idx: Int) -> some View {
        ZStack {
            if homeHeroStyle || colorScheme == .light {
                Circle()
                    .stroke(Color.white.opacity(0.9), lineWidth: 1.5)
                    .frame(width: nodeSize, height: nodeSize)
                if completed[idx] {
                    Circle()
                        .fill(Color.white)
                        .frame(width: nodeSize, height: nodeSize)
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(WhoopleRestylePalette.ink)
                }
            } else {
                Circle()
                    .stroke(WhoopleRestylePalette.secondaryText(colorScheme).opacity(0.35), lineWidth: 1.5)
                    .frame(width: nodeSize, height: nodeSize)
                if completed[idx] {
                    Circle()
                        .fill(WhoopleRestylePalette.accentCyan)
                        .frame(width: nodeSize, height: nodeSize)
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white)
                }
            }
        }
    }
}

// MARK: - Floating chrome (4 tabs + cyan FAB)

/// Full-width cream/dusk fade behind the floating tab bar (no solid dock band).
struct WhoopleTabBarZoneBackdrop: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        LinearGradient(
            colors: [
                WhoopleRestylePalette.canvasBackground(colorScheme).opacity(0),
                WhoopleRestylePalette.canvasBackground(colorScheme).opacity(1),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
    }
}

/// Pass-12-style mask for tabs where scroll content sits behind the clear tab bar.
struct WhoopleTabBarZoneBackdropStrong: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let canvas = WhoopleRestylePalette.canvasBackground(colorScheme)
        ZStack(alignment: .bottom) {
            LinearGradient(
                colors: [
                    canvas.opacity(0.5),
                    canvas.opacity(0.94),
                    canvas,
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            canvas
                .frame(height: WhoopleRestyleChromeMetrics.floatingChromeRowHeight + 14)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
    }
}

/// Short fade on scroll views so rows stay readable only under the glass pill.
struct WhoopleTabBarScrollFadeStrip: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        LinearGradient(
            colors: [
                WhoopleRestylePalette.canvasBackground(colorScheme).opacity(0),
                WhoopleRestylePalette.canvasBackground(colorScheme).opacity(0.85),
                WhoopleRestylePalette.canvasBackground(colorScheme),
            ],
            startPoint: UnitPoint(x: 0.5, y: 0),
            endPoint: .bottom
        )
        .allowsHitTesting(false)
    }
}

/// Bottom safe-area inset: backdrop fade + floating chrome on material.
struct WhoopleFloatingTabBarInset<Chrome: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    @ViewBuilder var chrome: () -> Chrome

    var body: some View {
        ZStack(alignment: .bottom) {
            WhoopleTabBarZoneBackdrop()
            chrome()
        }
        .frame(height: WhoopleRestyleChromeMetrics.tabBarFadeHeight)
        .frame(maxWidth: .infinity)
        // The inset sits above the home indicator. Extend the page color through that
        // band only, so the hero gradient cannot show under the floating tab bar.
        .background(alignment: .bottom) {
            WhoopleBottomContainerBleed(
                fill: WhoopleRestylePalette.sheetBackground(colorScheme)
            )
        }
    }
}

struct WhoopleFloatingChrome: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding var selectedTab: Int
    @Binding var quickAddOpen: Bool
    var onReselect: (Int) -> Void
    var onPlus: () -> Void

    private struct Item: Identifiable {
        let id: Int
        let tag: Int
        let title: String
        let icon: String
    }

    private let items: [Item] = [
        .init(id: 0, tag: 0, title: "Home", icon: "house"),
        .init(id: 1, tag: 5, title: "Food", icon: "fork.knife"),
        .init(id: 2, tag: 1, title: "Health", icon: "heart"),
        .init(id: 3, tag: 2, title: "Insights", icon: "chart.bar"),
    ]

    @State private var glowPulse = false

    var body: some View {
        Group {
            if #available(iOS 26.0, *) {
                GlassEffectContainer {
                    HStack(alignment: .center, spacing: 14) {
                        tabBarPill
                        plusButton
                    }
                }
            } else {
                HStack(alignment: .center, spacing: 14) {
                    tabBarPill
                    plusButton
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .onAppear {
            guard !ProcessInfo.processInfo.isLowPowerModeEnabled else { return }
            withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) {
                glowPulse = true
            }
        }
    }

    private var tabBarPill: some View {
        HStack(spacing: 2) {
            ForEach(items) { item in
                tabButton(item)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .whoopleClearGlassCapsule(interactive: true)
    }

    private func tabButton(_ item: Item) -> some View {
        let selected = selectedTab == item.tag
        return Button {
            if selected { onReselect(item.tag) }
            else { withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) { selectedTab = item.tag } }
        } label: {
            VStack(spacing: 3) {
                Image(systemName: item.icon)
                    .font(.system(size: 18, weight: .regular))
                    .symbolRenderingMode(.monochrome)
                Text(item.title)
                    .font(WhoopType.tab())
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(
                selected
                    ? (colorScheme == .dark ? Color.white : WhoopleRestylePalette.ink)
                    : WhoopleRestylePalette.secondaryText(colorScheme)
            )
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .padding(.horizontal, 6)
            .background {
                if selected {
                    Capsule(style: .continuous)
                        .fill(WhoopleRestylePalette.tabSelectedPill(colorScheme))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .animation(.spring(response: 0.32, dampingFraction: 0.78), value: selected)
    }

    private var plusButton: some View {
        Button(action: onPlus) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(glowPulse ? 0.95 : 0.78), lineWidth: 3)
                    .frame(width: 62, height: 62)
                    .blur(radius: 1.5)
                Circle()
                    .fill(Color.white)
                    .frame(width: 56, height: 56)
                    .shadow(color: Color.white.opacity(0.65), radius: glowPulse ? 14 : 10, y: 2)
                    .shadow(color: WhoopleRestylePalette.accentCyan.opacity(0.25), radius: 8, y: 4)
                Image(systemName: "plus")
                    .font(.system(size: 26, weight: .medium))
                    .foregroundStyle(WhoopleRestylePalette.accentCyan)
                    .rotationEffect(.degrees(quickAddOpen ? 45 : 0))
            }
            .frame(width: 56, height: 56)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(quickAddOpen ? "Close quick add" : "Quick add")
    }
}

// MARK: - Tab scaffold (hero + cream sheet)

/// Shared Whoople tab layout: grainy hero header, optional glass hero rows, scrollable cream sheet body.
struct WhoopleRestyleTabScaffold<Hero: View, Sheet: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.whoopleTabBarBottomInset) private var tabBarInset
    var title: LocalizedStringKey
    var sheetFraction: CGFloat = 0.46
    /// When true, uses a stronger bottom mask (Health and Insights only).
    var strongTabBarMask: Bool = false
    /// When false, the cream sheet grows to fill the tab (compact hero band only).
    var reserveHeroBand: Bool = true
    /// Title + hero stacked above the sheet with ~10pt gap (Health, Insights). Avoids a large empty hero band.
    var usesStackedHeroSheet: Bool = false
    private var hero: () -> Hero
    private var sheet: () -> Sheet

    @AppStorage("whoople.insights.scrollToken") private var insightsScrollToken = 0

    init(
        title: LocalizedStringKey,
        sheetFraction: CGFloat = 0.46,
        strongTabBarMask: Bool = false,
        reserveHeroBand: Bool = true,
        usesStackedHeroSheet: Bool = false,
        @ViewBuilder hero: @escaping () -> Hero,
        @ViewBuilder sheet: @escaping () -> Sheet
    ) {
        self.title = title
        self.sheetFraction = sheetFraction
        self.strongTabBarMask = strongTabBarMask
        self.reserveHeroBand = reserveHeroBand
        self.usesStackedHeroSheet = usesStackedHeroSheet
        self.hero = hero
        self.sheet = sheet
    }

    var body: some View {
        Group {
            if usesStackedHeroSheet {
                stackedHeroSheetBody
            } else {
                overlayHeroSheetBody
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(WhoopleRestylePalette.canvasBackground(colorScheme).ignoresSafeArea())
        .overlay(alignment: .bottom) {
            WhoopleBottomContainerBleed(
                fill: WhoopleRestylePalette.sheetBackground(colorScheme)
            )
        }
        .modifier(WhoopleTabScaffoldBarVeil(strong: strongTabBarMask))
        .toolbar(.hidden, for: .navigationBar)
    }

    private var stackedHeroSheetBody: some View {
        ZStack(alignment: .top) {
            WhoopleRestylePalette.canvasBackground(colorScheme).ignoresSafeArea()
            VStack(spacing: 0) {
                WhoopleHeroBackground()
                    .frame(height: 380)
                    .frame(maxWidth: .infinity)
                    .ignoresSafeArea(edges: .top)
                Spacer(minLength: 0)
            }
            VStack(spacing: WhoopleRestyleLayout.cardStackSpacing) {
                Text(title)
                    .font(WhoopType.title(28))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 4)

                hero()
                    .padding(.horizontal, 14)

                WhoopleCreamSheet(topPadding: 12) {
                    scaffoldScrollSheet
                }
                .frame(maxHeight: .infinity)
                .ignoresSafeArea(.container, edges: .bottom)
            }
        }
    }

    private var overlayHeroSheetBody: some View {
        GeometryReader { geo in
            let titleBlock: CGFloat = 52
            let sheetHeight: CGFloat = {
                if reserveHeroBand {
                    return max(300, geo.size.height * sheetFraction)
                }
                return max(320, geo.size.height - titleBlock - tabBarInset)
            }()
            ZStack(alignment: .top) {
                WhoopleRestylePalette.canvasBackground(colorScheme).ignoresSafeArea()
                VStack(spacing: 0) {
                    WhoopleHeroBackground()
                        .frame(height: min(geo.size.height * (reserveHeroBand ? 0.38 : 0.48), 400))
                        .frame(maxWidth: .infinity)
                        .ignoresSafeArea(edges: .top)
                    Spacer(minLength: 0)
                }

                VStack(spacing: 0) {
                    Text(title)
                        .font(WhoopType.title(28))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 20)
                        .padding(.top, 8)
                        .padding(.bottom, 12)

                    hero()
                        .padding(.horizontal, 14)

                    if reserveHeroBand {
                        Spacer(minLength: sheetHeight + tabBarInset)
                    }
                }

                VStack {
                    Spacer(minLength: reserveHeroBand ? 0 : titleBlock)
                    WhoopleCreamSheet {
                        scaffoldScrollSheet
                    }
                    .frame(height: sheetHeight)
                    .ignoresSafeArea(.container, edges: .bottom)
                }
            }
        }
    }

    private var scaffoldScrollSheet: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: WhoopleRestyleLayout.cardStackSpacing) {
                    sheet()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollIndicators(.hidden)
            .onAppear { performPendingInsightsScroll(using: proxy) }
            .onChange(of: insightsScrollToken) { _, _ in
                performPendingInsightsScroll(using: proxy)
            }
        }
        .modifier(WhoopleTabScaffoldScrollClearance(strong: strongTabBarMask))
    }

    private func performPendingInsightsScroll(using proxy: ScrollViewProxy) {
        guard let anchor = WhoopleInsightsNavigation.consumePendingTarget() else { return }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 150_000_000)
            withAnimation(.easeOut(duration: 0.45)) {
                proxy.scrollTo(anchor, anchor: .top)
            }
        }
    }
}

private struct WhoopleTabScaffoldScrollClearance: ViewModifier {
    var strong: Bool
    func body(content: Content) -> some View {
        if strong {
            content.whoopleScrollTabBarStrongOverlayClearance()
        } else {
            content.whoopleScrollTabBarOverlayClearance()
        }
    }
}

private struct WhoopleTabScaffoldBarVeil: ViewModifier {
    var strong: Bool
    func body(content: Content) -> some View {
        if strong {
            content.whoopleTabBarStrongContentVeil()
        } else {
            content.whoopleTabBarContentVeil()
        }
    }
}

/// Rounded card surface on the cream sheet (light and dark variants).
struct WhoopleCreamCard<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    private var content: () -> Content

    init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    var body: some View {
        content()
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color.white.opacity(colorScheme == .dark ? 0.07 : 0.55))
                    .overlay(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .stroke(
                                colorScheme == .dark
                                    ? WhoopleRestylePalette.glassBorder(colorScheme).opacity(0.35)
                                    : WhoopleRestyleLayout.sheetCardBorder,
                                lineWidth: 1
                            )
                    )
            )
    }
}

enum WhoopleRestyleCopy {
    static let noData = "No data"

    static func title(_ scheme: ColorScheme) -> Color { WhoopleRestylePalette.primaryText(scheme) }
    static func body(_ scheme: ColorScheme) -> Color { WhoopleRestylePalette.secondaryText(scheme) }
    static func caps(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.72) : WhoopleRestylePalette.secondary
    }
}

extension View {
    /// Settings and other non-Health scroll roots above the floating tab bar (92pt).
    func whoopleScrollFloatingTabBarClearance() -> some View {
        contentMargins(.bottom, 92, for: .scrollContent)
    }
}

#endif