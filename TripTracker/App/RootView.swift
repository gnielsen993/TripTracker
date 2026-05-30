//
//  RootView.swift
//  TripTracker
//

import SwiftUI
import SwiftData

struct RootView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(SyncStatusManager.self) private var syncStatusManager
    @Environment(FilterState.self) private var filterState
    @Environment(ImportQueueManager.self) private var importQueueManager
    @Environment(\.colorScheme) private var systemScheme
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.modelContext) private var modelContext

    @State private var pendingImportURL: URL?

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
        // Drain the App Group import queue when the app becomes active (D-02, Research Pattern 2).
        // Two-parameter form required: Pitfall 5 from RESEARCH.md.
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                pendingImportURL = importQueueManager.dequeueFirst()
            }
        }
        // Same-session fallback: openURL fires when the app is already foreground (Research A5).
        .onOpenURL { _ in
            pendingImportURL = importQueueManager.dequeueFirst()
        }
        // FIFO import sheet — dismissing one presents the next if queued (D-02).
        .sheet(item: $pendingImportURL) { url in
            ImportConfirmView(
                sourceURL: url,
                viewModel: AddPlaceViewModel(context: modelContext),
                onDismiss: {
                    // After the user dismisses, check for further queued items (D-02 FIFO).
                    pendingImportURL = importQueueManager.dequeueFirst()
                }
            )
        }
    }
}

// MARK: - URL Identifiable conformance for .sheet(item:)

// `.sheet(item:)` requires `Binding<URL?>` where URL is `Identifiable`.
// URL is a value type that naturally identifies by its absoluteString.
extension URL: @retroactive Identifiable {
    public var id: String { absoluteString }
}

#Preview {
    RootView()
        .environment(ThemeManager())
        .environment(SyncStatusManager())
        .environment(FilterState())
        .environment(ImportQueueManager(suiteName: nil))
}
