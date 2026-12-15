#if os(iOS)
import SwiftUI
import StrandDesign

/// Breathwork intro (Mobbin 104) → existing BreathingView session.
struct WhoopBreathworkView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.whoopleRestyleActive) private var whoopleRestyleActive
    @State private var startSession = false

    var body: some View {
        Group {
            if whoopleRestyleActive {
                WhooplePushPageShell(contextLine: "BREATHWORK") { breathworkContent }
            } else {
                ScrollView { breathworkContent }
                    .whoopPageBackground()
                    .navigationTitle("Breathwork")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbarColorScheme(.dark, for: .navigationBar)
            }
        }
        .navigationDestination(isPresented: $startSession) {
            BreathingView()
        }
    }

    private var breathworkContent: some View {
        VStack(spacing: 24) {
            ZStack {
                    Circle()
                        .stroke(WhoopIOSDesign.sleepBlue.opacity(0.35), lineWidth: 2)
                        .frame(width: 180, height: 180)
                    Image(systemName: "figure.mind.and.body")
                        .font(.system(size: 64, weight: .ultraLight))
                        .foregroundStyle(WhoopIOSDesign.sleepBlue)
                }
            .padding(.top, 24)

            if !whoopleRestyleActive {
                    Text("BREATHWORK")
                        .font(WhoopType.title(28))
                        .foregroundStyle(WhoopIOSDesign.inkValue(colorScheme, whoople: whoopleRestyleActive))
            }

            Text("Slow your breathing to drop stress and support recovery. Guided sessions use the same breath engine you already have.")
                    .font(WhoopType.body(15))
                    .foregroundStyle(WhoopIOSDesign.inkBody(colorScheme, whoople: whoopleRestyleActive))
                    .multilineTextAlignment(.center)
                .padding(.horizontal, 24)

            WhoopCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("INCREASE ALERTNESS")
                            .font(WhoopType.rowCaps(12))
                            .tracking(0.8)
                            .foregroundStyle(WhoopIOSDesign.inkSecondary(colorScheme, whoople: whoopleRestyleActive))
                        Text("Box breathing · 4 rounds")
                            .font(WhoopType.cardTitle(16))
                            .foregroundStyle(WhoopIOSDesign.inkValue(colorScheme, whoople: whoopleRestyleActive))
                        Text("Inhale 4 · Hold 4 · Exhale 4 · Hold 4")
                            .font(WhoopType.body(14))
                            .foregroundStyle(WhoopIOSDesign.inkBody(colorScheme, whoople: whoopleRestyleActive))
                    }
            }
            .padding(.horizontal, whoopleRestyleActive ? 0 : WhoopIOSDesign.pageMargin)

            Button { startSession = true } label: {
                    Text("START BREATHWORK")
                        .font(WhoopType.labelCaps(14))
                        .tracking(1.2)
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Capsule().fill(Color.white))
                }
            .buttonStyle(.plain)
            .padding(.horizontal, whoopleRestyleActive ? 0 : WhoopIOSDesign.pageMargin)
        }
        .padding(.bottom, whoopleRestyleActive ? 8 : 40)
    }
}

#endif
