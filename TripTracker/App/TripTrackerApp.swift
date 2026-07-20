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
    @State private var onboardingState = OnboardingState()
    @State private var startupCoordinator = StartupCoordinator<ModelContainer>.live()

    var body: some Scene {
        WindowGroup {
            AppEntryView(coordinator: startupCoordinator) {
                if let container = startupCoordinator.output {
                    RootView()
                        .environment(themeManager)
                        .environment(syncStatusManager)
                        .environment(filterState)
                        .environment(importQueueManager)
                        .environment(onboardingState)
                        .preferredColorScheme(themeManager.mode.preferredColorScheme)
                        .modelContainer(container)
                        .task {
                            // Credential and CloudKit checks remain non-blocking; neither
                            // delays the first interactive app frame.
                            if let userID = syncStatusManager.appleUserID {
                                await checkSIWACredential(userID: userID)
                            }
                        }
                    }
            }
        }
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
