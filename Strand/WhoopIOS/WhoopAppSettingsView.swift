#if os(iOS)
import SwiftUI
import UIKit
import StrandDesign

/// App Settings list (Mobbin 134) + AI Settings with Coach API key (Mobbin 131 / Phase 9 pull-forward).
struct WhoopAppSettingsView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.whoopleRestyleActive) private var whoopleRestyleActive
    @AppStorage("noop.coachEnabled") private var coachEnabled = true

    var body: some View {
        Group {
            if whoopleRestyleActive {
                WhooplePushPageShell(contextLine: "APP SETTINGS") {
                    appSettingsContent
                }
                .navigationBarBackButtonHidden(true)
            } else {
                ScrollView { appSettingsContent }
                    .whoopPageBackground()
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .principal) {
                            Text("APP SETTINGS")
                                .font(WhoopType.labelCaps(13))
                                .tracking(1.2)
                                .foregroundStyle(WhoopleRestylePalette.ink)
                        }
                    }
                    .toolbarColorScheme(nil, for: .navigationBar)
            }
        }
    }

    private var appSettingsContent: some View {
        VStack(alignment: .leading, spacing: 10) {
                NavigationLink { SettingsView() } label: {
                    rowLabel("ACTIVITY SETTINGS", "heart.text.square")
                }
                NavigationLink { WhoopCoachAPIKeySettingsView() } label: {
                    rowLabel("AI SETTINGS", "sparkles")
                }
                NavigationLink { WhoopDataExportView() } label: {
                    rowLabel("DATA EXPORT", "square.and.arrow.down")
                }
                NavigationLink { WhoopIntegrationsView() } label: {
                    rowLabel("INTEGRATIONS", "link")
                }
                NavigationLink { WhoopJournalSetupPage() } label: {
                    rowLabel("JOURNAL", "list.clipboard")
                }
                Button {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                } label: {
                    rowLabel("NOTIFICATIONS", "bell")
                }
                NavigationLink { WhoopDashboardView() } label: {
                    rowLabel("HIDE METRICS", "eye.slash")
                }

                Text("COACH (OPTIONAL)")
                    .font(WhoopType.rowCaps(12))
                    .tracking(1)
                    .foregroundStyle(WhoopIOSDesign.textSecondary)
                    .padding(.top, 14)

                WhoopCard {
                    Toggle(isOn: $coachEnabled) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("AI Coach")
                                .font(WhoopType.cardTitle(16))
                                .foregroundStyle(WhoopleRestylePalette.ink)
                            Text("Optional. Needs your own API key; nothing is sent until you chat or turn on briefs.")
                                .font(WhoopType.caption(12))
                                .foregroundStyle(WhoopIOSDesign.textSecondary)
                        }
                    }
                    .tint(WhoopleRestylePalette.accentCyan)
                    .onChange(of: coachEnabled) { _, on in
                        CoachBriefScheduler.applyMasterSwitch(on)
                    }
                }
            }
            .buttonStyle(.plain)
            .padding(.horizontal, whoopleRestyleActive ? 0 : WhoopIOSDesign.pageMargin)
            .padding(.bottom, 40)
    }

    private func rowLabel(_ title: String, _ icon: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .regular))
                .foregroundStyle(WhoopIOSDesign.inkSecondary(colorScheme, whoople: whoopleRestyleActive))
                .frame(width: 28, alignment: .center)
            Text(title)
                .font(WhoopType.rowCaps(13))
                .tracking(0.8)
                .foregroundStyle(WhoopIOSDesign.inkValue(colorScheme, whoople: whoopleRestyleActive))
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold))
                .foregroundStyle(WhoopIOSDesign.textTertiary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: WhoopIOSDesign.cardRadius, style: .continuous)
                .fill(WhoopIOSDesign.surfaceList)
        )
        .contentShape(Rectangle())
    }
}

