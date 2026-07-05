//
//  SyncStatusManager.swift
//  TripTracker
//
//  Observes CKAccountChanged and surfaces sync state to the UI.
//  Mirrors ThemeManager pattern. Apple User ID stored in UserDefaults
//  under "tt.auth.appleUserID". Per D-01.
//

import Observation
import CloudKit

/// Observes CloudKit account status and stores the Sign in with Apple user identity.
/// Mirrors the ThemeManager pattern: @Observable @MainActor, injected via .environment()
/// at app root, backed by UserDefaults for the Apple User ID.
@Observable
@MainActor
final class SyncStatusManager {

    // MARK: - UserDefaults Key

    private static let userIDKey = "tt.auth.appleUserID"

    // MARK: - Dependencies

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    // MARK: - Published State

    /// Current sync status. nil means no banner should be shown.
    /// Starts nil so no banner appears on fresh launch.
    private(set) var status: SyncStatus? = nil

    // MARK: - Apple User ID (SIWA credential storage)

    /// The Apple User ID (credential.user) from the most recent SIWA sign-in.
    /// Stored in UserDefaults using the "tt.auth.appleUserID" key.
    /// Setting to nil removes the stored value (sign-out contract per D-02).
    var appleUserID: String? {
        get { defaults.string(forKey: Self.userIDKey) }
        set {
            if let id = newValue {
                defaults.set(id, forKey: Self.userIDKey)
            } else {
                defaults.removeObject(forKey: Self.userIDKey)
            }
        }
    }

    // MARK: - Dismiss / Cooldown

    /// Set to true by the user tapping "x" dismiss on .notSignedIn / .iCloudUnavailable.
    /// Suppresses re-showing the banner for the session (cleared on next app launch via
    /// the in-memory property). `.synced` is auto-dismissed separately by checkAccountStatus.
    private(set) var isDismissedForSession: Bool = false

    /// Dismiss the banner for the current session. The status value is preserved so
    /// SyncStatusManager retains the true account state for other consumers; only the
    /// banner presentation is suppressed.
    func dismissBannerForSession() {
        isDismissedForSession = true
    }

    // MARK: - Lifecycle

    /// Handle for the background notification-observation task.
    /// Stored so start() is idempotent and stop() can cancel it cleanly.
    private var observationTask: Task<Void, Never>?

    /// Performs an initial account status check and registers for future CKAccountChanged
    /// notifications using the async notification stream (Swift 6 idiomatic — no @objc needed).
    /// Idempotent: subsequent calls while the task is running are no-ops.
    func start() async {
        guard observationTask == nil else { return }
        // Perform an immediate account status check.
        await checkAccountStatus()

        // Subscribe to future account changes via async stream (Swift 6 idiomatic).
        observationTask = Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: .CKAccountChanged) {
                await self?.checkAccountStatus()
            }
        }
    }

    /// Cancels the background observation task. Call when the manager is no longer needed.
    func stop() {
        observationTask?.cancel()
        observationTask = nil
    }

    // MARK: - Private

    private func checkAccountStatus() async {
        do {
            let accountStatus = try await CKContainer.default().accountStatus()
            switch accountStatus {
            case .available:
                status = .synced
                try? await Task.sleep(for: .seconds(2))
                // Only clear to nil if no other code path changed the status during the
                // sleep window (e.g., account flipped to .noAccount mid-sleep) (WR-01).
                if status == .synced {
                    status = nil
                }
            case .noAccount:
                status = .notSignedIn
            case .restricted, .temporarilyUnavailable:
                status = .iCloudUnavailable
            case .couldNotDetermine:
                status = nil
            @unknown default:
                status = nil
            }
        } catch {
            status = nil
        }
    }
}
