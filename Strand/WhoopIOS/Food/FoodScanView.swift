#if os(iOS)
import SwiftUI
import FoodLog
import StrandDesign

/// The capture result: the frozen photo, a scan ring while recognition runs, then frosted labels
/// pinned to each food and a bottom sheet (items found, carbs/sugar/net carbs, macro bar, Adjust/Log).
struct FoodScanView: View {
    let image: UIImage
    let jpeg: Data
    /// Produces the draft. Defaults to the controller's recognizer; DEBUG demos can inject one.
    var makeDraft: ((Data) async -> MealDraftBuilder.Draft)? = nil
    var onClose: () -> Void
    var onLogged: (Meal) -> Void

    @EnvironmentObject private var repo: Repository
    @ObservedObject private var food = FoodLogController.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var motion = NoopMotionState.shared
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(FoodSettingsKeys.mealCarbThreshold) private var carbThreshold = FoodSettingsKeys.mealCarbThresholdDefault

    @State private var phase: Phase = .scanning
    @State private var items: [MealItem] = []
    @State private var pinsShown = false
    @State private var showAdjust = false
    @State private var saving = false
    private let capturedAt = Date()

    enum Phase { case scanning, result }

    private let sheetHeight: CGFloat = 372

    var body: some View {
        GeometryReader { geo in
            let photoHeight = geo.size.height - sheetHeight + FoodStyle.cardRadius + geo.safeAreaInsets.bottom + geo.safeAreaInsets.top
            let photoSize = CGSize(width: geo.size.width, height: max(200, photoHeight))
            ZStack(alignment: .top) {
                Color.black.ignoresSafeArea()
                photoLayer(size: photoSize)
                    .frame(width: photoSize.width, height: photoSize.height)
                    .clipped()
                    .ignoresSafeArea(edges: .top)
                topBar.padding(.horizontal, 16).padding(.top, 6)
                VStack { Spacer(); sheet.frame(height: sheetHeight) }
                    .ignoresSafeArea(edges: .bottom)
            }
        }
        .preferredColorScheme(nil)
        .task { await runRecognition() }
        .sheet(isPresented: $showAdjust) {
            FoodAdjustView(items: $items, table: food.table)
                .presentationDetents([.large])
                .presentationCornerRadius(FoodStyle.cardRadius)
        }
    }

    // MARK: Photo + overlays

    private func photoLayer(size: CGSize) -> some View {
        ZStack(alignment: .topLeading) {
            Image(uiImage: image).resizable().scaledToFill()
                .frame(width: size.width, height: size.height)
            if phase == .scanning {
                Color.black.opacity(0.25)
                scanRing(size: size)
            } else {
                LinearGradient(colors: [.black.opacity(0.35), .clear, .clear, .black.opacity(0.25)],
                               startPoint: .top, endPoint: .bottom)
                pins(in: size)
            }
        }
        .frame(width: size.width, height: size.height)
    }

    private func scanRing(size: CGSize) -> some View {
        let d = min(size.width, size.height) * 0.9
        // Driven by a timeline (not a repeatForever animation) so the ring can never drift with layout.
        return ZStack {
            // Draw the resting rings with no timeline. A paused clock still costs the render server.
            if motion.poseStill(reduceMotion) {
                scanRings(diameter: d, time: 0, still: true)
            } else {
                TimelineView(.animation(minimumInterval: 1 / 60)) { ctx in
                    scanRings(diameter: d, time: ctx.date.timeIntervalSinceReferenceDate, still: false)
                }
            }
            Text("Finding foods…")
                .font(WhoopType.labelCaps()).tracking(WhoopType.labelTracking)
                .foregroundStyle(.white)
                .padding(.horizontal, 14).padding(.vertical, 8)
                .modifier(FoodScanFrostedCapsule())
        }
        .frame(width: size.width, height: size.height)
        .accessibilityLabel("Finding foods in the photo")
    }

