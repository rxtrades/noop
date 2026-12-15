#if os(iOS) && DEBUG
import SwiftUI
import StrandDesign

/// Wraps a single restyle screen for simulator captures: NavigationStack + floating tab chrome.
struct WhoopleRestyleScreenshotHost<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    let chromeTab: Int
    var scrollInsightsToDashboard: Bool = false
    @ViewBuilder var content: () -> Content

    @State private var selectedTab: Int
    @State private var quickAddOpen: Bool

    private let tabBarInset = WhoopleRestyleChromeMetrics.floatingTabBarInset

    init(
        chromeTab: Int,
        quickAddOpen: Bool = false,
        scrollInsightsToDashboard: Bool = false,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.chromeTab = chromeTab
        self.scrollInsightsToDashboard = scrollInsightsToDashboard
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
                    .task(id: scrollInsightsToDashboard) {
                        guard scrollInsightsToDashboard else { return }
                        try? await Task.sleep(nanoseconds: 1_200_000_000)
                        NotificationCenter.default.post(name: .whoopleInsightsScrollToDashboard, object: nil)
                    }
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
                WhoopleFloatingTabBarInset {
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