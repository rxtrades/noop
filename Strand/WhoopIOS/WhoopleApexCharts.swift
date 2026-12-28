#if os(iOS)
import SwiftUI
import StrandDesign

/// Radial halftone dot dial from the Sleep hero (`sleepHalftoneDial`).
struct WhoopleHalftoneDial: View {
    var size: CGFloat = 114
    var progress: Double = 0.72
    var dark: Bool = false

    var body: some View {
        Canvas { context, canvasSize in
            let cx = canvasSize.width / 2
            let cy = canvasSize.height / 2
            let grid = 11
            let spacing = CGFloat(5.4) * (size / 112)
            let maxDist = (CGFloat(grid) / 2) * spacing
            let fill = dark ? Color(hex: "#A78BFA") : WhoopleApexTheme.ink
            for r in 0..<grid {
                for c in 0..<grid {
                    let dx = (CGFloat(c) - CGFloat(grid - 1) / 2) * spacing
                    let dy = (CGFloat(r) - CGFloat(grid - 1) / 2) * spacing
                    let d = hypot(dx, dy)
                    if d <= maxDist * 0.92 {
                        let rad = max(CGFloat(0.55), 2.25 * (1 - d / (maxDist * 1.05)))
                        let op = max(0.18, 1 - Double(d) / (Double(maxDist) * 1.05))
                        let rect = CGRect(x: cx + dx - rad, y: cy + dy - rad, width: rad * 2, height: rad * 2)
                        context.fill(Path(ellipseIn: rect), with: .color(fill.opacity(op)))
                    }
                }
            }
            let ringR = size / 2 - 5
            let track = dark ? Color.white.opacity(0.12) : Color.black.opacity(0.10)
            var trackPath = Path()
            trackPath.addArc(center: CGPoint(x: cx, y: cy), radius: ringR, startAngle: .degrees(0), endAngle: .degrees(360), clockwise: false)
            context.stroke(trackPath, with: .color(track), style: StrokeStyle(lineWidth: 5.5, lineCap: .round))
            var arc = Path()
            arc.addArc(
                center: CGPoint(x: cx, y: cy),
                radius: ringR,
                startAngle: .degrees(-90),
                endAngle: .degrees(-90 + 360 * min(1, max(0, progress))),
                clockwise: false
            )
            context.stroke(arc, with: .color(fill), style: StrokeStyle(lineWidth: 5.5, lineCap: .round))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// 48-tick ring around the circular Scan button.
struct WhoopleScanTickRing: View {
    var size: CGFloat = 112
    var dark: Bool = false

    var body: some View {
        Canvas { context, canvasSize in
            let cx = canvasSize.width / 2
            let cy = canvasSize.height / 2
            for i in 0..<48 {
                let a = (Double(i) / 48) * Double.pi * 2
                let major = i % 4 == 0
                let r1 = size / 2 - (major ? 9 : 6)
                let r2 = size / 2 - 1
                var path = Path()
                path.move(to: CGPoint(x: cx + CGFloat(cos(a)) * r1, y: cy + CGFloat(sin(a)) * r1))
                path.addLine(to: CGPoint(x: cx + CGFloat(cos(a)) * r2, y: cy + CGFloat(sin(a)) * r2))
                let stroke: Color = {
                    if dark {
                        return major ? Color.white.opacity(0.7) : Color.white.opacity(0.28)
                    }
                    return major ? Color.black.opacity(0.45) : Color.black.opacity(0.18)
                }()
                context.stroke(path, with: .color(stroke), style: StrokeStyle(lineWidth: major ? 1.5 : 1, lineCap: .round))
            }
        }
        .frame(width: size, height: size)
        .allowsHitTesting(false)
    }
}

struct WhoopleScanButton: View {
    var dark: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                WhoopleScanTickRing(size: 112, dark: dark)
                VStack(spacing: 5) {
                    Image(systemName: "viewfinder")
                        .font(.system(size: 18, weight: .semibold))
                    Text("Scan")
                        .font(.system(size: 12.5, weight: .bold))
                }
                .foregroundStyle(dark ? WhoopleApexTheme.ink : Color.white)
                .frame(width: 82, height: 82)
                .background(Circle().fill(dark ? Color.white : WhoopleApexTheme.ink))
                .shadow(color: dark ? Color.white.opacity(0.22) : Color.black.opacity(0.22), radius: 10, y: 6)
            }
            .frame(width: 114, height: 114)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Scan meal")
    }
}

/// Wavy dotted timeline with a coral (light) or white (dark) active node.
struct WhoopleWavyTimeline: View {
    var dark: Bool = false
    var activeIdx: Int = 0

