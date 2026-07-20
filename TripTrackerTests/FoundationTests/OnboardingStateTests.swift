import Foundation
import Testing
@testable import TripTracker

@MainActor
struct OnboardingStateTests {
    @Test func firstRunPresentsOnboarding() {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        let state = OnboardingState(defaults: defaults, forcePresent: false)

        #expect(state.isPresented)
        #expect(!state.hasCompletedCurrentVersion)
    }

    @Test func completingPersistsAcrossInstances() {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        let firstState = OnboardingState(defaults: defaults, forcePresent: false)

        firstState.complete()
        let returningState = OnboardingState(defaults: defaults, forcePresent: false)

        #expect(!firstState.isPresented)
        #expect(returningState.hasCompletedCurrentVersion)
        #expect(!returningState.isPresented)
    }

    @Test func replayDoesNotEraseCompletion() {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        let state = OnboardingState(defaults: defaults, forcePresent: false)
        state.complete()

        state.present()

        #expect(state.isPresented)
        #expect(state.hasCompletedCurrentVersion)
    }

    @Test func forcedPresentationSupportsDeterministicUITesting() {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        defaults.set(OnboardingState.currentVersion, forKey: OnboardingState.completedVersionKey)

        let state = OnboardingState(defaults: defaults, forcePresent: true)

        #expect(state.isPresented)
    }
}
