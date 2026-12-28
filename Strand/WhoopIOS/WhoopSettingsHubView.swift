#if os(iOS)
import SwiftUI
import StrandDesign
import WhoopStore

/// Whoople Settings hub. Everything here opens a real screen: a state-driven "Get set up" checklist,
/// backup status, account/profile, tools that used to be buried in the classic More tree, support, and
/// "Erase local data" (there is no account to log out of).
struct WhoopSettingsHubView: View {
    var showsClose: Bool = false
    var onClose: (() -> Void)? = nil

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var repo: Repository
    @EnvironmentObject private var router: NavRouter

    @State private var confirmErase = false
    @State private var erasing = false
    @State private var eraseResult: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: WhoopleRestyleLayout.cardStackSpacing) {
                WhoopSetupChecklistCard()
                WhoopBackupStatusTile()

                section("Appearance") {
                    WhoopleApexAppearancePicker()
                }

                section("Account & settings") {
                    NavigationLink { WhoopProfileView() } label: {
                        settingsRow(icon: "person.crop.circle", title: "MY PROFILE",
                                    subtitle: "Streaks, records and goals")
                    }
                    NavigationLink { WhoopDeviceSettingsView(device: nil) } label: {
                        settingsRow(icon: "applewatch.watchface", title: "DEVICE SETTINGS")
                    }
                    NavigationLink { WhoopOtherDevicesDestination() } label: {
                        settingsRow(icon: "arrow.triangle.2.circlepath", title: "OTHER DEVICES",
                                    subtitle: "Sync an Oura ring, heart-rate straps & more")
                    }
                    NavigationLink { WhoopAppSettingsView() } label: {
                        settingsRow(icon: "list.clipboard", title: "APP SETTINGS")
                    }
                    NavigationLink { WhoopPrivacySettingsView() } label: {
                        settingsRow(icon: "eye", title: "PRIVACY SETTINGS")
                    }
                }

                section("Tools") {
                    NavigationLink { SmartAlarmView() } label: {
                        settingsRow(icon: "alarm", title: "SMART ALARM", subtitle: "Wake in your lightest sleep window")
                    }
                    NavigationLink { LiftLogView() } label: {
                        settingsRow(icon: "dumbbell", title: "LIFT LOG")
                    }
                    NavigationLink { FoodSettingsView() } label: {
                        settingsRow(icon: "fork.knife", title: "FOOD LOG", subtitle: "Carb target, meal flag, Apple Health")
                    }
                    NavigationLink { WhoopleHydrationShell() } label: {
                        settingsRow(icon: "drop", title: "HYDRATION & CAFFEINE")
                    }
                    NavigationLink { LabBookView() } label: {
                        settingsRow(icon: "flask", title: "LAB BOOK", subtitle: "Log lab results on this device")
                    }
                    NavigationLink { BackupSyncView() } label: {
                        settingsRow(icon: "externaldrive", title: "BACKUP & SYNC")
                    }
                    NavigationLink { AutomationsView() } label: {
                        settingsRow(icon: "bolt", title: "AUTOMATIONS")
                    }
                    NavigationLink { SiriShortcutsSettingsView() } label: {
                        settingsRow(icon: "mic", title: "SIRI SHORTCUTS")
                    }
                    NavigationLink { PowerSavingView() } label: {
                        settingsRow(icon: "battery.50", title: "POWER SAVING")
                    }
                }

                section("Support") {
                    NavigationLink { WhoopTutorialsView() } label: {
                        settingsRow(icon: "graduationcap", title: "TUTORIALS",
                                    subtitle: "How scores work, and your first week")
                    }
                    NavigationLink { WhoopAboutView() } label: {
                        settingsRow(icon: "w.circle", title: "ABOUT")
                    }
                }

                VStack(spacing: WhoopleRestyleLayout.cardStackSpacing) {
                    Button { confirmErase = true } label: {
                        Text(erasing ? "ERASING…" : "ERASE LOCAL DATA")
                            .font(WhoopType.labelCaps(13))
                            .tracking(1.4)
                            .foregroundStyle(WhoopleRestylePalette.heroAmber)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(
                                Capsule()
                                    .stroke(WhoopleRestylePalette.heroAmber.opacity(0.85), lineWidth: 1.2)
                            )
                    }
                    .disabled(erasing)
                    if let eraseResult {
                        Text(eraseResult)
                            .font(WhoopType.caption(12))
                            .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(.top, WhoopleRestyleLayout.sectionHeaderTop)

                Text("APP VERSION: \(appVersionLabel)")
                    .font(WhoopType.caption(11))
                    .tracking(0.6)
                    .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 20)
            .padding(.top, 8)
        }
        .scrollIndicators(.hidden)
        .whoopleScrollFloatingTabBarClearance()
        .background(WhoopleRestylePalette.canvasBackground(colorScheme).ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Settings")
                    .font(WhoopType.title(20))
                    .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
            }
            if showsClose {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        onClose?() ?? dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                    }
                }
            }
        }
        .toolbarBackground(.hidden, for: .navigationBar)
        .alert("Erase all local data?", isPresented: $confirmErase) {
            Button("Cancel", role: .cancel) {}
            Button("Erase", role: .destructive) { Task { await erase() } }
        } message: {
            Text(WhoopleErase.confirmationMessage)
        }
    }

    private func erase() async {
        erasing = true
        defer { erasing = false }
        guard let store = await repo.storeHandle() else {
            eraseResult = "The on-device store isn't open yet. Try again in a moment."
            return
        }
        let registryIds = model.deviceRegistry?.devices.map(\.id) ?? []
        let ids = WhoopleErase.dataIds(registryIds: registryIds, appleId: model.appleDeviceId)
        var failed = 0
        for id in ids {
            do { try await store.deleteAllData(deviceId: id) } catch { failed += 1 }
        }
        model.deviceRegistry?.reload()
        repo.appleHealthCache = nil
        repo.appleHealthLoadedSeq = -1
        await repo.refresh()
        eraseResult = failed == 0 ? "Local data erased. Paired devices were kept."
                                  : "Erased most data; \(failed) source(s) couldn't be cleared."
    }

    private var appVersionLabel: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? WhoopleRestyleCopy.noData
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? WhoopleRestyleCopy.noData
        return "\(v) (BUILD \(b))"
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: WhoopleRestyleLayout.cardStackSpacing) {
            WhoopleSectionHeader(title: LocalizedStringKey(title))
                .padding(.top, WhoopleRestyleLayout.sectionHeaderTop)
            VStack(spacing: WhoopleRestyleLayout.cardStackSpacing) { content() }
        }
    }

    private func settingsRow(icon: String, title: String, subtitle: String? = nil) -> some View {
        WhoopleCreamCard {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .regular))
                    .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                    .frame(width: 28, alignment: .center)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(WhoopType.rowCaps(14))
                        .tracking(0.7)
                        .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                    if let subtitle {
                        Text(subtitle)
                            .font(WhoopType.caption(12))
                            .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
                            .multilineTextAlignment(.leading)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
            }
            .contentShape(Rectangle())
        }
    }
}

