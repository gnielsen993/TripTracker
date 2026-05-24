//
//  TripTrackerApp.swift
//  TripTracker
//

import SwiftUI
import SwiftData

@main
struct TripTrackerApp: App {
    @State private var themeManager = ThemeManager()

    let container: ModelContainer = {
        let schema = Schema(SchemaV1.models)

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
            if let c = try? ModelContainer(for: SchemaV1.SavedPlace.self) { return c }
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
        // Final safety net — let SwiftData determine container from model type.
        // swiftlint:disable:next force_try
        return try! ModelContainer(for: SchemaV1.SavedPlace.self)
    }()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(themeManager)
                .preferredColorScheme(themeManager.mode.preferredColorScheme)
        }
        .modelContainer(container)
    }
}