/// AI Settings (Mobbin 131) + Coach API key — moved out of Coach tab / W sheet into Settings.
struct WhoopCoachAPIKeySettingsView: View {
    @EnvironmentObject private var coach: AICoachEngine
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.whoopleRestyleActive) private var whoopleRestyleActive
    @AppStorage("noop.coachMemoryEnabled") private var memoryEnabled = true
    @State private var keyDraft = ""
    @State private var status = ""

    var body: some View {
        Group {
            if whoopleRestyleActive {
                WhooplePushPageShell(contextLine: "AI SETTINGS") {
                    coachKeyContent
                }
                .navigationBarBackButtonHidden(true)
            } else {
                ScrollView { coachKeyContent }
                    .whoopPageBackground()
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .principal) {
                            Text("AI SETTINGS")
                                .font(WhoopType.labelCaps(13))
                                .tracking(1.2)
                                .foregroundStyle(WhoopleRestylePalette.ink)
                        }
                    }
                    .toolbarColorScheme(nil, for: .navigationBar)
            }
        }
    }

    private var coachKeyContent: some View {
        VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("MEMORY")
                            .font(WhoopType.cardTitle(17))
                            .foregroundStyle(WhoopleRestylePalette.ink)
                        Text("Allow Coach to remember details from past conversations to provide personalized guidance. Memory stays on this device with your brief history.")
                            .font(WhoopType.body(14))
                            .foregroundStyle(WhoopIOSDesign.textSecondary)
                    }
                    Toggle("", isOn: $memoryEnabled)
                        .labelsHidden()
                        .tint(WhoopIOSDesign.recoveryGreen)
                }

                Rectangle()
                    .fill(WhoopIOSDesign.textTertiary.opacity(0.35))
                    .frame(height: 1)
                    .padding(.vertical, 4)

                WhoopCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Data privacy")
                            .font(WhoopType.cardTitle(16))
                            .foregroundStyle(WhoopleRestylePalette.ink)
                        Text("We exist to improve your life, not invade it. You control your personal data. Coach only leaves the device when you send a chat turn with your own API key.")
                            .font(WhoopType.body(14))
                            .foregroundStyle(WhoopIOSDesign.textSecondary)
                        HStack(spacing: 6) {
                            Text("LEARN MORE")
                                .font(WhoopType.labelCaps(12))
                                .tracking(1)
                                .foregroundStyle(WhoopleRestylePalette.ink)
                            Image(systemName: "arrow.right")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(WhoopleRestylePalette.ink)
                        }
                        .padding(.top, 4)
                    }
                }

                WhoopCard {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("PROVIDER")
                            .font(WhoopType.rowCaps(12))
                            .foregroundStyle(WhoopIOSDesign.textSecondary)
                        Picker("Provider", selection: $coach.provider) {
                            ForEach(AIProvider.allCases) { p in
                                Text(p.displayName).tag(p)
                            }
                        }
                        .pickerStyle(.segmented)

                        Text(coach.hasKey ? "KEY ON FILE" : "API KEY")
                            .font(WhoopType.rowCaps(12))
                            .foregroundStyle(WhoopIOSDesign.textSecondary)
                        SecureField("Paste API key", text: $keyDraft)
                            .textInputAutocapitalization(.never)
                            .foregroundStyle(WhoopleRestylePalette.ink)
                            .padding(12)
                            .background(RoundedRectangle(cornerRadius: 10).fill(WhoopIOSDesign.cardRaised))

                        Button {
                            let t = keyDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !t.isEmpty else { return }
                            coach.setKey(t)
                            keyDraft = ""
                            status = "Saved"
                        } label: {
                            Text("SAVE KEY")
                                .font(WhoopType.labelCaps(13))
                                .tracking(1)
                                .foregroundStyle(.black)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(Capsule().fill(Color.white))
                        }
                        .buttonStyle(.plain)

                        if coach.hasKey {
                            Button {
                                coach.clearKey()
                                status = "Cleared"
                            } label: {
                                Text("Remove key")
                                    .font(WhoopType.body(14))
                                    .foregroundStyle(WhoopIOSDesign.stressHigh)
                            }
                            .buttonStyle(.plain)
                        }

                        if !status.isEmpty {
                            Text(status)
                                .font(WhoopType.caption(12))
                                .foregroundStyle(WhoopIOSDesign.recoveryGreen)
                        }
                    }
                }
            }
            .padding(.horizontal, whoopleRestyleActive ? 0 : WhoopIOSDesign.pageMargin)
            .padding(.bottom, 40)
    }
}


