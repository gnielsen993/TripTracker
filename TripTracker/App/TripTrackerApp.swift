//
//  TripTrackerApp.swift
//  TripTracker
//

import SwiftUI
import SwiftData
import AuthenticationServices

@main
struct TripTrackerApp: App {
    @State private var themeManager = ThemeManager()
    @State private var syncStatusManager = SyncStatusManager()
    @State private var filterState = FilterState()
    @State private var importQueueManager = ImportQueueManager()

    let container: ModelContainer = {
        let schema = Schema(SchemaV4.models)

        // When running under XCTest, use an in-memory store so the test host
        // boots cleanly without requiring iCloud access. The environment key
        // "XCTestConfigurationFilePath" is set by the test runner in the host-app
        // process before any Swift code runs.
        let isTestEnvironment = ProcessInfo.processInfo
            .environment["XCTestConfigurationFilePath"] != nil

        let memConfig = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        if isTestEnvironment {
            if let c = try? ModelContainer(for: schema, configurations: [memConfig]) { return c }
            // Fallback: let SwiftData pick defaults for the model classes directly.
            if let c = try? ModelContainer(for: SchemaV4.SavedPlace.self) { return c }
            fatalError("TripTracker: ModelContainer init failed in test environment")
        }

        // Strategy 1: CloudKit-backed store (production path).
        let cloudConfig = ModelConfiguration(schema: schema, cloudKitDatabase: .automatic)
        if let container = try? ModelContainer(for: schema, configurations: [cloudConfig]) {
            return container
        }

        // Strategy 2: Local persistent store, no CloudKit (e.g., simulator without iCloud).
        let localConfig = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        if let container = try? ModelContainer(for: schema, configurations: [localConfig]) {
            return container
        }

        // Strategy 3: In-memory fallback — always boots, data not persisted.
        if let c = try? ModelContainer(for: schema, configurations: [memConfig]) { return c }
        fatalError("TripTracker: ModelContainer init failed in all fallback strategies")
    }()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(themeManager)
                .environment(syncStatusManager)
                .environment(filterState)
                .environment(importQueueManager)
                .preferredColorScheme(themeManager.mode.preferredColorScheme)
                .task {
                    // On launch, validate any stored Apple User ID. If the credential
                    // was revoked or removed, clear the stored ID so the sign-in banner
                    // appears correctly (T-05-02).
                    if let userID = syncStatusManager.appleUserID {
                        await checkSIWACredential(userID: userID)
                    }
                }
        }
        .modelContainer(container)
    }

    // MARK: - SIWA Credential Validation

    /// Checks the stored Apple User ID against the system credential state on every launch.
    /// Clears appleUserID if the authorization has been revoked or the credential is not found.
    /// Satisfies T-05-02: on-launch credential state check invalidation.
    private func checkSIWACredential(userID: String) async {
        let provider = ASAuthorizationAppleIDProvider()
        let state = try? await provider.credentialState(forUserID: userID)
        switch state {
        case .authorized:
            break  // Credential still valid — no action needed.
        case .revoked, .notFound, .transferred:
            // Revoked: credential invalidated by user. NotFound: credential removed.
            // Transferred: app moved to a new developer team — treat as signed-out so
            // the user is prompted to re-authenticate against the new team identity.
            syncStatusManager.appleUserID = nil
        default:
            break  // .couldNotDetermine or unknown — leave stored ID unchanged.
        }
    }
}
