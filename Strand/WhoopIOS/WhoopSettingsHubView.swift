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

                section("ACCOUNT & SETTINGS") {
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

                section("TOOLS") {
                    NavigationLink { WhoopInsightsView() } label: {
                        settingsRow(icon: "sparkle.magnifyingglass", title: "INSIGHTS",
                                    subtitle: "What moves your recovery, plus your weekly report")
                    }
                    NavigationLink { SmartAlarmView() } label: {
                        settingsRow(icon: "alarm", title: "SMART ALARM", subtitle: "Wake in your lightest sleep window")
                    }
                    NavigationLink { LiftLogView() } label: {
                        settingsRow(icon: "dumbbell", title: "LIFT LOG")
                    }
                    NavigationLink { FoodSettingsView() } label: {
                        settingsRow(icon: "fork.knife", title: "FOOD LOG", subtitle: "Carb target, meal flag, Apple Health")
                    }
                    NavigationLink { HydrationView() } label: {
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

                section("SUPPORT") {
                    NavigationLink { WhoopTutorialsView() } label: {
                        settingsRow(icon: "graduationcap", title: "TUTORIALS",
                                    subtitle: "How scores work, and your first week")
                    }
                    NavigationLink { WhoopAboutView() } label: {
                        settingsRow(icon: "w.circle", title: "ABOUT")
                    }
                }

                VStack(spacing: 10) {
                    Button { confirmErase = true } label: {
                        Text(erasing ? "ERASING…" : "ERASE LOCAL DATA")
                            .font(WhoopType.labelCaps(13))
                            .tracking(1.4)
                            .foregroundStyle(WhoopIOSDesign.recoveryRed)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .overlay(Capsule().stroke(WhoopIOSDesign.recoveryRed.opacity(0.8), lineWidth: 1.2))
                    }
                    .disabled(erasing)
                    if let eraseResult {
                        Text(eraseResult)
                            .font(WhoopType.caption(12))
                            .foregroundStyle(WhoopIOSDesign.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(.top, 10)

                Text("APP VERSION: \(appVersionLabel)")
                    .font(WhoopType.caption(11))
                    .tracking(0.6)
                    .foregroundStyle(WhoopIOSDesign.textTertiary)
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 48)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, WhoopIOSDesign.pageMargin)
            .padding(.top, 8)
        }
        .whoopPageBackground()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("SETTINGS")
                    .font(WhoopType.labelCaps(13))
                    .tracking(1.4)
                    .foregroundStyle(.white)
            }
            if showsClose {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        onClose?() ?? dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                }
            }
        }
        .toolbarBackground(WhoopIOSDesign.bgBase.opacity(0.96), for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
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
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "—"
        return "\(v) (BUILD \(b))"
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(WhoopType.rowCaps(12))
                .tracking(1)
                .foregroundStyle(WhoopIOSDesign.textSecondary)
            VStack(spacing: 8) { content() }
        }
    }

    private func settingsRow(icon: String, title: String, subtitle: String? = nil) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .regular))
                .foregroundStyle(.white)
                .frame(width: 28, alignment: .center)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(WhoopType.rowCaps(14))
                    .tracking(0.7)
                    .foregroundStyle(.white)
                if let subtitle {
                    Text(subtitle)
                        .font(WhoopType.caption(12))
                        .foregroundStyle(WhoopIOSDesign.textSecondary)
                        .multilineTextAlignment(.leading)
                }
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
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

/// Lightweight privacy surface (Whoople-branded).
struct WhoopPrivacySettingsView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Your metrics stay on this device unless you explicitly export or ask Coach (your own API key).")
                    .font(WhoopType.body(15))
                    .foregroundStyle(WhoopIOSDesign.textBody)
                WhoopCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("ON-DEVICE FIRST")
                            .font(WhoopType.rowCaps(12))
                            .foregroundStyle(WhoopIOSDesign.textSecondary)
                        Text("No Whoople cloud account is required for core recovery, strain, and sleep.")
                            .font(WhoopType.body(14))
                            .foregroundStyle(.white)
                    }
                }
            }
            .padding(WhoopIOSDesign.pageMargin)
        }
        .whoopPageBackground()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("PRIVACY SETTINGS")
                    .font(WhoopType.labelCaps(13))
                    .tracking(1.2)
                    .foregroundStyle(.white)
            }
        }
        .toolbarColorScheme(.dark, for: .navigationBar)
    }
}

#endif
