#if os(iOS) && DEBUG
import SwiftUI
import StrandDesign

/// Wraps a single restyle screen for simulator captures: real floating tab chrome + optional quick-add.
struct WhoopleRestyleScreenshotHost<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    let chromeTab: Int
    @ViewBuilder var content: () -> Content

    @State private var selectedTab: Int
    @State private var quickAddOpen: Bool

    init(chromeTab: Int, quickAddOpen: Bool = false, @ViewBuilder content: @escaping () -> Content) {
        self.chromeTab = chromeTab
        self.content = content
        _selectedTab = State(initialValue: chromeTab)
        _quickAddOpen = State(initialValue: quickAddOpen)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            content()
            if quickAddOpen {
                WhoopleQuickAddMenu(
                    isOpen: $quickAddOpen,
                    moveBreakDue: true,
                    onMoveBreak: {},
                    onLogMeal: {},
                    onLogWater: {},
                    onAskCoach: {},
                    onDismiss: { quickAddOpen = false }
                )
                .transition(.opacity)
                .zIndex(20)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            WhoopleFloatingChrome(
                selectedTab: $selectedTab,
                quickAddOpen: $quickAddOpen,
                onReselect: { _ in },
                onPlus: { quickAddOpen.toggle() }
            )
            .onAppear { selectedTab = chromeTab }
        }
    }
}
#endif