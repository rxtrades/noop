#if os(iOS) && DEBUG
import SwiftUI
import StrandDesign

/// Wraps a single restyle screen for simulator captures: NavigationStack + floating tab chrome.
struct WhoopleRestyleScreenshotHost<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    let chromeTab: Int
    @ViewBuilder var content: () -> Content

    @State private var selectedTab: Int
    @State private var quickAddOpen: Bool

    private let tabBarInset = WhoopleRestyleChromeMetrics.floatingTabBarInset

    init(chromeTab: Int, quickAddOpen: Bool = false, @ViewBuilder content: @escaping () -> Content) {
        self.chromeTab = chromeTab
        self.content = content
        _selectedTab = State(initialValue: chromeTab)
        _quickAddOpen = State(initialValue: quickAddOpen)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            NavigationStack {
                content()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .environment(\.whoopleTabBarBottomInset, quickAddOpen ? 0 : tabBarInset)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .toolbar(.hidden, for: .navigationBar)
            .toolbarBackground(.hidden, for: .navigationBar)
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
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(WhoopleRestylePalette.canvasBackground(colorScheme).ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !quickAddOpen {
                VStack(spacing: 0) {
                    WhoopleFloatingTabBarEdgeFade()
                    WhoopleFloatingChrome(
                        selectedTab: $selectedTab,
                        quickAddOpen: $quickAddOpen,
                        onReselect: { _ in },
                        onPlus: { quickAddOpen = true }
                    )
                    .onAppear { selectedTab = chromeTab }
                }
            }
        }
    }
}
#endif