#if os(iOS)
import SwiftUI
import StrandDesign

/// Apex + 20 Questions tokens. Daytime canvas `#EFECE6`, evening canvas `#000000`.
enum WhoopleApexTheme {
    static let stone = Color(hex: "#EFECE6")
    static let ink = Color(hex: "#111111")
    static let muted = Color(hex: "#8A8882")
    static let mutedDot = Color(hex: "#9A9891")
    static let cardLight = Color.white
    static let cardDark = Color(hex: "#111114")
    static let cardDarkRaised = Color(hex: "#16161B")
    static let coral = Color(hex: "#FF3B30")
    static let success = Color(hex: "#16A34A")
    static let successSoft = Color(hex: "#E6F7EE")
    static let neonCyan = Color(hex: "#38BDF8")
    static let neonViolet = Color(hex: "#A855F7")
    static let neonPink = Color(hex: "#EC4899")
    static let neonAmber = Color(hex: "#FB923C")
    static let neonGreen = Color(hex: "#4ADE80")
    static let stoneTile = Color(hex: "#DCD9D1")
    static let hairline = Color(hex: "#111111").opacity(0.05)
    static let cardRadius: CGFloat = 26
    static let rowRadius: CGFloat = 22
    static let sheetRadius: CGFloat = 28

    static func canvas(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? .black : stone
    }

    /// Full-bleed canvas. Light `#EFECE6`, dark `#000000`.
    static func background(_ scheme: ColorScheme) -> Color {
        canvas(scheme)
    }

    static func card(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? cardDark : cardLight
    }

    static func primary(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? .white : ink
    }

    static func secondary(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: "#8E8E98") : muted
    }

    static func cardBorder(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.08) : hairline
    }
}

struct WhoopleApexCanvas: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        WhoopleApexTheme.background(scheme).ignoresSafeArea()
    }
}

struct WhoopleApexCard<Content: View>: View {
    @Environment(\.colorScheme) private var scheme
    var padding: CGFloat = 20
    var radius: CGFloat = WhoopleApexTheme.cardRadius
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(WhoopleApexTheme.card(scheme))
                    .overlay(
                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                            .stroke(WhoopleApexTheme.cardBorder(scheme), lineWidth: 1)
                    )
                    .shadow(color: scheme == .dark ? .clear : Color.black.opacity(0.025), radius: 8, y: 2)
            )
    }
}

struct WhoopleApexTwoTone: View {
    @Environment(\.colorScheme) private var scheme
    var primary: String
    var secondary: String
    var large: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(primary)
                .font(.system(size: large ? 30 : 20, weight: large ? .bold : .semibold))
                .tracking(large ? -0.85 : -0.4)
                .foregroundStyle(WhoopleApexTheme.primary(scheme))
            Text(secondary)
                .font(.system(size: large ? 30 : 20, weight: large ? .semibold : .medium))
                .tracking(large ? -0.85 : -0.4)
                .foregroundStyle(WhoopleApexTheme.secondary(scheme))
        }
    }
}

struct WhoopleApexPageHeader: View {
    @Environment(\.colorScheme) private var scheme
    var title: String
    var trailing: AnyView? = nil

    var body: some View {
        HStack(alignment: .center) {
            Text(title)
                .font(.system(size: 32, weight: .bold))
                .tracking(-0.9)
                .foregroundStyle(WhoopleApexTheme.primary(scheme))
            Spacer()
            if let trailing { trailing }
        }
        .padding(.horizontal, 4)
        .padding(.top, 4)
        .padding(.bottom, 10)
    }
}

struct WhoopleApexPill: View {
    var title: String
    var fill: Color
    var text: Color
    var body: some View {
        Text(title)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(text)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Capsule().fill(fill))
    }
}

struct WhoopleApexQuestionRow: View {
    @Environment(\.colorScheme) private var scheme
    var title: String
    var subtitle: String
    var value: String
    var unit: String? = nil
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 16, weight: .semibold))
                        .tracking(-0.3)
                        .foregroundStyle(WhoopleApexTheme.primary(scheme))
                    Text(subtitle)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(WhoopleApexTheme.secondary(scheme))
                }
                Spacer(minLength: 8)
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(value)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(WhoopleApexTheme.primary(scheme))
                    if let unit {
                        Text(unit)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(WhoopleApexTheme.secondary(scheme))
                    }
                }
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(WhoopleApexTheme.secondary(scheme))
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(scheme == .dark ? Color.white.opacity(0.08) : WhoopleApexTheme.stone))
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: WhoopleApexTheme.rowRadius, style: .continuous)
                    .fill(WhoopleApexTheme.card(scheme))
                    .overlay(
                        RoundedRectangle(cornerRadius: WhoopleApexTheme.rowRadius, style: .continuous)
                            .stroke(WhoopleApexTheme.cardBorder(scheme), lineWidth: 1)
                    )
            )
        }
        .buttonStyle(.plain)
    }
}