    private func scanRings(diameter: CGFloat, time: TimeInterval, still: Bool) -> some View {
        ZStack {
            ForEach(0..<2, id: \.self) { i in
                let phase = still ? 0.55 : ((time / 1.6) + Double(i) * 0.5).truncatingRemainder(dividingBy: 1)
                Circle()
                    .stroke(Color.white.opacity(0.85), lineWidth: 2)
                    .frame(width: diameter, height: diameter)
                    .scaleEffect(0.15 + phase * 1.0)
                    .opacity(still ? 0.6 : 0.9 * (1 - phase))
            }
        }
    }

    /// Maps a normalized image point (origin top-left) to the aspect-filled frame.
    private func viewPoint(_ p: NormalizedPoint, in size: CGSize) -> CGPoint {
        let iw = max(1, image.size.width), ih = max(1, image.size.height)
        let scale = max(size.width / iw, size.height / ih)
        let dw = iw * scale, dh = ih * scale
        return CGPoint(x: (size.width - dw) / 2 + CGFloat(p.x) * dw, y: (size.height - dh) / 2 + CGFloat(p.y) * dh)
    }

    private func pins(in size: CGSize) -> some View {
        let placed = FoodPinLayout.place(items.map { viewPoint($0.pin ?? NormalizedPoint(x: 0.5, y: 0.5), in: size) },
                                         in: size, topInset: 70)
        return ZStack(alignment: .topLeading) {
            ForEach(Array(items.enumerated()), id: \.element.id) { idx, item in
                let dot = placed[idx].dot, label = placed[idx].label
                Path { p in p.move(to: dot); p.addLine(to: label) }
                    .trim(from: 0, to: pinsShown ? 1 : 0)
                    .stroke(Color.white.opacity(0.8), lineWidth: 1)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.35).delay(0.08 * Double(idx)), value: pinsShown)
                Circle().fill(.white)
                    .frame(width: 9, height: 9)
                    .overlay(Circle().stroke(.black.opacity(0.3), lineWidth: 1))
                    .position(dot)
                    .scaleEffect(pinsShown ? 1 : 0.01, anchor: .center)
                FoodGlassLabel(item: item)
                    .position(label)
                    .scaleEffect(pinsShown ? 1 : 0.6)
                    .opacity(pinsShown ? 1 : 0)
                    .animation(reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.58).delay(0.1 + 0.08 * Double(idx)),
                               value: pinsShown)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    private var topBar: some View {
        HStack {
            Button(action: onClose) {
                Image(systemName: "xmark").font(.system(size: 15, weight: .bold)).foregroundStyle(.white)
                    .frame(width: 38, height: 38)
                    .modifier(FoodScanFrostedCircle())
            }
            .accessibilityLabel("Close")
            Spacer()
            Text(MealType.from(date: capturedAt).title.uppercased())
                .font(WhoopType.labelCaps()).tracking(WhoopType.labelTracking).foregroundStyle(.white)
                .padding(.horizontal, 12).padding(.vertical, 8)
                .modifier(FoodScanFrostedCapsule())
        }
    }

    // MARK: Sheet

    private var totals: Nutrients { Nutrients.sum(items.map(\.nutrients)) }
    private var totalGrams: Double { items.reduce(0) { $0 + $1.grams } }
    private var overThreshold: Bool { carbThreshold > 0 && totals.carbs > carbThreshold }

