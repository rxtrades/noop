#if os(iOS)
import SwiftUI
import StrandDesign
import WhoopStore

// MARK: - Get set up checklist (real state; disappears when everything is done)

struct WhoopSetupChecklistCard: View {
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var repo: Repository
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var router: NavRouter
    @State private var journalDays = 0
    @State private var showJournal = false
    var usesRestyleChrome: Bool = true

    private var items: [WhoopleSetupChecklist.Item] {
        let nights = repo.days.filter { $0.recovery != nil }.count
        let hasDevice = !(model.deviceRegistry?.devices.isEmpty ?? true) || nights > 0
        return WhoopleSetupChecklist.items(hasDevice: hasDevice, nightsScored: nights,
                                           journalDays: journalDays,
                                           backupDone: FolderBackup.lastBackupMs > 0)
    }

    var body: some View {
        let list = items
        Group {
            if WhoopleSetupChecklist.shouldShow(list) {
                checklistCard {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            if usesRestyleChrome {
                                Text("Get set up")
                                    .font(WhoopType.cardTitle(17))
                                    .foregroundStyle(WhoopleRestylePalette.primaryText(colorScheme))
                            } else {
                                WhoopSectionHeader("Get set up", showsChevron: false)
                            }
                            Spacer()
                            Text("\(list.filter(\.done).count)/\(list.count)")
                                .font(WhoopType.caption(11))
                                .foregroundStyle(
                                    usesRestyleChrome
                                        ? WhoopleRestylePalette.secondaryText(colorScheme)
                                        : WhoopIOSDesign.textSecondary
                                )
                                .monospacedDigit()
                        }
                        ForEach(list) { item in row(item) }
                    }
                }
            }
        }
        .task { await load() }
        .sheet(isPresented: $showJournal) {
            WhoopJournalView().presentationDetents([.large])
        }
    }

    @ViewBuilder private func checklistCard<Content: View>(@ViewBuilder content: @escaping () -> Content) -> some View {
        if usesRestyleChrome {
            WhoopleCreamCard(content: content)
        } else {
            WhoopCard(content: content)
        }
    }

    @ViewBuilder private func row(_ item: WhoopleSetupChecklist.Item) -> some View {
        let doneTint: Color = usesRestyleChrome
            ? WhoopleRestylePalette.heroAmberSoft
            : WhoopIOSDesign.recoveryGreen
        let pendingTint: Color = usesRestyleChrome
            ? WhoopleRestylePalette.secondaryText(colorScheme)
            : WhoopIOSDesign.textTertiary
        let titleColor: Color = usesRestyleChrome
            ? WhoopleRestylePalette.primaryText(colorScheme)
            : .white
        let detailColor: Color = usesRestyleChrome
            ? WhoopleRestylePalette.secondaryText(colorScheme)
            : WhoopIOSDesign.textSecondary
        let content = HStack(spacing: 12) {
            Image(systemName: item.done ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 20))
                .foregroundStyle(item.done ? doneTint : pendingTint)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title).font(WhoopType.body(15)).foregroundStyle(titleColor)
                    .strikethrough(item.done, color: pendingTint)
                Text(item.detail).font(WhoopType.caption(12)).foregroundStyle(detailColor)
                    .multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
            if !item.done {
                Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(WhoopIOSDesign.textTertiary)
            }
        }
        .contentShape(Rectangle())
        if item.done {
            content
        } else if item.id == "backup" {
            NavigationLink { BackupSyncView() } label: { content }.buttonStyle(.plain)
        } else if item.id == "journal" {
            Button { showJournal = true } label: { content }.buttonStyle(.plain)
        } else if item.id == "device" {
            Button { router.openDevices() } label: { content }.buttonStyle(.plain)
        } else {
            content
        }
    }

    private func load() async {
        let entries = await repo.journalEntries(days: 400)
        journalDays = Set(entries.filter { $0.question != "Notes" }.map(\.day)).count
    }
}

// MARK: - Backup status (protects the on-device database)

struct WhoopBackupStatusTile: View {
    @Environment(\.colorScheme) private var colorScheme
    var usesRestyleChrome: Bool = true
    @State private var sizeText = WhoopleRestyleCopy.noData

    private var lastText: String {
        let ms = FolderBackup.lastBackupMs
        guard ms > 0 else { return "Never" }
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .full
        return f.localizedString(for: Date(timeIntervalSince1970: TimeInterval(ms) / 1000), relativeTo: Date())
    }

