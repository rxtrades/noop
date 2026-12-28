#if os(iOS)
import SwiftUI
import FoodLog

/// Food-log look: the Whoople dark palette with larger (28 pt) card radii, pill chips, soft shadows and
/// bold rounded numbers. Carbs/sugar lead everywhere; the only warning colour is amber. No purple/green.
enum FoodStyle {
    static let cardRadius: CGFloat = 28
    static let innerRadius: CGFloat = 20
    static let carbs = WhoopIOSDesign.strainBlue
    static let sugar = WhoopIOSDesign.sleepBlue
    static let netCarbs = Color.white
    static let minor = WhoopIOSDesign.textSecondary
    static let flag = WhoopIOSDesign.stressHigh      // amber, the only alert tint
    static let shadow = Color.black.opacity(0.45)

    static func grams(_ v: Double) -> String {
        v >= 10 || v == 0 ? "\(Int(v.rounded()))" : String(format: "%.1f", v)
    }
}

private struct FoodCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.whoopleRestyleActive) private var whoopleRestyleActive
    var padding: CGFloat

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                Group {
                    if whoopleRestyleActive {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(Color.white.opacity(colorScheme == .dark ? 0.07 : 0.55))
                            .overlay(
                                RoundedRectangle(cornerRadius: 22, style: .continuous)
                                    .stroke(WhoopleRestyleLayout.sheetCardBorder, lineWidth: 1)
                            )
                    } else {
                        RoundedRectangle(cornerRadius: FoodStyle.cardRadius, style: .continuous)
                            .fill(WhoopIOSDesign.card)
                            .overlay(RoundedRectangle(cornerRadius: FoodStyle.cardRadius, style: .continuous)
                                .stroke(Color.white.opacity(0.06), lineWidth: 0.5))
                            .shadow(color: FoodStyle.shadow, radius: 18, x: 0, y: 10)
                    }
                }
            )
    }
}

extension View {
    /// The food card surface: raised dark fill, hairline edge, soft long shadow.
    func foodCard(padding: CGFloat = 18) -> some View {
        modifier(FoodCardModifier(padding: padding))
    }
}

/// Carbs · Sugar · Net carbs, large; protein · fat · kcal underneath, smaller and grey.
struct FoodMacroLead: View {
    let n: Nutrients
    var size: CGFloat = 30

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                lead("CARBS", n.carbs, FoodStyle.carbs)
                lead("SUGAR", n.sugar, FoodStyle.sugar)
                lead("NET CARBS", n.netCarbs, FoodStyle.netCarbs)
            }
            HStack(spacing: 16) {
                minor("Protein", "\(FoodStyle.grams(n.protein)) g")
                minor("Fat", "\(FoodStyle.grams(n.fat)) g")
                minor("Fiber", "\(FoodStyle.grams(n.fiber)) g")
                minor("Energy", "\(Int(n.kcal.rounded())) kcal")
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func lead(_ title: String, _ v: Double, _ tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(WhoopType.caption(10)).tracking(WhoopType.labelTracking)
                .foregroundStyle(WhoopIOSDesign.textSecondary)
                .lineLimit(1).minimumScaleFactor(0.8)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(FoodStyle.grams(v)).font(WhoopType.metric(size)).foregroundStyle(tint)
                    .monospacedDigit().contentTransition(.numericText())
                Text("g").font(WhoopType.cardTitle(14)).foregroundStyle(WhoopIOSDesign.textSecondary)
            }
            .lineLimit(1).minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func minor(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(WhoopType.caption(10)).foregroundStyle(WhoopIOSDesign.textTertiary)
            Text(value).font(WhoopType.rowCaps(13)).foregroundStyle(WhoopIOSDesign.textBody).monospacedDigit()
        }
        .lineLimit(1).minimumScaleFactor(0.8)
    }
}