    private var sheet: some View {
        VStack(alignment: .leading, spacing: 16) {
            Capsule().fill(WhoopleApexTheme.secondary(colorScheme).opacity(0.35)).frame(width: 40, height: 5).frame(maxWidth: .infinity)
            if phase == .scanning {
                Spacer()
                HStack(spacing: 10) {
                    ProgressView().tint(WhoopleApexTheme.primary(colorScheme))
                    Text("Recognizing on this iPhone").font(WhoopType.body(15)).foregroundStyle(WhoopleApexTheme.secondary(colorScheme))
                }
                .frame(maxWidth: .infinity)
                Spacer()
            } else if items.isEmpty {
                emptyResult
            } else {
                HStack(alignment: .firstTextBaseline) {
                    Text("\(items.count) \(items.count == 1 ? "ITEM" : "ITEMS") FOUND")
                        .font(WhoopType.labelCaps(13)).tracking(WhoopType.labelTracking)
                        .foregroundStyle(WhoopleApexTheme.primary(colorScheme))
                    Text("\(Int(totalGrams.rounded())) g")
                        .font(WhoopType.labelCaps(13)).foregroundStyle(WhoopIOSDesign.textSecondary)
                    Spacer()
                    if overThreshold { FoodCarbFlag(threshold: carbThreshold) }
                }
                FoodMacroLead(n: totals, size: 34)
                FoodMacroSplitBar(n: totals)
                Spacer(minLength: 0)
                actionButtons
            }
        }
        .padding(.horizontal, 22).padding(.top, 10).padding(.bottom, 34)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: FoodStyle.cardRadius, topTrailingRadius: FoodStyle.cardRadius,
                                   style: .continuous)
                .fill(WhoopleApexTheme.card(colorScheme))
                .shadow(color: .black.opacity(0.5), radius: 20, y: -4)
        )
        .offset(y: phase == .result || reduceMotion ? 0 : 40)
        .animation(reduceMotion ? nil : WhoopIOSDesign.sheetSpring, value: phase)
    }

    private var emptyResult: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("No foods recognized").font(WhoopType.title(20)).foregroundStyle(WhoopleApexTheme.primary(colorScheme))
            Text("Search the food list or add items by hand. Nothing leaves this iPhone.")
                .font(WhoopType.body(14)).foregroundStyle(WhoopleApexTheme.secondary(colorScheme))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button { showAdjust = true } label: {
                Label("Add foods", systemImage: "magnifyingglass")
                    .font(WhoopType.cardTitle(16)).foregroundStyle(.black)
                    .frame(maxWidth: .infinity).frame(height: 52)
                    .background(Capsule().fill(.white))
            }
            .buttonStyle(.plain)
        }
    }

    private var actionButtons: some View {
        HStack(spacing: 12) {
            Button { showAdjust = true } label: {
                Text("Adjust").font(WhoopType.cardTitle(16)).foregroundStyle(WhoopleApexTheme.primary(colorScheme))
                    .frame(maxWidth: .infinity).frame(height: 52)
                    .background(Capsule().fill(WhoopleApexTheme.stone))
            }
            .buttonStyle(.plain)
            Button { Task { await log() } } label: {
                HStack(spacing: 8) {
                    if saving { ProgressView().tint(.black) }
                    Text("Log meal").font(WhoopType.cardTitle(16))
                }
                .foregroundStyle(colorScheme == .dark ? WhoopleApexTheme.ink : Color.white)
                .frame(maxWidth: .infinity).frame(height: 52)
                .background(Capsule().fill(colorScheme == .dark ? Color.white : WhoopleApexTheme.ink))
            }
            .buttonStyle(.plain)
            .disabled(saving || items.isEmpty)
        }
    }

    // MARK: Actions

    private func runRecognition() async {
        guard phase == .scanning else { return }
        let started = Date()
        let draft = await (makeDraft ?? food.draft(for:))(jpeg)
        // Let the scan ring complete at least one sweep so the result never "pops" jarringly.
        let minVisible: TimeInterval = reduceMotion ? 0.2 : 1.4
        let elapsed = Date().timeIntervalSince(started)
        if elapsed < minVisible { try? await Task.sleep(nanoseconds: UInt64((minVisible - elapsed) * 1e9)) }
        items = draft.items
        phase = .result
        try? await Task.sleep(nanoseconds: 150_000_000)
        pinsShown = true
    }

    private func log() async {
        saving = true
        let meal = Meal(date: capturedAt, items: items)
        let saved = await food.log(meal, photoJPEG: jpeg, repo: repo)
        saving = false
        if let saved { onLogged(saved) }
    }
}