    var body: some View {
        Canvas { context, size in
            let n = 58
            let activePos = [0.24, 0.48, 0.72, 0.88][min(max(activeIdx, 0), 3)]
            var points: [(CGFloat, CGFloat, Double)] = []
            for i in 0..<n {
                let t = Double(i) / Double(n - 1)
                let x = 8 + CGFloat(t) * (size.width - 16)
                let y = 38 - sin(t * Double.pi * 1.32 - 0.35) * 20 - t * 6
                points.append((x, CGFloat(y), t))
            }
            var baseline = Path()
            baseline.move(to: CGPoint(x: 8, y: min(size.height - 4, 54)))
            baseline.addLine(to: CGPoint(x: size.width - 8, y: min(size.height - 4, 54)))
            context.stroke(baseline, with: .color(dark ? Color.white.opacity(0.08) : Color.black.opacity(0.06)), lineWidth: 1)

            for p in points {
                let isBefore = p.2 <= activePos
                let fill: Color
                if dark {
                    if p.2 < 0.28 { fill = WhoopleApexTheme.neonCyan }
                    else if p.2 < 0.54 { fill = WhoopleApexTheme.neonViolet }
                    else if p.2 < 0.78 { fill = WhoopleApexTheme.neonPink }
                    else { fill = WhoopleApexTheme.neonAmber }
                } else {
                    fill = isBefore ? Color(hex: "#18181B") : Color.black.opacity(0.28)
                }
                let r: CGFloat = dark ? (isBefore ? 2.6 : 1.9) : (isBefore ? 2.2 : 1.5)
                let op = dark ? (isBefore ? 1.0 : 0.65) : 1.0
                let rect = CGRect(x: p.0 - r, y: p.1 - r, width: r * 2, height: r * 2)
                context.fill(Path(ellipseIn: rect), with: .color(fill.opacity(op)))
            }

            let idx = Int((activePos * Double(n - 1)).rounded())
            let active = points[min(max(idx, 0), points.count - 1)]
            if dark {
                context.fill(Path(ellipseIn: CGRect(x: active.0 - 11, y: active.1 - 11, width: 22, height: 22)), with: .color(WhoopleApexTheme.neonViolet.opacity(0.35)))
                context.fill(Path(ellipseIn: CGRect(x: active.0 - 5.5, y: active.1 - 5.5, width: 11, height: 11)), with: .color(.white))
            } else {
                context.fill(Path(ellipseIn: CGRect(x: active.0 - 10, y: active.1 - 10, width: 20, height: 20)), with: .color(.white))
                context.stroke(Path(ellipseIn: CGRect(x: active.0 - 10, y: active.1 - 10, width: 20, height: 20)), with: .color(Color.black.opacity(0.12)), lineWidth: 1)
                context.fill(Path(ellipseIn: CGRect(x: active.0 - 4.8, y: active.1 - 4.8, width: 9.6, height: 9.6)), with: .color(WhoopleApexTheme.coral))
            }
        }
        .frame(height: 58)
        .accessibilityHidden(true)
    }
}

/// Dotted recovery / glucose curve with a coral active dot and rose or neon wash.
struct WhoopleDottedCurve: View {
    var values: [Double]
    var dark: Bool = false
    var neon: Bool = false

