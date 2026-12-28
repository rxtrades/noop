#if os(iOS)
import SwiftUI
import StrandDesign

/// Insights tab restyled onto the Apex canvas. Existing weekly report, movers, journal and
/// dashboard sections stay reachable underneath the new chrome.
struct WhoopleApexInsightsView: View {
    @Environment(\.colorScheme) private var scheme
    @State private var showAgreement = false
    @StateObject private var day = WhoopleApexDayModel()
    @EnvironmentObject private var repo: Repository
    @ObservedObject private var food = FoodLogController.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Insights")
                        .font(.system(size: 32, weight: .bold))
                        .tracking(-0.9)
                        .foregroundStyle(WhoopleApexTheme.primary(scheme))
                    Spacer()
                    NavigationLink { WhoopSettingsHubView() } label: {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(WhoopleApexTheme.primary(scheme))
                            .frame(width: 40, height: 40)
                            .background(Circle().fill(WhoopleApexTheme.card(scheme)))
                    }
                }
                WhoopleApexQuestionRow(
                    title: "Do Oura & Watch",
                    subtitle: "agree?",
                    value: "\(WhoopleTwentyQuestions.deviceAgreement(day.questions).agreeCount) of 4"
                ) { showAgreement = true }
                NavigationLink { WhoopInsightsView() } label: { insightLink("What moves you") }
                NavigationLink { WhoopWeeklyTrendsView() } label: { insightLink("Weekly trends") }
                NavigationLink { WhoopJournalView() } label: { insightLink("Journal") }
                NavigationLink { WhoopleNotificationsView(visibleKinds: .constant([]), onOpen: { _ in }) } label: {
                    insightLink("Notifications")
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
        .whoopleApexScreen()
        .whoopleApexReloadDay(day, repo: repo, food: food)
        .sheet(isPresented: $showAgreement) {
            WhoopleApexAgreementModal(inputs: day.questions, onClose: { showAgreement = false })
                .whoopleApexSheetChrome()
        }
    }

    private func insightLink(_ title: String) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(WhoopleApexTheme.primary(scheme))
            Spacer()
            Image(systemName: "chevron.right")
                .foregroundStyle(WhoopleApexTheme.secondary(scheme))
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 18).fill(WhoopleApexTheme.card(scheme)))
    }
}
#endif
