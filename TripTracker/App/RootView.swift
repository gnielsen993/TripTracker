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
    @State private var pendingDocumentPlacemarks: [KMLPlacemark]?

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
        // Branches on file URL vs. web URL:
        //   - .kmz / .kml file URL → parse and show KMZImportReviewView (IMPORT-06)
        //   - web URL → drain the App Group queue as before
        .onOpenURL { url in
            let ext = url.pathExtension.lowercased()
            if url.isFileURL && (ext == "kmz" || ext == "kml") {
                // Document import path (IMPORT-06).
                Task {
                    let accessed = url.startAccessingSecurityScopedResource()
                    defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                    do {
                        let data = try Data(contentsOf: url)
                        let parser = KMZParser()
                        let placemarks: [KMLPlacemark]
                        if ext == "kmz" {
                            placemarks = try parser.parse(kmzData: data)
                        } else {
                            placemarks = try parser.parse(kmlData: data)
                        }
                        await MainActor.run { pendingDocumentPlacemarks = placemarks }
                    } catch {
                        // Parse failure: clear state (non-blocking; no crash).
                        await MainActor.run { pendingDocumentPlacemarks = nil }
                    }
                }
            } else {
                // Web URL path (Plan 02 existing behaviour — unchanged).
                pendingImportURL = importQueueManager.dequeueFirst()
            }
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
        // KMZ/KML bulk review sheet (IMPORT-06, D-08, D-09).
        .sheet(isPresented: Binding(
            get: { pendingDocumentPlacemarks != nil },
            set: { if !$0 { pendingDocumentPlacemarks = nil } }
        )) {
            if let placemarks = pendingDocumentPlacemarks {
                KMZImportReviewView(
                    placemarks: placemarks,
                    onDismiss: { pendingDocumentPlacemarks = nil }
                )
            }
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
