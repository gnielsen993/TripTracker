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
    @Environment(OnboardingState.self) private var onboardingState
    @Environment(\.colorScheme) private var systemScheme
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var pendingImportURL: URL?
    @State private var pendingDocumentPlacemarks: [KMLPlacemark]?
    @State private var shouldOpenFirstPlaceFlow = false
    @State private var isAddingFirstPlace = false
    // NAV-01 / D-01: Map-first 5-tab lineup. selectedTab drives pill + empty-state closures.
    // D-02: dead Home tab deleted entirely. D-03: SavedPlacesMapView is tab 0 (hero). D-07: Passport rename.
    @State private var selectedTab: Int = 0

    var body: some View {
        let theme = themeManager.theme(for: systemScheme)
        // Tab order: Map(0) · Places(1) · Passport(2) · Planner(3) · Settings(4)
        // RESEARCH Example 3 / UI-SPEC §RootView TabView (lines 171-181).
        ZStack {
            TabView(selection: $selectedTab) {
                SavedPlacesMapView(onPlanAdventure: { selectedTab = 3 })
                    .tabItem { Label("Map", systemImage: "map") }
                    .tag(0)

                PlacesView()
                    .tabItem { Label("Places", systemImage: "mappin.and.ellipse") }
                    .tag(1)

                TrackingView(onNavigateToPlaces: { selectedTab = 1 })
                    .tabItem { Label("Passport", systemImage: "book.closed.fill") }
                    .tag(2)

                PlannerView()
                    .tabItem { Label("Planner", systemImage: "calendar") }
                    .tag(3)

                SettingsView()
                    .tabItem { Label("Settings", systemImage: "gearshape") }
                    .tag(4)
            }
            .tint(theme.colors.accent)
            .allowsHitTesting(!onboardingState.isPresented)
            .accessibilityHidden(onboardingState.isPresented)

            if onboardingState.isPresented {
                OnboardingView(
                    onExplore: {
                        onboardingState.complete()
                    },
                    onSaveFirstPlace: {
                        shouldOpenFirstPlaceFlow = true
                        onboardingState.complete()
                    }
                )
                .transition(.opacity)
                .zIndex(1)
            }
        }
        .environment(\.theme, theme)
        .animation(
            .easeOut(duration: reduceMotion ? theme.motion.quick : theme.motion.entranceReveal),
            value: onboardingState.isPresented
        )
        .onChange(of: onboardingState.isPresented) { _, isPresented in
            guard !isPresented, shouldOpenFirstPlaceFlow else { return }
            shouldOpenFirstPlaceFlow = false
            Task { @MainActor in
                await Task.yield()
                isAddingFirstPlace = true
            }
        }
        .sheet(isPresented: $isAddingFirstPlace) {
            AddPlaceView()
        }
        .task {
            // Start observing CKAccountChanged and perform initial account check.
            // .task runs once when RootView appears; the manager owns the observation lifetime.
            await syncStatusManager.start()
        }
        // Banner: safeAreaInset pushes content down instead of floating over navigation chrome.
        // Only shown when status != nil AND the user has not dismissed it for this session.
        .safeAreaInset(edge: .top, spacing: 0) {
            if syncStatusManager.status != nil && !syncStatusManager.isDismissedForSession {
                SyncStatusBanner()
            }
        }
        // Drain the App Group import queue when the app becomes active (D-02, Research Pattern 2).
        // Two-parameter form required: Pitfall 5 from RESEARCH.md.
        // CR-03: only drain when no import sheet is showing. An unconditional dequeue
        // either dismissed an in-progress ImportConfirmView (empty queue → nil) or
        // silently replaced its URL (non-empty queue) — losing the captured share when
        // the user backgrounds the app mid-review. Queued items are drained when the
        // current sheet dismisses (see .sheet onDismiss below).
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active && pendingImportURL == nil {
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
                // Web URL path (Plan 02 existing behaviour).
                // CR-03: same guard as the scenePhase drain — never replace a URL the
                // user is currently reviewing; the FIFO continues on sheet dismissal.
                if pendingImportURL == nil {
                    pendingImportURL = importQueueManager.dequeueFirst()
                }
            }
        }
        // FIFO import sheet — dismissing one presents the next if queued (D-02).
        // WR-07: the FIFO continuation lives on the sheet's onDismiss, which fires
        // for EVERY dismissal path — including interactive swipe-down, which never
        // invoked the closure passed into ImportConfirmView and left queued imports
        // stranded until the next scenePhase activation.
        .sheet(item: $pendingImportURL, onDismiss: {
            pendingImportURL = importQueueManager.dequeueFirst()
        }) { url in
            ImportConfirmView(
                sourceURL: url,
                viewModel: AddPlaceViewModel(context: modelContext),
                onDismiss: {
                    // Close the sheet; the FIFO continues in the sheet's onDismiss above.
                    pendingImportURL = nil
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
        .environment(OnboardingState(defaults: UserDefaults(suiteName: "RootViewPreview")!))
}
