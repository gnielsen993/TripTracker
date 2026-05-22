//
//  TripTrackerApp.swift
//  TripTracker
//

import SwiftUI
import SwiftData

@main
struct TripTrackerApp: App {
    @State private var themeManager = ThemeManager()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(themeManager)
                .preferredColorScheme(themeManager.mode.preferredColorScheme)
        }
        .modelContainer(for: SavedPlace.self)
    }
}
