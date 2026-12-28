#if os(iOS)
import SwiftUI
import UIKit
import StrandDesign

/// Screen 11: Share card generator with ImageRenderer and the native share sheet.
struct WhoopleApexShareCardView: View {
    var inputs: WhoopleTwentyQuestions.Inputs
    var onClose: () -> Void

    @State private var swatch = 1
    @State private var story = true
    @State private var main: MainNumber = .streak
    @State private var shareImage: UIImage?
    @State private var showShare = false

    enum MainNumber: String, CaseIterable, Identifiable {
        case streak, recovery, sugar, steps
        var id: String { rawValue }
        var label: String { rawValue.capitalized }
    }

    private let swatches: [[Color]] = [
        [Color(hex: "#FACC15"), Color(hex: "#FB923C"), Color(hex: "#EF4444")],
        [Color(hex: "#F472B6"), Color(hex: "#C084FC"), Color(hex: "#FB923C")],
        [Color(hex: "#38BDF8"), Color(hex: "#3B82F6"), Color(hex: "#6366F1")],
        [Color(hex: "#7C3AED"), Color(hex: "#4F46E5"), Color(hex: "#EC4899")],
        [Color(hex: "#A3E635"), Color(hex: "#22C55E"), Color(hex: "#14B8A6")],
        [Color(hex: "#FB7185"), Color(hex: "#A855F7"), Color(hex: "#38BDF8")],
    ]

    var body: some View {
        WhoopleApexModalShell(showsDial: false, onClose: onClose) {
            VStack(spacing: 16) {
                HStack {
                    closeShare
                    Spacer()
                    Text("Share").font(.system(size: 18, weight: .bold)).foregroundStyle(.white)
                    Spacer()
                    Color.clear.frame(width: 38, height: 38)
                }
                cardPreview
                    .frame(width: story ? 308 : 308, height: story ? 434 : 308)
                HStack(spacing: 14) {
                    ForEach(0..<swatches.count, id: \.self) { i in
                        Button { swatch = i } label: {
                            Circle()
                                .fill(LinearGradient(colors: swatches[i], startPoint: .topLeading, endPoint: .bottomTrailing))
                                .frame(width: 46, height: 46)
                                .overlay(Circle().stroke(i == swatch ? Color.white : Color.white.opacity(0.16), lineWidth: i == swatch ? 3 : 2))
                                .shadow(color: i == swatch ? Color(hex: "#F472B6").opacity(0.75) : .clear, radius: 8)
                        }
                        .buttonStyle(.plain)
                    }
                }
                HStack(spacing: 0) {
                    aspectButton("Story", on: story) { story = true }
                    aspectButton("Post", on: !story) { story = false }
                }
                .padding(4)
                .background(Capsule().fill(Color(hex: "#1A1A20")))
                VStack(alignment: .leading, spacing: 9) {
                    Text("Main number")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(Color(hex: "#8E8E98"))
                    HStack(spacing: 8) {
                        ForEach(MainNumber.allCases) { item in
                            Button(item.label) { main = item }
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(main == item ? WhoopleApexTheme.ink : Color(hex: "#D4D4DC"))
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .background(Capsule().fill(main == item ? Color.white : Color(hex: "#222227")))
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Spacer()
                Button {
                    renderAndShare()
                } label: {
                    Label("Share to Instagram, X or elsewhere", systemImage: "square.and.arrow.up")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(WhoopleApexTheme.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(Capsule().fill(Color.white))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 16)
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showShare) {
            if let shareImage {
                WhoopleActivityShareSheet(items: [shareImage])
            }
        }
    }

    private var closeShare: some View {
        Button(action: onClose) {
            Image(systemName: "xmark")
                .foregroundStyle(.white)
                .frame(width: 38, height: 38)
                .background(Circle().fill(Color(hex: "#1C1C21")))
        }
        .buttonStyle(.plain)
    }

    private func aspectButton(_ title: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13.5, weight: on ? .bold : .semibold))
                .foregroundStyle(on ? .white : Color(hex: "#8E8E98"))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(Capsule().fill(on ? Color(hex: "#3A3A44") : Color.clear))
        }
        .buttonStyle(.plain)
    }

    private var cardPreview: some View {
        shareCard
            .background(
                RoundedRectangle(cornerRadius: 36)
                    .fill(LinearGradient(colors: swatches[swatch], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .blur(radius: 28)
                    .opacity(0.45)
                    .padding(-8)
            )
    }

    private var shareCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Whoople")
                Spacer()
                Text(Date.now.formatted(.dateTime.day().month(.wide)))
            }
            .font(.system(size: 13, weight: .bold))
            .opacity(0.85)
            Spacer(minLength: 0)
            WhoopleDotMatrixView(text: mainGlyph, dot: 6.4, gap: 3.0, color: WhoopleApexTheme.ink)
            Text(mainCaption)
                .font(.system(size: 16, weight: .bold))
            Text("\(Int((inputs.recovery ?? 84).rounded()))% Recovery · \(104) mg/dL Glucose")
                .font(.system(size: 13, weight: .semibold))
                .opacity(0.75)
            heatGrid
            HStack {
                footerStat("Sugar", "\(WhoopleFoodFormat.grams(inputs.sugarG ?? 14))g")
                footerStat("Carbs", "\(WhoopleFoodFormat.grams(inputs.carbsG ?? 68))g")
                footerStat("Recovery", "\(Int((inputs.recovery ?? 84).rounded()))%")
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 16).fill(Color.white.opacity(0.32)))
        }
        .foregroundStyle(WhoopleApexTheme.ink)
        .padding(22)
        .background(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(LinearGradient(colors: swatches[swatch], startPoint: .topLeading, endPoint: .bottomTrailing))
        )
    }