/// Rounded-top modal shell used by What Matters and the Question detail screens.
struct WhoopleApexModalShell<Content: View>: View {
    @Environment(\.colorScheme) private var scheme
    var showsDial: Bool = true
    var onClose: () -> Void
    var onPlus: (() -> Void)? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        ZStack(alignment: .top) {
            WhoopleApexTheme.background(scheme)
                .ignoresSafeArea()
            VStack(spacing: 0) {
                Capsule()
                    .fill(scheme == .dark ? Color.white.opacity(0.22) : Color.black.opacity(0.16))
                    .frame(width: 42, height: 5)
                    .padding(.top, 8)
                    .padding(.bottom, 10)
                content()
                if showsDial {
                    WhoopleApexModalDial(onClose: onClose, onPlus: onPlus)
                        .padding(.horizontal, 20)
                        .padding(.bottom, 8)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .clipShape(
                UnevenRoundedRectangle(
                    topLeadingRadius: WhoopleApexTheme.sheetRadius,
                    bottomLeadingRadius: 0,
                    bottomTrailingRadius: 0,
                    topTrailingRadius: WhoopleApexTheme.sheetRadius,
                    style: .continuous
                )
            )
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WhoopleApexTheme.background(scheme).ignoresSafeArea())
        .presentationBackground(WhoopleApexTheme.background(scheme))
    }
}

/// Scheme-aware circular close control used by Apex question sheets.
struct WhoopleApexCloseButton: View {
    @Environment(\.colorScheme) private var scheme
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(scheme == .dark ? Color.white : WhoopleApexTheme.ink)
                .frame(width: 38, height: 38)
                .background(
                    Circle()
                        .fill(scheme == .dark ? Color(hex: "#1C1C1E") : Color.white)
                        .overlay(
                            Circle().stroke(
                                scheme == .dark ? Color.white.opacity(0.14) : WhoopleApexTheme.hairline
                            )
                        )
                )
        }
        .buttonStyle(.plain)
    }
}

struct WhoopleApexModalDial: View {
    @Environment(\.colorScheme) private var scheme
    var onClose: () -> Void
    var onPlus: (() -> Void)?

    var body: some View {
        HStack {
            dialButton("xmark", action: onClose)
            WhoopleApexMiniDial()
                .frame(width: 220, height: 36)
            dialButton("plus", action: { onPlus?() })
        }
        .padding(.top, 10)
    }

    private func dialButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(WhoopleApexTheme.primary(scheme))
                .frame(width: 42, height: 42)
                .background(
                    Circle()
                        .fill(scheme == .dark ? Color(hex: "#1A1A20") : Color.white)
                        .overlay(Circle().stroke(WhoopleApexTheme.cardBorder(scheme), lineWidth: 1))
                )
        }
        .buttonStyle(.plain)
    }
}

/// Floating 5-tab bar: Today, Food, Sleep, Health, Insights. Canvas bleeds through the home indicator.
struct WhoopleApexTabBar: View {
    @Environment(\.colorScheme) private var scheme
    @Binding var selectedTab: Int
    var onReselect: (Int) -> Void

    private struct Item: Identifiable {
        let id: Int
        let tag: Int
        let title: String
        let icon: String
    }

    private let items: [Item] = [
        .init(id: 0, tag: 0, title: "Today", icon: "sun.horizon"),
        .init(id: 1, tag: 5, title: "Food", icon: "circle.circle"),
        .init(id: 2, tag: 6, title: "Sleep", icon: "moon.fill"),
        .init(id: 3, tag: 1, title: "Health", icon: "heart.fill"),
        .init(id: 4, tag: 2, title: "Insights", icon: "circle.grid.3x3.fill"),
    ]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items) { item in
                let selected = selectedTab == item.tag
                Button {
                    if selected { onReselect(item.tag) }
                    else { selectedTab = item.tag }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: item.icon)
                            .font(.system(size: 16, weight: .semibold))
                        Text(item.title)
                            .font(.system(size: 10.5, weight: .semibold))
                    }
                    .foregroundStyle(
                        selected
                            ? WhoopleApexTheme.primary(scheme)
                            : WhoopleApexTheme.secondary(scheme)
                    )
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background {
                        if selected {
                            RoundedRectangle(cornerRadius: 26, style: .continuous)
                                .fill(scheme == .dark ? Color.white.opacity(0.14) : WhoopleApexTheme.stone)
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.title)
            }
        }
        .padding(5)
        .frame(height: 64)
        .background(
            Capsule(style: .continuous)
                .fill(scheme == .dark ? Color(hex: "#1C1C20").opacity(0.92) : Color.white.opacity(0.88))
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(scheme == .dark ? Color.white.opacity(0.10) : Color.black.opacity(0.06), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(scheme == .dark ? 0.6 : 0.06), radius: 16, y: 6)
        )
        .padding(.horizontal, 16)
        .padding(.bottom, 4)
    }
}

struct WhoopleApexTabBarInset: View {
    @Environment(\.colorScheme) private var scheme
    @Binding var selectedTab: Int
    var onReselect: (Int) -> Void

    var body: some View {
        WhoopleApexTabBar(selectedTab: $selectedTab, onReselect: onReselect)
            .padding(.top, 8)
            .frame(maxWidth: .infinity)
            .background(WhoopleApexTheme.background(scheme).ignoresSafeArea(edges: .bottom))
    }
}

extension View {
    func whoopleApexScreen() -> some View {
        modifier(WhoopleApexScreenModifier())
    }

    /// Paint the Apex canvas behind a sheet, including the home-indicator safe area.
    func whoopleApexSheetChrome() -> some View {
        modifier(WhoopleApexSheetChromeModifier())
    }
}

private struct WhoopleApexSheetChromeModifier: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        content
            .background(WhoopleApexTheme.background(scheme).ignoresSafeArea())
            .presentationBackground(WhoopleApexTheme.background(scheme))
    }
}

private struct WhoopleApexScreenModifier: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        content
            .background(WhoopleApexTheme.background(scheme).ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
    }
}
#endif