/// Lightweight privacy surface (Whoople-branded).
struct WhoopPrivacySettingsView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.whoopleRestyleActive) private var whoopleRestyleActive

    var body: some View {
        Group {
            if whoopleRestyleActive {
                WhooplePushPageShell(contextLine: "PRIVACY SETTINGS") {
                    privacyContent
                }
                .navigationBarBackButtonHidden(true)
            } else {
                ScrollView {
                    privacyContent
                        .padding(WhoopIOSDesign.pageMargin)
                }
                .whoopPageBackground()
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .principal) {
                        Text("PRIVACY SETTINGS")
                            .font(WhoopType.labelCaps(13))
                            .tracking(1.2)
                            .foregroundStyle(WhoopleRestylePalette.ink)
                    }
                }
                .toolbarColorScheme(nil, for: .navigationBar)
            }
        }
    }

    private var privacyContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Your metrics stay on this device unless you explicitly export or ask Coach (your own API key).")
                .font(WhoopType.body(15))
                .foregroundStyle(WhoopIOSDesign.inkSecondary(colorScheme, whoople: whoopleRestyleActive))
            if whoopleRestyleActive {
                WhoopleCreamCard {
                    privacyCardBody
                }
            } else {
                WhoopCard { privacyCardBody }
            }
        }
    }

    private var privacyCardBody: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("ON-DEVICE FIRST")
                .font(WhoopType.rowCaps(12))
                .foregroundStyle(WhoopIOSDesign.inkSecondary(colorScheme, whoople: whoopleRestyleActive))
            Text("No Whoople cloud account is required for core recovery, strain, and sleep.")
                .font(WhoopType.body(14))
                .foregroundStyle(WhoopIOSDesign.inkValue(colorScheme, whoople: whoopleRestyleActive))
        }
    }
}

struct WhoopleApexAppearancePicker: View {
    @AppStorage(WhoopleApexAppearance.storageKey) private var appearanceRaw = WhoopleApexAppearance.auto.rawValue
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Evening dark mode follows local time from 6:00 PM to 5:59 AM. Pin light or dark to override.")
                .font(.system(size: 13))
                .foregroundStyle(WhoopleRestylePalette.secondaryText(colorScheme))
            Picker("Appearance", selection: $appearanceRaw) {
                ForEach(WhoopleApexAppearance.allCases) { mode in
                    Text(mode.label).tag(mode.rawValue)
                }
            }
            .pickerStyle(.segmented)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(colorScheme == .dark ? Color(hex: "#111114") : Color.white)
        )
    }
}

#endif