/// Stacked capsule showing the carbs / protein / fat share of the meal's macro grams.
struct FoodMacroSplitBar: View {
    let n: Nutrients
    var body: some View {
        let s = MacroSplit(n)
        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { geo in
                HStack(spacing: 3) {
                    seg(s.carbs, FoodStyle.carbs, geo.size.width)
                    seg(s.protein, WhoopIOSDesign.textBody, geo.size.width)
                    seg(s.fat, WhoopIOSDesign.textTertiary, geo.size.width)
                }
            }
            .frame(height: 8)
            HStack(spacing: 14) {
                legend("Carbs", s.carbs, FoodStyle.carbs)
                legend("Protein", s.protein, WhoopIOSDesign.textBody)
                legend("Fat", s.fat, WhoopIOSDesign.textTertiary)
            }
        }
    }
    @ViewBuilder private func seg(_ f: Double, _ c: Color, _ w: CGFloat) -> some View {
        if f > 0 { Capsule().fill(c).frame(width: max(6, (w - 6) * f)) }
    }
    private func legend(_ t: String, _ f: Double, _ c: Color) -> some View {
        HStack(spacing: 5) {
            Circle().fill(c).frame(width: 6, height: 6)
            Text("\(t) \(Int((f * 100).rounded()))%").font(WhoopType.caption(11)).foregroundStyle(WhoopIOSDesign.textSecondary)
        }
    }
}

/// Places each label above its food (alternating left/right) and keeps labels on-screen and apart.
enum FoodPinLayout {
    struct Placement { let dot: CGPoint; let label: CGPoint }

    static func place(_ dots: [CGPoint], in size: CGSize, topInset: CGFloat) -> [Placement] {
        var used: [CGRect] = []
        let labelSize = CGSize(width: 150, height: 40)
        return dots.enumerated().map { i, raw in
            let dot = CGPoint(x: min(max(raw.x, 24), size.width - 24), y: min(max(raw.y, topInset + 60), size.height - 30))
            let dx: CGFloat = (dot.x > size.width / 2) ? -36 : 36
            var center = CGPoint(x: dot.x + dx, y: dot.y - 58)
            center.x = min(max(center.x, labelSize.width / 2 + 10), size.width - labelSize.width / 2 - 10)
            center.y = max(center.y, topInset + labelSize.height / 2)
            var rect = CGRect(x: center.x - labelSize.width / 2, y: center.y - labelSize.height / 2,
                              width: labelSize.width, height: labelSize.height)
            var tries = 0
            while used.contains(where: { $0.intersects(rect) }) && tries < 6 {
                rect.origin.y += labelSize.height + 6
                tries += 1
            }
            used.append(rect)
            _ = i
            return Placement(dot: dot, label: CGPoint(x: rect.midX, y: rect.midY))
        }
    }
}

private struct FoodScanFrostedCapsule: ViewModifier {
    @Environment(\.whoopleRestyleActive) private var whoopleRestyleActive

    func body(content: Content) -> some View {
        Group {
            if whoopleRestyleActive {
                content.background(Capsule().fill(Color.white.opacity(0.15)))
            } else {
                content
                    .background(.ultraThinMaterial, in: Capsule())
                    .environment(\.colorScheme, .dark)
            }
        }
    }
}

private struct FoodScanFrostedCircle: ViewModifier {
    @Environment(\.whoopleRestyleActive) private var whoopleRestyleActive

    func body(content: Content) -> some View {
        Group {
            if whoopleRestyleActive {
                content.background(Circle().fill(Color.white.opacity(0.15)))
            } else {
                content
                    .background(.ultraThinMaterial, in: Circle())
                    .environment(\.colorScheme, .dark)
            }
        }
    }
}
#endif
