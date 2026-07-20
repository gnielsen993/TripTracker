import Foundation
import Observation
import SwiftData

enum StartupPhase: Equatable, Sendable {
    case launching
    case ready
    case failed(String)

    var isFailure: Bool {
        if case .failed = self { return true }
        return false
    }
}

enum StartupTiming {
    static let progressGrace: Duration = .milliseconds(700)
}

/// Coordinates only work that must finish before the first interactive frame.
///
/// Production startup becomes ready as soon as the dependency graph and
/// SwiftData container are available. CloudKit and SIWA checks stay non-blocking.
/// Injected launch scenarios make delayed and failure behavior deterministic
/// without slowing real launches.
@Observable
@MainActor
final class StartupCoordinator<Output> {
    typealias StartupWork = @MainActor () async throws -> Output

    private let progressGrace: Duration
    private let work: StartupWork
    private var isRunning = false

    private(set) var phase: StartupPhase = .launching
    private(set) var isShowingProgress = false
    private(set) var output: Output?

    init(
        progressGrace: Duration = StartupTiming.progressGrace,
        work: @escaping StartupWork
    ) {
        self.progressGrace = progressGrace
        self.work = work
    }

    func start() async {
        guard phase == .launching, !isRunning else { return }
        await runAttempt()
    }

    func retry() async {
        guard phase.isFailure, !isRunning else { return }
        phase = .launching
        await runAttempt()
    }

    private func runAttempt() async {
        isRunning = true
        isShowingProgress = false

        let progressTask = Task { @MainActor [weak self] in
            guard let self else { return }
            try? await Task.sleep(for: progressGrace)
            guard !Task.isCancelled, phase == .launching else { return }
            isShowingProgress = true
        }

        do {
            output = try await work()
            phase = .ready
        } catch {
            phase = .failed("Your data is still safe. Check the app's access and try again.")
        }

        progressTask.cancel()
        isShowingProgress = false
        isRunning = false
    }
}

extension StartupCoordinator where Output == ModelContainer {
    static func live(arguments: [String] = ProcessInfo.processInfo.arguments) -> StartupCoordinator<ModelContainer> {
        let delay = arguments
            .first { $0.hasPrefix("-ui-testing-startup-delay=") }
            .flatMap { Double($0.split(separator: "=", maxSplits: 1).last ?? "") }
        let shouldFailFirstAttempt = arguments.contains("-ui-testing-startup-failure")
        var attempt = 0

        return StartupCoordinator<ModelContainer> {
            attempt += 1

            if let delay, delay > 0 {
                try await Task.sleep(for: .seconds(delay))
            } else {
                // Give SwiftUI one scheduling opportunity to replace the system
                // launch screen; this is not a timed or artificial loading delay.
                await Task.yield()
            }

            if shouldFailFirstAttempt && attempt == 1 {
                throw StartupSimulationError.firstAttempt
            }

            return try await Task.detached(priority: .userInitiated) {
                try ModelContainerFactory.make()
            }.value
        }
    }
}

enum ModelContainerFactory {
    nonisolated static func make(
        isTestEnvironment: Bool = ProcessInfo.processInfo
            .environment["XCTestConfigurationFilePath"] != nil
    ) throws -> ModelContainer {
        let schema = Schema(SchemaV4.models)
        let memoryConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)

        if isTestEnvironment {
            if let container = try? ModelContainer(for: schema, configurations: [memoryConfiguration]) {
                return container
            }
            if let container = try? ModelContainer(for: SchemaV4.SavedPlace.self) {
                return container
            }
            throw StartupContainerError.unavailable
        }

        let cloudConfiguration = ModelConfiguration(schema: schema, cloudKitDatabase: .automatic)
        if let container = try? ModelContainer(for: schema, configurations: [cloudConfiguration]) {
            return container
        }

        let localConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        if let container = try? ModelContainer(for: schema, configurations: [localConfiguration]) {
            return container
        }

        if let container = try? ModelContainer(for: schema, configurations: [memoryConfiguration]) {
            return container
        }

        throw StartupContainerError.unavailable
    }
}

private enum StartupSimulationError: Error {
    case firstAttempt
}

private enum StartupContainerError: Error {
    case unavailable
}