    private var mainGlyph: String {
        switch main {
        case .streak: return "7"
        case .recovery: return "\(Int((inputs.recovery ?? 84).rounded()))"
        case .sugar: return WhoopleFoodFormat.grams(inputs.sugarG ?? 14)
        case .steps: return "\(inputs.steps ?? 6140)"
        }
    }

    private var mainCaption: String {
        switch main {
        case .streak: return "low-sugar days in a row"
        case .recovery: return "recovery this morning"
        case .sugar: return "grams of sugar today"
        case .steps: return "steps today"
        }
    }

    private var heatGrid: some View {
        let pattern = [
            0,0,1,1,1,0,1,1,1,0,1,1,1,
            0,1,0,1,1,1,0,1,1,1,0,1,1,
            1,1,1,0,1,1,1,1,0,1,1,1,0,
            0,1,1,1,1,0,1,1,1,1,0,1,1,
            1,0,1,1,0,1,1,0,1,1,1,1,1,
            0,1,1,1,1,1,0,1,1,1,0,1,1,
        ]
        return LazyVGrid(columns: Array(repeating: GridItem(.fixed(14), spacing: 5), count: 13), spacing: 5) {
            ForEach(0..<pattern.count, id: \.self) { i in
                let col = i % 13
                let op = col < 4 ? 0.14 : (pattern[i] == 1 ? 0.92 : 0.22)
                RoundedRectangle(cornerRadius: 3)
                    .fill(WhoopleApexTheme.ink.opacity(op))
                    .frame(width: 14, height: 14)
            }
        }
    }

    private func footerStat(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.system(size: 11, weight: .semibold)).opacity(0.75)
            Text(value).font(.system(size: 16, weight: .heavy))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @MainActor
    private func renderAndShare() {
        let renderer = ImageRenderer(content: shareCard.frame(width: story ? 390 : 390, height: story ? 693 : 390))
        renderer.scale = 3
        shareImage = renderer.uiImage
        showShare = shareImage != nil
    }
}

struct WhoopleActivityShareSheet: UIViewControllerRepresentable {
    var items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
#endif
