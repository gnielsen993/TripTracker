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
        let config = ModelConfiguration(
            schema: schema,
            cloudKitDatabase: .automatic
        )
        do {
            return try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }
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