/// Amber chip for a meal over the per-meal carb threshold.
struct FoodCarbFlag: View {
    let threshold: Double
    var body: some View {
        Label("Over \(Int(threshold)) g carbs", systemImage: "exclamationmark.triangle.fill")
            .font(WhoopType.caption(11))
            .foregroundStyle(FoodStyle.flag)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(Capsule().fill(FoodStyle.flag.opacity(0.16)))
            .overlay(Capsule().stroke(FoodStyle.flag.opacity(0.35), lineWidth: 0.5))
            .lineLimit(1)
            .fixedSize()
    }
}

/// A pill-shaped progress bar that draws in from the left on appear (instant with Reduce Motion).
struct FoodPillBar: View {
    let fraction: Double     // 0...1 (values over 1 are clamped; overflow is shown in the label)
    let tint: Color
    var height: CGFloat = 10
    var delay: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(WhoopIOSDesign.ringTrack)
                Capsule().fill(tint)
                    .frame(width: max(height, geo.size.width * min(1, max(0, fraction)) * (shown ? 1 : 0)))
                    .opacity(fraction > 0 ? 1 : 0)
            }
        }
        .frame(height: height)
        .onAppear {
            if reduceMotion { shown = true }
            else { withAnimation(.easeOut(duration: 0.9).delay(delay)) { shown = true } }
        }
    }
}

/// Loads a stored meal photo off the main thread (downsampled for the card size).
struct FoodPhoto: View {
    let url: URL?
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            Rectangle().fill(WhoopIOSDesign.cardRaised)
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Image(systemName: "fork.knife").font(.system(size: 22)).foregroundStyle(WhoopIOSDesign.textTertiary)
            }
        }
        .clipped()
        .task(id: url) {
            guard let url else { image = nil; return }
            image = await Task.detached(priority: .userInitiated) { () -> UIImage? in
                guard let data = try? Data(contentsOf: url) else { return nil }
                guard let full = UIImage(data: data) else { return nil }
                let side: CGFloat = 900, scale = min(1, side / max(full.size.width, full.size.height))
                return full.preparingThumbnail(of: CGSize(width: full.size.width * scale, height: full.size.height * scale)) ?? full
            }.value
        }
    }
}

/// Frosted-glass food label: name, grams, carbs.
struct FoodGlassLabel: View {
    let item: MealItem
    @Environment(\.whoopleRestyleActive) private var whoopleRestyleActive

    var body: some View {
        Group {
            if whoopleRestyleActive {
                labelContent
                    .background(Capsule().fill(Color.white.opacity(0.15)))
                    .overlay(Capsule().stroke(Color.white.opacity(0.20), lineWidth: 1))
            } else {
                labelContent
                    .background(.ultraThinMaterial, in: Capsule())
                    .environment(\.colorScheme, .dark)
                    .overlay(Capsule().stroke(Color.white.opacity(0.25), lineWidth: 0.5))
                    .shadow(color: .black.opacity(0.35), radius: 8, y: 4)
            }
        }
        .fixedSize()
    }

    private var labelContent: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(item.name).font(.system(size: 13, weight: .semibold)).foregroundStyle(WhoopleRestylePalette.ink).lineLimit(1)
            HStack(spacing: 6) {
                Text("\(Int(item.grams.rounded())) g").foregroundStyle(WhoopIOSDesign.textBody)
                Text("\(FoodStyle.grams(item.nutrients.carbs)) g carbs").foregroundStyle(FoodStyle.carbs)
                    .brightness(0.15)
            }
            .font(.system(size: 11, weight: .semibold, design: .rounded))
            .lineLimit(1)
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
    }
}

/// Small overline header used across the food screens.
struct FoodSectionHeader: View {
    let title: String
    var trailing: String? = nil
    var body: some View {
        HStack {
            Text(title.uppercased()).font(WhoopType.labelCaps()).tracking(WhoopType.labelTracking)
                .foregroundStyle(WhoopIOSDesign.textSecondary)
            Spacer()
            if let trailing { Text(trailing).font(WhoopType.caption()).foregroundStyle(WhoopIOSDesign.textTertiary) }
        }
    }
}
#endif