    var body: some View {
        Canvas { context, size in
            guard values.count >= 2 else { return }
            let minV = values.min() ?? 0
            let maxV = values.max() ?? 1
            let span = max(maxV - minV, 1)
            func point(_ i: Int) -> CGPoint {
                let t = CGFloat(i) / CGFloat(values.count - 1)
                let x = 18 + t * (size.width - 36)
                let norm = (values[i] - minV) / span
                let y = 18 + (1 - CGFloat(norm)) * (size.height - 48)
                return CGPoint(x: x, y: y)
            }
            var line = Path()
            line.move(to: point(0))
            for i in 1..<values.count {
                let prev = point(i - 1)
                let cur = point(i)
                let mid = CGPoint(x: (prev.x + cur.x) / 2, y: (prev.y + cur.y) / 2)
                line.addQuadCurve(to: mid, control: prev)
                line.addQuadCurve(to: cur, control: cur)
            }
            var fill = line
            fill.addLine(to: CGPoint(x: point(values.count - 1).x, y: size.height - 8))
            fill.addLine(to: CGPoint(x: point(0).x, y: size.height - 8))
            fill.closeSubpath()
            if neon {
                context.fill(fill, with: .linearGradient(
                    Gradient(colors: [
                        WhoopleApexTheme.neonPink.opacity(0.52),
                        WhoopleApexTheme.neonViolet.opacity(0.22),
                        Color.clear,
                    ]),
                    startPoint: CGPoint(x: 0, y: 0),
                    endPoint: CGPoint(x: 0, y: size.height)
                ))
            } else {
                context.fill(fill, with: .linearGradient(
                    Gradient(colors: [WhoopleApexTheme.coral.opacity(0.16), WhoopleApexTheme.coral.opacity(0.01)]),
                    startPoint: CGPoint(x: 0, y: 0),
                    endPoint: CGPoint(x: 0, y: size.height)
                ))
            }
            context.stroke(
                line,
                with: .color(dark ? Color.white : WhoopleApexTheme.ink),
                style: StrokeStyle(lineWidth: 2.4, lineCap: .round, dash: [2.5, 6.5])
            )
            for i in 0..<(values.count - 1) {
                let p = point(i)
                let color: Color = neon
                    ? (i == 0 ? Color(hex: "#C084FC") : (i == values.count / 2 ? Color(hex: "#F472B6") : .white))
                    : WhoopleApexTheme.ink
                context.fill(Path(ellipseIn: CGRect(x: p.x - 5.5, y: p.y - 5.5, width: 11, height: 11)), with: .color(color))
            }
            let last = point(values.count - 1)
            var pin = Path()
            pin.move(to: CGPoint(x: last.x, y: 16))
            pin.addLine(to: CGPoint(x: last.x, y: size.height - 16))
            context.stroke(pin, with: .color((neon ? Color(hex: "#F472B6") : WhoopleApexTheme.coral).opacity(0.55)), lineWidth: 1.4)
            context.fill(Path(ellipseIn: CGRect(x: last.x - 10.5, y: last.y - 10.5, width: 21, height: 21)), with: .color(WhoopleApexTheme.coral.opacity(0.22)))
            context.fill(Path(ellipseIn: CGRect(x: last.x - 6, y: last.y - 6, width: 12, height: 12)), with: .color(WhoopleApexTheme.coral))
        }
        .frame(height: dark || neon ? 164 : 142)
    }
}

/// Bedtime Cost ruler with a coral pin.
struct WhoopleBedtimeRuler: View {
    var pinFraction: Double = 0.32