    var body: some View {
        NavigationLink { BackupSyncView() } label: {
            backupTile {
                HStack(spacing: 14) {
                    let ok = FolderBackup.lastBackupMs > 0
                    Image(systemName: ok ? "externaldrive.badge.checkmark" : "externaldrive.badge.exclamationmark")
                        .font(.system(size: 22))
                        .foregroundStyle(
                            usesRestyleChrome
                                ? (ok ? WhoopleRestylePalette.heroAmberSoft : WhoopleRestylePalette.heroAmber)
                                : (ok ? WhoopIOSDesign.recoveryGreen : WhoopIOSDesign.recoveryYellow)
                        )
                    VStack(alignment: .leading, spacing: 3) {
                        Text("BACKUP")
                            .font(WhoopType.rowCaps(13))
                            .tracking(0.8)
                            .foregroundStyle(
                                usesRestyleChrome ? WhoopleRestylePalette.primaryText(colorScheme) : .white
                            )
                        Text("Last backup: \(lastText)  ·  Database: \(sizeText)")
                            .font(WhoopType.caption(12))
                            .foregroundStyle(
                                usesRestyleChrome
                                    ? WhoopleRestylePalette.secondaryText(colorScheme)
                                    : WhoopIOSDesign.textSecondary
                            )
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(
                            usesRestyleChrome
                                ? WhoopleRestylePalette.secondaryText(colorScheme)
                                : WhoopIOSDesign.textTertiary
                        )
                }
            }
        }
        .buttonStyle(.plain)
        .task { loadSize() }
    }

    @ViewBuilder private func backupTile<Content: View>(@ViewBuilder content: @escaping () -> Content) -> some View {
        if usesRestyleChrome {
            WhoopleCreamCard(content: content)
        } else {
            WhoopCard(content: content)
        }
    }

    private func loadSize() {
        if let path = try? StorePaths.defaultDatabasePath(),
           let attrs = try? FileManager.default.attributesOfItem(atPath: path),
           let bytes = attrs[.size] as? Int64 {
            sizeText = ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
        }
    }
}

// MARK: - Tutorials

struct WhoopTutorialsView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.whoopleRestyleActive) private var whoopleRestyleActive
    @State private var showHow = false
    @State private var showScoring = false

    var body: some View {
        Group {
            if whoopleRestyleActive {
                WhooplePushPageShell(contextLine: "TUTORIALS") {
                    tutorialsContent
                }
                .navigationBarBackButtonHidden(true)
            } else {
                ScrollView {
                    tutorialsContent
                        .padding(WhoopIOSDesign.pageMargin)
                }
                .whoopPageBackground()
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .principal) {
                        Text("TUTORIALS").font(WhoopType.labelCaps(13)).tracking(1.2).foregroundStyle(WhoopleRestylePalette.ink)
                    }
                }
                .toolbarColorScheme(nil, for: .navigationBar)
            }
        }
        .sheet(isPresented: $showHow) {
            HowNoopWorksView(onClose: { showHow = false })
                .environment(\.whoopleRestyleActive, whoopleRestyleActive)
        }
        .sheet(isPresented: $showScoring) {
            ScoringGuideView(onClose: { showScoring = false })
                .environment(\.whoopleRestyleActive, whoopleRestyleActive)
        }
    }

    private var tutorialsContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            tutorial("How Whoople works", "Sleep sorting, scores, calibration and where numbers come from.", "book") { showHow = true }
            tutorial("Scoring guide", "What Recovery, Effort and Rest mean and how they are computed.", "gauge.with.dots.needle.33percent") { showScoring = true }
            if whoopleRestyleActive {
                WhoopleCreamCard { firstWeekBody }
            } else {
                WhoopCard { firstWeekBody }
            }
        }
    }

    private var firstWeekBody: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("YOUR FIRST WEEK").font(WhoopType.rowCaps(12)).foregroundStyle(WhoopIOSDesign.inkSecondary(colorScheme, whoople: whoopleRestyleActive))
            step("Night 1-3", "Wear the device to sleep. Recovery and Rest calibrate to your baseline.")
            step("Day 4+", "Strain targets and the daily briefing are tuned to your own range.")
            step("Week 2", "Log journal answers. Insights unlocks once a behaviour has 5 yes and 5 no days.")
        }
    }

    private func tutorial(_ title: String, _ detail: String, _ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            WhoopCard {
                HStack(spacing: 14) {
                    Image(systemName: icon).font(.system(size: 20)).foregroundStyle(WhoopIOSDesign.strainBlue).frame(width: 28)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(title).font(WhoopType.cardTitle(16)).foregroundStyle(WhoopleRestylePalette.ink)
                        Text(detail).font(WhoopType.caption(12)).foregroundStyle(WhoopIOSDesign.textSecondary)
                            .multilineTextAlignment(.leading)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(WhoopIOSDesign.textTertiary)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func step(_ when: String, _ what: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(when).font(WhoopType.labelCaps(12)).foregroundStyle(WhoopleRestylePalette.ink).frame(width: 76, alignment: .leading)
            Text(what).font(WhoopType.body(14)).foregroundStyle(WhoopIOSDesign.textBody)
        }
    }
}

// MARK: - About + attribution

struct WhoopAboutView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.whoopleRestyleActive) private var whoopleRestyleActive

    private var version: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? WhoopleRestyleCopy.noData
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? WhoopleRestyleCopy.noData
        return "\(v) (build \(b))"
    }

    var body: some View {
        Group {
            if whoopleRestyleActive {
                WhooplePushPageShell(contextLine: "ABOUT") {
                    aboutContent
                }
                .navigationBarBackButtonHidden(true)
            } else {
                ScrollView {
                    aboutContent
                        .padding(WhoopIOSDesign.pageMargin)
                }
                .whoopPageBackground()
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .principal) {
                        Text("ABOUT").font(WhoopType.labelCaps(13)).tracking(1.2).foregroundStyle(WhoopleRestylePalette.ink)
                    }
                }
                .toolbarColorScheme(nil, for: .navigationBar)
            }
        }
    }

    private var aboutContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            aboutCard {
                VStack(alignment: .leading, spacing: 8) {
                    Text("WHOOPLE").font(WhoopType.title(20)).foregroundStyle(WhoopIOSDesign.inkValue(colorScheme, whoople: whoopleRestyleActive))
                    Text("Version \(version)").font(WhoopType.caption(12)).foregroundStyle(WhoopIOSDesign.inkSecondary(colorScheme, whoople: whoopleRestyleActive))
                    Text("A personal, on-device build of NOOP. Your data stays on this iPhone; there is no Whoople account or cloud.")
                        .font(WhoopType.body(14)).foregroundStyle(WhoopIOSDesign.inkSecondary(colorScheme, whoople: whoopleRestyleActive))
                }
            }
            aboutCard {
                VStack(alignment: .leading, spacing: 8) {
                    Text("ATTRIBUTION").font(WhoopType.rowCaps(12)).foregroundStyle(WhoopIOSDesign.inkSecondary(colorScheme, whoople: whoopleRestyleActive))
                    Text("Built on NOOP (PolyForm Noncommercial 1.0.0), an independent, unofficial local-first app. It is not affiliated with, endorsed by, or connected to WHOOP, Inc.; \"WHOOP\" identifies compatible hardware only.")
                        .font(WhoopType.body(14)).foregroundStyle(WhoopIOSDesign.inkSecondary(colorScheme, whoople: whoopleRestyleActive))
                    Text("Protocol and packages build on johnmiddleton12/my-whoop (WhoopProtocol, WhoopStore) and b-nnett/goose (WHOOP 5.0/MG). GRDB.swift (MIT) and other third-party components keep their own licences; see NOTICE and ATTRIBUTION.md in the NOOP source.")
                        .font(WhoopType.body(14)).foregroundStyle(WhoopIOSDesign.inkSecondary(colorScheme, whoople: whoopleRestyleActive))
                }
            }
            NavigationLink { NoopLimitationsView() } label: {
                aboutCard {
                    HStack {
                        Text("Known limitations").font(WhoopType.cardTitle(16)).foregroundStyle(WhoopIOSDesign.inkValue(colorScheme, whoople: whoopleRestyleActive))
                        Spacer()
                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(WhoopIOSDesign.inkTertiary(colorScheme, whoople: whoopleRestyleActive))
                    }
                }
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder private func aboutCard<Content: View>(@ViewBuilder content: @escaping () -> Content) -> some View {
        if whoopleRestyleActive {
            WhoopleCreamCard(content: content)
        } else {
            WhoopCard(content: content)
        }
    }
}

/// App Settings → Journal: the same customize screen the journal sheet opens, hosted as a page.
struct WhoopJournalSetupPage: View {
    @EnvironmentObject private var repo: Repository
    @StateObject private var catalog = JournalCatalogStore()
    @State private var importedQuestions: [String] = []

    var body: some View {
        WhoopJournalCustomizeView(catalog: catalog, importedQuestions: importedQuestions)
            .task {
                importedQuestions = Array(Set(await repo.journalEntries().map(\.question))).sorted()
            }
    }
}
#endif
