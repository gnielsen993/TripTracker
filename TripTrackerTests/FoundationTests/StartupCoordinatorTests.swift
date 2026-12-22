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
        // Startup finishes when the test says so. Racing two short sleeps failed
        // whenever the whole suite kept the main actor busy.
        let (gate, release) = AsyncStream.makeStream(of: Void.self)
        let coordinator = StartupCoordinator(progressGrace: .milliseconds(10)) {
            for await _ in gate {}
        }

        let startup = Task { await coordinator.start() }
        let deadline = ContinuousClock.now + .seconds(10)
        while !coordinator.isShowingProgress, ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(5))
        }

        #expect(coordinator.phase == .launching)
        #expect(coordinator.isShowingProgress)

        release.finish()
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