    var body: some View {
        Canvas { context, size in
            for i in 0...30 {
                let x = 14 + CGFloat(i) * ((size.width - 28) / 30)
                let major = i % 5 == 0
                let h: CGFloat = major ? 24 : 13
                var tick = Path()
                tick.move(to: CGPoint(x: x, y: 38 - h))
                tick.addLine(to: CGPoint(x: x, y: 38))
                context.stroke(
                    tick,
                    with: .color(major ? WhoopleApexTheme.ink : Color(hex: "#A6A39B")),
                    style: StrokeStyle(lineWidth: major ? 1.8 : 1.1, lineCap: .round)
                )
            }
            let pinX = 14 + CGFloat(pinFraction) * (size.width - 28)
            var pin = Path()
            pin.move(to: CGPoint(x: pinX, y: 6))
            pin.addLine(to: CGPoint(x: pinX, y: 38))
            context.stroke(pin, with: .color(WhoopleApexTheme.coral), lineWidth: 2.2)
            context.fill(Path(ellipseIn: CGRect(x: pinX - 4.5, y: 1.5, width: 9, height: 9)), with: .color(WhoopleApexTheme.coral))
        }
        .frame(height: 62)
        .overlay(alignment: .bottom) {
            HStack {
                Text("10"); Spacer(); Text("11"); Spacer()
                Text("11:30").foregroundStyle(WhoopleApexTheme.coral).fontWeight(.bold)
                Spacer(); Text("1 am"); Spacer(); Text("2"); Spacer(); Text("3")
            }
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundStyle(WhoopleApexTheme.muted)
            .padding(.horizontal, 10)
        }
    }
}

struct WhoopleTriggerCircle: View {
    var active: Bool
    var dark: Bool = false

    var body: some View {
        ZStack {
            if active {
                Circle().fill(dark ? Color.white : WhoopleApexTheme.ink)
            } else {
                Circle()
                    .fill(dark ? Color.white.opacity(0.06) : Color.white)
                    .overlay(
                        Circle().stroke(dark ? Color.white.opacity(0.16) : Color.black.opacity(0.06), lineWidth: 1)
                    )
                Canvas { context, size in
                    let rect = CGRect(origin: .zero, size: size).insetBy(dx: 1, dy: 1)
                    context.clip(to: Path(ellipseIn: rect))
                    var x: CGFloat = -size.height
                    let hatch = dark ? Color.white.opacity(0.38) : Color(hex: "#C5C2BA")
                    while x < size.width + size.height {
                        var line = Path()
                        line.move(to: CGPoint(x: x, y: 0))
                        line.addLine(to: CGPoint(x: x + size.height, y: size.height))
                        context.stroke(line, with: .color(hatch), lineWidth: 2.2)
                        x += 6
                    }
                }
            }
        }
        .frame(width: 102, height: 102)
        .accessibilityHidden(true)
    }
}

struct WhoopleApexMiniDial: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Canvas { context, size in
            let cx = size.width / 2
            let cy = size.height + 50
            let r: CGFloat = 72
            for i in -12...12 {
                let a = (-90 + Double(i) * 3.8) * Double.pi / 180
                let major = i % 4 == 0
                let r1 = r - (major ? 11 : 6)
                var tick = Path()
                tick.move(to: CGPoint(x: cx + CGFloat(cos(a)) * r1, y: cy + CGFloat(sin(a)) * r1))
                tick.addLine(to: CGPoint(x: cx + CGFloat(cos(a)) * r, y: cy + CGFloat(sin(a)) * r))
                context.stroke(
                    tick,
                    with: .color(scheme == .dark ? Color.white.opacity(0.45) : Color.black.opacity(0.38)),
                    style: StrokeStyle(lineWidth: major ? 1.5 : 1, lineCap: .round)
                )
            }
            context.fill(Path(ellipseIn: CGRect(x: cx - 6, y: 14, width: 12, height: 12)), with: .color(WhoopleApexTheme.coral))
        }
    }
}

struct WhoopleAgreementPie: View {
    var agree: Int
    var total: Int = 4

    var body: some View {
        Canvas { context, size in
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let r = min(size.width, size.height) / 2
            context.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .color(Color(hex: "#E5E3DC")))
            let fraction = total == 0 ? 0 : Double(agree) / Double(total)
            var slice = Path()
            slice.move(to: c)
            slice.addArc(center: c, radius: r, startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * fraction), clockwise: false)
            slice.closeSubpath()
            context.fill(slice, with: .color(WhoopleApexTheme.ink))
        }
        .frame(width: 64, height: 64)
    }
}
#endif