/// Data export hub: backups, the Shortcuts/automation export, and the data-source importers.
struct WhoopDataExportView: View {
    var body: some View {
        WhoopLinkListPage(title: "DATA EXPORT", rows: [
            .init(icon: "externaldrive", title: "BACKUP & SYNC", subtitle: "Back up or restore the on-device database") { AnyView(BackupSyncView()) },
            .init(icon: "square.and.arrow.up", title: "SHORTCUTS EXPORT", subtitle: "Send metrics to Shortcuts and automations") { AnyView(ShortcutExportSettingsView()) },
            .init(icon: "tray.and.arrow.down", title: "DATA SOURCES", subtitle: "Imports, coverage and source freshness") { AnyView(DataSourcesView()) },
        ])
    }
}

/// Integrations hub: Apple Health, Xiaomi band, other data sources.
struct WhoopIntegrationsView: View {
    var body: some View {
        WhoopLinkListPage(title: "INTEGRATIONS", rows: [
            .init(icon: "heart.text.square", title: "APPLE HEALTH", subtitle: "Import steps, workouts and body metrics") { AnyView(AppleHealthView()) },
            .init(icon: "applewatch", title: "XIAOMI / MI BAND", subtitle: "Import a Mi Fitness export") { AnyView(XiaomiBandView()) },
            .init(icon: "tray.and.arrow.down", title: "DATA SOURCES", subtitle: "Every source Whoople reads from") { AnyView(DataSourcesView()) },
            .init(icon: "arrow.triangle.2.circlepath", title: "OTHER DEVICES", subtitle: "Sync an Oura ring, heart-rate straps & more") { AnyView(WhoopOtherDevicesDestination()) },
        ])
    }
}

/// A simple Whoople-chrome page of navigation rows.
struct WhoopLinkListPage: View {
    struct Row: Identifiable {
        let id = UUID()
        let icon: String
        let title: String
        let subtitle: String
        let destination: () -> AnyView
    }
    let title: String
    let rows: [Row]

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.whoopleRestyleActive) private var whoopleRestyleActive

    var body: some View {
        Group {
            if whoopleRestyleActive {
                WhooplePushPageShell(contextLine: title) {
                    linkRows
                }
                .navigationBarBackButtonHidden(true)
            } else {
                ScrollView {
                    linkRows
                        .padding(WhoopIOSDesign.pageMargin)
                }
                .whoopPageBackground()
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .principal) {
                        Text(title).font(WhoopType.labelCaps(13)).tracking(1.2).foregroundStyle(WhoopleRestylePalette.ink)
                    }
                }
                .toolbarColorScheme(nil, for: .navigationBar)
            }
        }
    }

    private var linkRows: some View {
        VStack(spacing: WhoopleRestyleLayout.cardStackSpacing) {
            ForEach(rows) { r in
                NavigationLink { r.destination() } label: {
                    if whoopleRestyleActive {
                        WhoopleCreamCard { linkRowLabel(r) }
                    } else {
                        linkRowLabel(r)
                            .padding(.horizontal, 16).padding(.vertical, 15)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: WhoopIOSDesign.cardRadius, style: .continuous).fill(WhoopIOSDesign.surfaceList))
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func linkRowLabel(_ r: Row) -> some View {
        HStack(spacing: 14) {
            Image(systemName: r.icon)
                .font(.system(size: 18))
                .foregroundStyle(WhoopIOSDesign.inkSecondary(colorScheme, whoople: whoopleRestyleActive))
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 3) {
                Text(r.title)
                    .font(WhoopType.rowCaps(13)).tracking(0.8)
                    .foregroundStyle(WhoopIOSDesign.inkValue(colorScheme, whoople: whoopleRestyleActive))
                Text(r.subtitle)
                    .font(WhoopType.caption(12))
                    .foregroundStyle(WhoopIOSDesign.inkSecondary(colorScheme, whoople: whoopleRestyleActive))
                    .multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(WhoopIOSDesign.inkTertiary(colorScheme, whoople: whoopleRestyleActive))
        }
    }
}

#endif
