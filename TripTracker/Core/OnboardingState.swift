import Foundation
import Observation

/// Owns the versioned first-run welcome state.
///
/// A version number lets a future release intentionally introduce a materially
/// different welcome without conflating that with a normal Settings replay.
@Observable
@MainActor
final class OnboardingState {
    static let currentVersion = 1
    static let completedVersionKey = "tt.onboarding.completedVersion"

    private let defaults: UserDefaults
    var isPresented: Bool

    var hasCompletedCurrentVersion: Bool {
        defaults.integer(forKey: Self.completedVersionKey) >= Self.currentVersion
    }

    init(
        defaults: UserDefaults = .standard,
        forcePresent: Bool = ProcessInfo.processInfo.arguments.contains("-ui-testing-present-onboarding"),
        forceCompleted: Bool = ProcessInfo.processInfo.arguments.contains("-ui-testing-complete-onboarding")
    ) {
        self.defaults = defaults

        if forceCompleted {
            defaults.set(Self.currentVersion, forKey: Self.completedVersionKey)
        }

        self.isPresented = forcePresent
            || defaults.integer(forKey: Self.completedVersionKey) < Self.currentVersion
    }

    func complete() {
        defaults.set(Self.currentVersion, forKey: Self.completedVersionKey)
        isPresented = false
    }

    /// Replays the welcome without changing whether this version was completed.
    func present() {
        isPresented = true
    }
}
