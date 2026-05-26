//
//  RootView.swift
//  TripTracker
//

import SwiftUI

struct RootView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(SyncStatusManager.self) private var syncStatusManager
    @Environment(FilterState.self) private var filterState
    @Environment(\.colorScheme) private var systemScheme

    var body: some View {
        let theme = themeManager.theme(for: systemScheme)
        TabView {
            HomeView()
                .tabItem { Label("Home", systemImage: "house") }

            PlacesView()
                .tabItem { Label("Places", systemImage: "mappin.and.ellipse") }

            SavedPlacesMapView()
                .tabItem { Label("Map", systemImage: "map") }

            TrackingView()
                .tabItem { Label("Tracking", systemImage: "globe.americas.fill") }

            PlannerView()
                .tabItem { Label("Planner", systemImage: "calendar") }

            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape") }
        }
        .tint(theme.colors.accent)
        .environment(\.theme, theme)
        .task {
            // Start observing CKAccountChanged and perform initial account check.
            // .task runs once when RootView appears; the manager owns the observation lifetime.
            await syncStatusManager.start()
        }
        .overlay(alignment: .top) {
            if syncStatusManager.status != nil {
                SyncStatusBanner()
            }
        }
    }
}

#Preview {
    RootView()
        .environment(ThemeManager())
        .environment(SyncStatusManager())
}
