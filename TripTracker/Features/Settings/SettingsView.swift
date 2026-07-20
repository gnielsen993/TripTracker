//
//  SettingsView.swift
//  TripTracker
//

import SwiftUI
import SwiftData
import AuthenticationServices
import UniformTypeIdentifiers

// MARK: - BackupDocument

/// FileDocument wrapper for a JSON backup Data blob, used with .fileExporter.
/// Pattern 4 from 06-RESEARCH.md.
struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }

    let data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        guard let fileData = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.data = fileData
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

// MARK: - SettingsView

struct SettingsView: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var modelContext
    @Environment(SyncStatusManager.self) private var syncStatusManager
    @Environment(OnboardingState.self) private var onboardingState

    // Export state
    @State private var isShowingExporter: Bool = false
    @State private var exportDocument: BackupDocument? = nil
    @State private var exportURL: URL? = nil
    @State private var exportErrorMessage: String? = nil
    @State private var isExporting: Bool = false

    // Restore state (SETT-03)
    @State private var isShowingImporter: Bool = false
    @State private var pendingRestoreData: Data? = nil
    @State private var isShowingRestoreSheet: Bool = false
    @State private var restoreErrorMessage: String? = nil

    #if DEBUG
    // Seed feedback state (08-04) — compiled out of Release with the DEBUG section.
    @State private var isSeedRunning: Bool = false
    @State private var seedResultMessage: String? = nil
    #endif

    var body: some View {
        NavigationStack {
            List {
                Section("Appearance") {
                    ThemePicker()
                        .listRowBackground(theme.colors.surface)
                        .listRowInsets(EdgeInsets(
                            top: theme.spacing.l,
                            leading: theme.spacing.l,
                            bottom: theme.spacing.l,
                            trailing: theme.spacing.l
                        ))
                }

                Section("Location") {
                    VStack(alignment: .leading, spacing: theme.spacing.s) {
                        Text("Location Access")
                            .font(theme.typography.body)
                            .foregroundStyle(theme.colors.textPrimary)
                        Text("TripTracker uses your location for nearby places and local trip planning. Background location is never requested.")
                            .font(theme.typography.caption)
                            .foregroundStyle(theme.colors.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .listRowBackground(theme.colors.surface)
                    .listRowInsets(EdgeInsets(top: theme.spacing.l, leading: theme.spacing.l, bottom: theme.spacing.l, trailing: theme.spacing.l))
                }
                Section("Account") {
                    if syncStatusManager.appleUserID != nil {
                        // Signed-in state.
                        // WR-14: the sync indicator reflects CloudKit account status (the
                        // CKAccountChanged-driven state SyncStatusManager tracks), NOT the
                        // SIWA identity — SwiftData's CloudKit sync is keyed to the device's
                        // iCloud account and runs (or doesn't) regardless of SIWA state.
                        LabeledContent("iCloud Sync", value: iCloudSyncStatusLabel)
                            .listRowBackground(theme.colors.surface)
                            .listRowInsets(EdgeInsets(
                                top: theme.spacing.l,
                                leading: theme.spacing.l,
                                bottom: theme.spacing.l,
                                trailing: theme.spacing.l
                            ))
                        Button(role: .destructive) {
                            // Sign out: clear the stored Apple User ID only.
                            // Data is NOT deleted (D-02). WR-14: CloudKit sync is keyed to
                            // the device's iCloud account, not SIWA — signing out of SIWA
                            // does NOT pause sync.
                            syncStatusManager.appleUserID = nil
                        } label: {
                            Text("Sign Out")
                        }
                        .listRowBackground(theme.colors.surface)
                        .listRowInsets(EdgeInsets(
                            top: theme.spacing.l,
                            leading: theme.spacing.l,
                            bottom: theme.spacing.l,
                            trailing: theme.spacing.l
                        ))
                    } else {
                        // Not-signed-in state: show SIWA button (no scopes — D-01)
                        SignInWithAppleButton(.signIn) { request in
                            request.requestedScopes = []
                        } onCompletion: { result in
                            // WR-10: shared handler covers .failure (previously ignored).
                            syncStatusManager.handleSignInCompletion(result)
                        }
                        .frame(height: 44)
                        .listRowBackground(theme.colors.surface)
                        .listRowInsets(EdgeInsets(
                            top: theme.spacing.l,
                            leading: theme.spacing.l,
                            bottom: theme.spacing.l,
                            trailing: theme.spacing.l
                        ))

                        // WR-10: surface a failed sign-in attempt inline.
                        if let signInError = syncStatusManager.signInErrorMessage {
                            Text(signInError)
                                .font(theme.typography.caption)
                                .foregroundStyle(theme.colors.warning)
                                .listRowBackground(theme.colors.surface)
                                .listRowInsets(EdgeInsets(
                                    top: theme.spacing.s,
                                    leading: theme.spacing.l,
                                    bottom: theme.spacing.s,
                                    trailing: theme.spacing.l
                                ))
                        }
                    }
                }

                // MARK: Backup Section (SETT-02, D-08)
                Section("Backup") {
                    // Export button — triggers prepareExport() which builds
                    // the temp file and then presents both export surfaces.
                    Button {
                        Task { await prepareExport() }
                    } label: {
                        if isExporting {
                            HStack(spacing: theme.spacing.s) {
                                ProgressView()
                                    .tint(theme.colors.accent)
                                Text("Preparing backup…")
                                    .font(theme.typography.body)
                                    .foregroundStyle(theme.colors.textSecondary)
                            }
                        } else {
                            Text("Export Backup…")
                                .font(theme.typography.body)
                                .foregroundStyle(theme.colors.accent)
                        }
                    }
                    .disabled(isExporting)
                    .listRowBackground(theme.colors.surface)
                    .listRowInsets(EdgeInsets(
                        top: theme.spacing.l,
                        leading: theme.spacing.l,
                        bottom: theme.spacing.l,
                        trailing: theme.spacing.l
                    ))

                    // ShareLink — D-08 share sheet path (AirDrop, Mail, Messages).
                    // URL-based ShareLink reliably shows "Save to Files" on iOS 16+.
                    // (Transferable-based ShareLink has a known Save-to-Files bug FB11766691.)
                    if let exportURL {
                        ShareLink(
                            item: exportURL,
                            preview: SharePreview(
                                "TripTracker Backup",
                                icon: Image(systemName: "doc.badge.arrow.up")
                            )
                        ) {
                            Label("Share Backup…", systemImage: "square.and.arrow.up")
                                .font(theme.typography.body)
                                .foregroundStyle(theme.colors.accent)
                        }
                        .listRowBackground(theme.colors.surface)
                        .listRowInsets(EdgeInsets(
                            top: theme.spacing.l,
                            leading: theme.spacing.l,
                            bottom: theme.spacing.l,
                            trailing: theme.spacing.l
                        ))

                        // Save to Files — D-08 fileExporter path (reliable Save-to-Files).
                        Button {
                            if exportDocument != nil {
                                isShowingExporter = true
                            }
                        } label: {
                            Label("Save to Files…", systemImage: "folder.badge.plus")
                                .font(theme.typography.body)
                                .foregroundStyle(theme.colors.accent)
                        }
                        .listRowBackground(theme.colors.surface)
                        .listRowInsets(EdgeInsets(
                            top: theme.spacing.l,
                            leading: theme.spacing.l,
                            bottom: theme.spacing.l,
                            trailing: theme.spacing.l
                        ))
                    }

                    if let errorMessage = exportErrorMessage {
                        Text(errorMessage)
                            .font(theme.typography.caption)
                            .foregroundStyle(.red)
                            .listRowBackground(theme.colors.surface)
                            .listRowInsets(EdgeInsets(
                                top: theme.spacing.s,
                                leading: theme.spacing.l,
                                bottom: theme.spacing.s,
                                trailing: theme.spacing.l
                            ))
                    }

                    // Restore button — SETT-03. Non-destructive merge; no role: .destructive.
                    Button {
                        restoreErrorMessage = nil
                        isShowingImporter = true
                    } label: {
                        Label("Restore from Backup…", systemImage: "tray.and.arrow.down")
                            .font(theme.typography.body)
                            .foregroundStyle(theme.colors.accent)
                    }
                    .listRowBackground(theme.colors.surface)
                    .listRowInsets(EdgeInsets(
                        top: theme.spacing.l,
                        leading: theme.spacing.l,
                        bottom: theme.spacing.l,
                        trailing: theme.spacing.l
                    ))

                    if let restoreErrorMessage {
                        Text(restoreErrorMessage)
                            .font(theme.typography.caption)
                            .foregroundStyle(theme.colors.warning)
                            .listRowBackground(theme.colors.surface)
                            .listRowInsets(EdgeInsets(
                                top: theme.spacing.s,
                                leading: theme.spacing.l,
                                bottom: theme.spacing.s,
                                trailing: theme.spacing.l
                            ))
                    }
                }

                Section("About") {
                    Button {
                        onboardingState.present()
                    } label: {
                        Label("Replay Welcome", systemImage: "sparkles.rectangle.stack")
                            .font(theme.typography.body)
                            .foregroundStyle(theme.colors.accent)
                    }
                    .listRowBackground(theme.colors.surface)
                    .listRowInsets(EdgeInsets(
                        top: theme.spacing.l,
                        leading: theme.spacing.l,
                        bottom: theme.spacing.l,
                        trailing: theme.spacing.l
                    ))

                    LabeledContent("Version", value: "1.0")
                }

                #if DEBUG
                // DEBUG-only performance profiling aid (D-12). Compiled out of Release.
                Section("Developer") {
                    Button {
                        guard !isSeedRunning else { return }
                        isSeedRunning = true
                        seedResultMessage = nil
                        Task {
                            let seeder = SeedGenerator(modelContainer: modelContext.container)
                            try? await seeder.seed500Places()
                            // Fetch current count so the message reflects total (not just 500 inserted).
                            let descriptor = FetchDescriptor<SavedPlace>()
                            let count = (try? modelContext.fetchCount(descriptor)) ?? 500
                            seedResultMessage = "Seeded 500 places (\(count) total)"
                            isSeedRunning = false
                        }
                    } label: {
                        HStack(spacing: theme.spacing.m) {
                            if isSeedRunning {
                                ProgressView()
                                    .progressViewStyle(.circular)
                                    .tint(theme.colors.accent)
                            } else {
                                Image(systemName: "hammer")
                                    .foregroundStyle(theme.colors.accent)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(isSeedRunning ? "Seeding…" : "Seed 500 Test Places")
                                    .font(theme.typography.body)
                                    .foregroundStyle(theme.colors.accent)
                                if let msg = seedResultMessage {
                                    Text(msg)
                                        .font(theme.typography.caption)
                                        .foregroundStyle(theme.colors.textSecondary)
                                }
                            }
                        }
                    }
                    .disabled(isSeedRunning)
                    .listRowBackground(theme.colors.surface)
                    .listRowInsets(EdgeInsets(
                        top: theme.spacing.l,
                        leading: theme.spacing.l,
                        bottom: theme.spacing.l,
                        trailing: theme.spacing.l
                    ))
                }
                #endif
            }
            .navigationTitle("Settings")
            .fileExporter(
                isPresented: $isShowingExporter,
                document: exportDocument ?? BackupDocument(data: Data()),
                contentType: .json,
                defaultFilename: exportURL?.lastPathComponent ?? "TripTracker-Backup.json"
            ) { result in
                switch result {
                case .success:
                    break
                case .failure(let error):
                    exportErrorMessage = error.localizedDescription
                }
            }
            // Restore import (SETT-03). Read Data WHILE the security scope is open,
            // on @MainActor; only Data (Sendable) is handed to BackupRestoreView /
            // the actor — the URL never crosses the actor boundary (Pitfall 2).
            .fileImporter(
                isPresented: $isShowingImporter,
                allowedContentTypes: [.json]
            ) { result in
                switch result {
                case .success(let url):
                    let didScope = url.startAccessingSecurityScopedResource()
                    defer { if didScope { url.stopAccessingSecurityScopedResource() } }
                    do {
                        pendingRestoreData = try Data(contentsOf: url)
                        isShowingRestoreSheet = true
                    } catch {
                        restoreErrorMessage = "Couldn't read the backup file: \(error.localizedDescription)"
                    }
                case .failure(let error):
                    restoreErrorMessage = error.localizedDescription
                }
            }
            .sheet(isPresented: $isShowingRestoreSheet) {
                if let data = pendingRestoreData {
                    BackupRestoreView(data: data) {
                        isShowingRestoreSheet = false
                        pendingRestoreData = nil
                    }
                }
            }
        }
    }

    // MARK: - iCloud Sync Status (WR-14)

    /// Sync row value derived from CloudKit account status — the variable that actually
    /// governs SwiftData's CloudKit sync — rather than the SIWA identity.
    private var iCloudSyncStatusLabel: String {
        switch syncStatusManager.status {
        case .iCloudUnavailable: "Unavailable"
        case .notSignedIn: "No iCloud account"
        case .synced, nil: "Active"
        }
    }

    // MARK: - Export Preparation

    /// Runs the export pipeline off the main thread via BackupRestoreActor,
    /// then stores the resulting URL and Data for the two export surfaces (D-08).
    @MainActor
    private func prepareExport() async {
        isExporting = true
        exportErrorMessage = nil
        exportURL = nil
        exportDocument = nil

        do {
            let actor = BackupRestoreActor(modelContainer: modelContext.container)
            let url = try await actor.exportBackup()
            let data = try Data(contentsOf: url)

            exportURL = url
            exportDocument = BackupDocument(data: data)
        } catch {
            exportErrorMessage = "Export failed: \(error.localizedDescription)"
        }

        isExporting = false
    }
}

#Preview {
    SettingsView()
        .environment(ThemeManager())
        .environment(SyncStatusManager())
        .environment(OnboardingState(defaults: UserDefaults(suiteName: "SettingsPreview")!))
        .environment(\.theme, Theme.resolve(preset: .forest, scheme: .light))
}
