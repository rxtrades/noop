#if os(iOS)
import SwiftUI
import StrandDesign

/// Full-screen quick-add overlay (mockup 02): blur over the live home screen, staggered glass rows.
struct WhoopleQuickAddMenu: View {
    @Binding var isOpen: Bool

    var moveBreakDue: Bool = false
    var onMoveBreak: () -> Void
    var onLogMeal: () -> Void
    var onLogWater: () -> Void
    var onAskCoach: () -> Void
    var onPastChats: () -> Void = {}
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
        let badgeTrailing: Bool
        let showsChevron: Bool
        let action: () -> Void
    }

    var body: some View {
        ZStack {
            WhoopleQuickAddBackdrop()
                .ignoresSafeArea()
                .onTapGesture { close() }

            VStack(spacing: 0) {
                Spacer(minLength: 0)
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                        quickAddRow(row)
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
                .padding(.bottom, 8)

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

    private func quickAddRow(_ row: Row) -> some View {
        Button {
            row.action()
            close()
        } label: {
            rowContent(row)
        }
        .buttonStyle(.plain)
        .whoopleQuickAddDarkGlassCard(interactive: true)
    }

    @ViewBuilder private func rowContent(_ row: Row) -> some View {
        HStack(spacing: 14) {
            Image(systemName: row.icon)
                .font(.system(size: 17, weight: .regular))
                .foregroundStyle(WhoopleRestylePalette.ink)
                .frame(width: 44, height: 44)
                .background(Circle().fill(.white))
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(row.title)
                        .font(WhoopType.cardTitle(17))
                        .foregroundStyle(WhoopleRestylePalette.ink)
                    if let badge = row.badge, !row.badgeTrailing {
                        Text(badge)
                            .font(WhoopType.caption(10))
                            .textCase(.uppercase)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(.white))
                            .foregroundStyle(WhoopleRestylePalette.ink)
                    }
                }
                Text(row.subtitle)
                    .font(WhoopType.caption(12))
                    .foregroundStyle(.white.opacity(0.7))
            }
            Spacer(minLength: 8)
            if let badge = row.badge, row.badgeTrailing {
                Text(badge)
                    .font(WhoopType.caption(10))
                    .textCase(.uppercase)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(.white))
                    .foregroundStyle(WhoopleRestylePalette.ink)
            } else if row.showsChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white.opacity(0.75))
            }
        }
    }

    private var rows: [Row] {
        [
            .init(
                title: "Move break",
                subtitle: "Stand up or walk for 3 minutes",
                icon: "clock",
                badge: moveBreakDue ? "Due" : nil,
                badgeTrailing: true,
                showsChevron: false,
                action: onMoveBreak
            ),
            .init(
                title: "Log a meal",
                subtitle: "Snap your plate to see carbs and sugar",
                icon: "fork.knife",
                badge: nil,
                badgeTrailing: false,
                showsChevron: true,
                action: onLogMeal
            ),
            .init(
                title: "Log water",
                subtitle: "Last drink and today's total in fl oz",
                icon: "drop",
                badge: nil,
                badgeTrailing: false,
                showsChevron: true,
                action: onLogWater
            ),
            .init(
                title: "Ask Coach",
                subtitle: "Sleep, strain or what to eat next",
                icon: "bubble.left.and.bubble.right",
                badge: nil,
                badgeTrailing: false,
                showsChevron: true,
                action: onAskCoach
            ),
        ]
    }

    private var bottomCoachBar: some View {
        VStack(spacing: 10) {
            HStack {
                Button(action: onPastChats) {
                    HStack(spacing: 8) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.system(size: 14, weight: .medium))
                        Text("Past chats with Coach")
                            .font(WhoopType.caption(12))
                    }
                    .foregroundStyle(.white.opacity(0.82))
                }
                .buttonStyle(.plain)
                Spacer()
            }
            .padding(.horizontal, 4)

            HStack(alignment: .center, spacing: 14) {
                HStack(spacing: 10) {
                    TextField("", text: $coachDraft, prompt: Text("Ask Coach anything").foregroundStyle(.white.opacity(0.6)))
                        .font(WhoopType.body(15))
                        .foregroundStyle(WhoopleRestylePalette.ink)
                        .focused($coachFocused)
                        .submitLabel(.send)
                        .onSubmit { submitCoach() }
                    Button(action: submitCoach) {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.system(size: 26))
                            .foregroundStyle(.white.opacity(0.45))
                    }
                    .buttonStyle(.plain)
                    .disabled(coachDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .whoopleQuickAddDarkGlassCapsule(interactive: true)

                WhoopleQuickAddFAB(action: close)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 10)
            .padding(.top, 6)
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

/// Close control on quick-add (mockup 02): white circle, cyan X.
struct WhoopleQuickAddFAB: View {
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(Color.white)
                    .frame(width: 56, height: 56)
                    .shadow(color: Color.white.opacity(0.5), radius: 10, y: 2)
                Image(systemName: "xmark")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(WhoopleRestylePalette.accentCyan)
            }
            .frame(width: 56, height: 56)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Close quick add")
    }
}

#endif