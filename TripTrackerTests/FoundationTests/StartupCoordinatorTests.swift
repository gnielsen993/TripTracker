import Foundation
import Testing
@testable import TripTracker

@MainActor
struct StartupCoordinatorTests {
    @Test func fastStartupBecomesReadyWithoutProgress() async {
        let coordinator = StartupCoordinator(progressGrace: .seconds(1)) {}

        await coordinator.start()

        #expect(coordinator.phase == .ready)
        #expect(!coordinator.isShowingProgress)
    }

    @Test func delayedStartupRevealsProgressAfterGracePeriod() async throws {
        let coordinator = StartupCoordinator(progressGrace: .milliseconds(10)) {
            try await Task.sleep(for: .milliseconds(60))
        }

        let startup = Task { await coordinator.start() }
        try await Task.sleep(for: .milliseconds(30))

        #expect(coordinator.phase == .launching)
        #expect(coordinator.isShowingProgress)

        await startup.value
        #expect(coordinator.phase == .ready)
        #expect(!coordinator.isShowingProgress)
    }

    @Test func failureCanRetryAndRecover() async {
        var attempt = 0
        let coordinator = StartupCoordinator {
            attempt += 1
            if attempt == 1 { throw StartupTestError.firstAttempt }
        }

        await coordinator.start()
        #expect(coordinator.phase.isFailure)

        await coordinator.retry()
        #expect(coordinator.phase == .ready)
        #expect(attempt == 2)
    }
}

private enum StartupTestError: Error {
    case firstAttempt
}
