#if os(iOS)
import SwiftUI
import StrandDesign

/// Full-screen quick-add overlay (mockup 02): blurred hero, staggered glass rows, coach entry at bottom.
struct WhoopleQuickAddMenu: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding var isOpen: Bool

    var moveBreakDue: Bool = false
    var onMoveBreak: () -> Void
    var onLogMeal: () -> Void
    var onLogWater: () -> Void
    var onAskCoach: () -> Void
    var onDismiss: () -> Void

    @State private var rowsVisible = false
    @State private var coachDraft = ""
    @FocusState private var coachFocused: Bool

    private struct Row: Identifiable {
        let id = UUID()
        let title: LocalizedStringKey
        let subtitle: LocalizedStringKey
        let icon: String
        let badge: LocalizedStringKey?
        let action: () -> Void
    }

    var body: some View {
        ZStack {
            WhoopleHeroBackground()
                .ignoresSafeArea()
                .overlay(Color.black.opacity(colorScheme == .dark ? 0.35 : 0.1).ignoresSafeArea())
                .onTapGesture { close() }

            VStack(spacing: 0) {
                Spacer(minLength: 0)
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                        WhoopleGlassCard {
                            Button {
                                row.action()
                                close()
                            } label: {
                                HStack(spacing: 14) {
                                    Image(systemName: row.icon)
                                        .font(.system(size: 17, weight: .regular))
                                        .foregroundStyle(WhoopleRestylePalette.ink)
                                        .frame(width: 44, height: 44)
                                        .background(Circle().fill(Color.white.opacity(0.92)))
                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack(spacing: 8) {
                                            Text(row.title)
                                                .font(WhoopType.cardTitle(17))
                                                .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                                            if let badge = row.badge {
                                                Text(badge)
                                                    .font(WhoopType.caption(10))
                                                    .textCase(.uppercase)
                                                    .padding(.horizontal, 10)
                                                    .padding(.vertical, 4)
                                                    .background(Capsule().fill(Color.white.opacity(0.92)))
                                                    .foregroundStyle(WhoopleRestylePalette.ink)
                                            }
                                        }
                                        Text(row.subtitle)
                                            .font(WhoopType.caption(12))
                                            .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                                    }
                                    Spacer(minLength: 8)
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                                }
                            }
                            .buttonStyle(.plain)
                        }
                        .opacity(rowsVisible ? 1 : 0)
                        .offset(y: rowsVisible ? 0 : 24)
                        .animation(
                            .spring(response: 0.42, dampingFraction: 0.86)
                                .delay(Double(index) * 0.06),
                            value: rowsVisible
                        )
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 12)

                bottomCoachBar
            }
        }
        .onAppear {
            rowsVisible = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { rowsVisible = true }
        }
        .onChange(of: isOpen) { _, open in
            if !open { rowsVisible = false }
        }
    }

    private var rows: [Row] {
        [
            .init(
                title: "Move break",
                subtitle: "Stand up or walk for 3 minutes",
                icon: "clock",
                badge: moveBreakDue ? "Due" : nil,
                action: onMoveBreak
            ),
            .init(
                title: "Log a meal",
                subtitle: "Snap your plate to see carbs and sugar",
                icon: "fork.knife",
                badge: nil,
                action: onLogMeal
            ),
            .init(
                title: "Log water",
                subtitle: "Last drink and today's total in fl oz",
                icon: "drop",
                badge: nil,
                action: onLogWater
            ),
            .init(
                title: "Ask Coach",
                subtitle: "Sleep, strain or what to eat next",
                icon: "bubble.left.and.bubble.right",
                badge: nil,
                action: onAskCoach
            ),
        ]
    }

    private var bottomCoachBar: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: onAskCoach) {
                    HStack(spacing: 8) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.system(size: 14, weight: .medium))
                        Text("Past chats with Coach")
                            .font(WhoopType.caption(12))
                    }
                    .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                }
                .buttonStyle(.plain)
                Spacer()
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 12)

            HStack(alignment: .center, spacing: 12) {
                HStack(spacing: 10) {
                    TextField("Ask Coach anything", text: $coachDraft)
                        .font(WhoopType.body(15))
                        .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                        .focused($coachFocused)
                        .submitLabel(.send)
                        .onSubmit { submitCoach() }
                    Button(action: submitCoach) {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.system(size: 26))
                            .foregroundStyle(WhoopleRestylePalette.ink.opacity(0.35))
                    }
                    .buttonStyle(.plain)
                    .disabled(coachDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .background(
                    Capsule(style: .continuous)
                        .fill(colorScheme == .dark ? Color.white.opacity(0.08) : Color.white.opacity(0.88))
                )

                Button(action: close) {
                    ZStack {
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [
                                        WhoopleRestylePalette.accentCyan.opacity(0.5),
                                        WhoopleRestylePalette.accentCyan.opacity(0.1),
                                        .clear,
                                    ],
                                    center: .center,
                                    startRadius: 4,
                                    endRadius: 32
                                )
                            )
                            .frame(width: 56, height: 56)
                        Circle()
                            .fill(WhoopleRestylePalette.accentCyan)
                            .frame(width: 48, height: 48)
                        Image(systemName: "plus")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(.white)
                            .rotationEffect(.degrees(45))
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close quick add")
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 10)
            .background(
                WhoopleRestylePalette.sheetBackground(colorScheme)
                    .ignoresSafeArea(edges: .bottom)
            )
        }
    }

    private func submitCoach() {
        let trimmed = coachDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        coachDraft = ""
        coachFocused = false
        onAskCoach()
    }

    private func close() {
        rowsVisible = false
        isOpen = false
        onDismiss()
    }
}

/// Rotates the tab-bar + control between plus and close when the quick-add menu is open.
struct WhoopleQuickAddToggleButton: View {
    @Binding var isOpen: Bool
    var onTap: () -> Void

    var body: some View {
        Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
                isOpen.toggle()
            }
            onTap()
        } label: {
            ZStack {
                Circle()
                    .fill(WhoopleRestylePalette.accentCyan)
                    .frame(width: 48, height: 48)
                    .shadow(color: WhoopleRestylePalette.accentCyan.opacity(0.5), radius: 10, y: 3)
                Image(systemName: "plus")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.white)
                    .rotationEffect(.degrees(isOpen ? 45 : 0))
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isOpen ? "Close quick add" : "Quick add")
    }
}

#endif