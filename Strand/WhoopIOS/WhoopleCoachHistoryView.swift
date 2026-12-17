#if os(iOS)
import SwiftUI
import StrandDesign

/// Coach thread history for the Whoople quick-add "Past chats" entry.
struct WhoopleCoachHistoryView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var coach: AICoachEngine

    var onOpenCoach: (() -> Void)?

    var body: some View {
        WhoopleListPage(contextLine: "COACH HISTORY") {
            if coach.messages.isEmpty {
                WhoopleCreamCard {
                    Text("No chats yet. Ask Coach from the + menu to start a thread.")
                        .font(WhoopType.body(14))
                        .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                }
            } else {
                ForEach(coach.messages) { message in
                    WhoopleCreamCard {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(message.role == .user ? "You" : "Coach")
                                .font(WhoopType.labelCaps(11))
                                .foregroundStyle(WhoopleRestylePalette.accentCyan)
                            Text(message.text)
                                .font(WhoopType.body(14))
                                .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            if onOpenCoach != nil {
                Button {
                    dismiss()
                    onOpenCoach?()
                } label: {
                    Text("Open Coach")
                        .font(WhoopType.labelCaps(12))
                        .foregroundStyle(WhoopleRestylePalette.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Capsule().fill(Color.white))
                }
                .buttonStyle(.plain)
            }
        }
        .navigationBarBackButtonHidden(true)
    }
}

#endif