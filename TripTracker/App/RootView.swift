//
//  RootView.swift
//  TripTracker
//

import SwiftUI

struct RootView: View {
    @Environment(ThemeManager.self) private var themeManager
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

            PlannerView()
                .tabItem { Label("Planner", systemImage: "calendar") }

            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape") }
        }
        .tint(theme.colors.accent)
        .environment(\.theme, theme)
    }
}

#Preview {
    RootView()
        .environment(ThemeManager())
}
