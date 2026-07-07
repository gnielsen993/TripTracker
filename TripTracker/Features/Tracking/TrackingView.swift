//
//  TrackingView.swift
//  TripTracker
//
//  Root screen for the Passport tab. Full globe-hero assembly (03-07).
//
//  Layer structure (UI-SPEC §1 Surface Hierarchy):
//    Layer 0 (bottom): TrackingMapView — full-bleed UIViewRepresentable MKMapView globe
//    Layer 1 (top):    BottomSheetView — reused from Phase 2, same peek/full pattern
//
//  Sheet content:
//    Peek: stat chips + "Swipe up for parks & trails" hint + "Show all parks" toggle (D-06)
//    Full: custom Parks/Trails tab bar + tab content + StatsView
//
//  D-08 bottomInset fix (NAV-04):
//    A body-level GeometryReader reads geo.safeAreaInsets.bottom. The BottomSheetView
//    receives bottomInset: 49 + geo.safeAreaInsets.bottom so its peek offset subtracts
//    the tab bar (49pt chrome) + safe area from targetOffset — placing the sheet visibly
//    above the tab bar instead of mostly off-screen.
//    The GeometryReader is the OUTERMOST body wrapper; .task and .onChange modifiers
//    attach to the GeometryReader's result (RESEARCH.md Pitfall 1).
//
//  Stats recompute strategy (TRACK-07, Pitfall 6):
//    Three @Query properties — visitedPlaces, visitedParks, completedTrails — drive
//    three .onChange(of: count) closures that each call recomputeStats(context:).
//    @Query is reactive to SwiftData mutations, so any mark action in ParkDetailSheet
//    or TrailDetailSheet triggers the chain: @Query updates → .onChange fires → stats refresh.
//
//  Navigation bar: hidden — matches Map tab pattern.
//
//  TRACK-08: TrackingView contains only TrackingMapView (globe). No SavedPlace pins
//  composited — verified via grep gate in acceptance criteria.
//

import SwiftUI
import SwiftData
import MapKit

// MARK: - Tracking Tab Enum

enum TrackingTab {
    case parks
    case trails
}

// MARK: - Tracking View

struct TrackingView: View {
    // Injected by RootView (Task 2) — default no-op so #Preview and bare constructions compile.
    var onNavigateToPlaces: () -> Void = {}

    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var viewModel = TrackingViewModel()
    @State private var sheetState: SheetState = .peek
    @State private var selectedTab: TrackingTab = .parks

    // @Query properties for reactive stats recompute (Pitfall 6 — TRACK-07)
    // statusRaw == "visited" mirrors computeStats predicate (raw-string, not enum)
    @Query(filter: #Predicate<SavedPlace> { $0.statusRaw == "visited" })
    private var visitedPlaces: [SavedPlace]

    @Query(filter: #Predicate<NationalPark> { $0.isVisited == true })
    private var visitedParks: [NationalPark]

    @Query(filter: #Predicate<Trail> { $0.isCompleted == true })
    private var completedTrails: [Trail]

    var body: some View {
        // D-08 fix (NAV-04): GeometryReader is OUTERMOST so geo.safeAreaInsets.bottom
        // is non-zero (RESEARCH.md Pitfall 1 — inside .ignoresSafeArea(.all) it reads 0).
        // The .task and .onChange modifiers attach to this GeometryReader result, not inside it.
        GeometryReader { geo in
            ZStack(alignment: .bottom) {
                // Layer 0: Full-bleed globe (UIViewRepresentable)
                // TRACK-08: This is the ONLY map on this screen — no SavedPlace pins composited.
                // 08-03: targetRegion + frameToken drive re-frame on tab entry; animateReframe
                // respects Reduce Motion so the camera jump is instant when the flag is set.
                TrackingMapView(
                    visitedPolygons: viewModel.visitedPolygons,
                    visitedParkAnnotations: viewModel.visitedParkAnnotations,
                    allParkAnnotations: viewModel.allParkAnnotations,
                    showAllParks: viewModel.showAllParks,
                    accentColor: UIColor(theme.colors.accent),
                    targetRegion: viewModel.visitedRegion,
                    frameToken: viewModel.globeFrameToken,
                    animateReframe: !reduceMotion
                )
                .ignoresSafeArea(.all)

                // Layer 1: Reused BottomSheetView — same component as Map tab (Phase 2).
                // bottomInset: 49pt tab bar chrome + dynamic safe area so the peek
                // rests above the tab bar (D-08 fix).
                BottomSheetView(state: $sheetState, bottomInset: 49 + geo.safeAreaInsets.bottom) {
                    VStack(spacing: 0) {

                    // MARK: Peek header (always visible in both states)
                    // NAV-05 / D-09: show guided empty state when no visited data exists;
                    // show stat chips when user has at least one visited item.
                    Group {
                        if visitedPlaces.isEmpty && visitedParks.isEmpty && completedTrails.isEmpty {
                            PassportEmptyState(onMarkVisited: onNavigateToPlaces)
                                .padding(.horizontal, theme.spacing.xl)
                                .padding(.vertical, theme.spacing.m)
                        } else {
                            // Data state: compact stat chips + show-all-parks toggle
                            HStack(alignment: .center, spacing: theme.spacing.m) {
                                // Compact stat chips: Places / States / Parks (UI-SPEC §3)
                                HStack(spacing: theme.spacing.s) {
                                    StatChipView(value: viewModel.stats.placesVisited, label: "Places")
                                    StatChipView(value: viewModel.stats.statesVisited, label: "States")
                                    StatChipView(value: viewModel.stats.parksVisited, label: "Parks")
                                }

                                Spacer()

                                // D-06: "Show all parks" toggle in sheet header, not Settings
                                VStack(alignment: .trailing, spacing: theme.spacing.xs) {
                                    Text("All parks")
                                        .font(theme.typography.caption)
                                        .foregroundStyle(
                                            viewModel.showAllParks
                                                ? theme.colors.accent
                                                : theme.colors.textSecondary
                                        )
                                    Toggle("All parks", isOn: $viewModel.showAllParks)
                                        .labelsHidden()
                                        .toggleStyle(.switch)
                                        .accessibilityLabel("Show all parks toggle, \(viewModel.showAllParks ? "on" : "off")")
                                }
                            }
                            .padding(.horizontal, theme.spacing.xl)
                            .padding(.top, theme.spacing.m)
                            // 08-03: add explicit bottom padding so stat-chip labels clear the
                            // rounded sheet corner and the iOS 26 floating tab bar. The tab bar
                            // sits above the sheet's visible area (handled by bottomInset at the
                            // call site), but the chip labels need room above the corner radius.
                            .padding(.bottom, theme.spacing.l)

                            // Swipe-up hint (NAV-03 / UI-SPEC §3): visible in peek, hidden in full.
                            HStack(spacing: theme.spacing.xs) {
                                Image(systemName: "chevron.up")
                                    .font(theme.typography.caption)
                                    .foregroundStyle(theme.colors.textTertiary)
                                Text("Swipe up for parks & trails")
                                    .font(theme.typography.caption)
                                    .foregroundStyle(theme.colors.textSecondary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.bottom, theme.spacing.s)
                            .opacity(sheetState == .full ? 0 : 1)
                            .accessibilityHidden(sheetState == .full)
                        }
                    }
                    .animation(reduceMotion ? .none : .easeInOut(duration: 0.25),
                               value: visitedPlaces.isEmpty && visitedParks.isEmpty && completedTrails.isEmpty)

                    Divider()
                        .background(theme.colors.border)

                    // MARK: Full state content (below divider, grows when sheet is full)
                    if sheetState == .full {
                        // Full stats row (all 5 chips)
                        StatsView(stats: viewModel.stats)
                            .transition(.opacity)

                        // Custom two-button tab bar (no system Picker — UI-SPEC §4)
                        HStack(spacing: 0) {
                            TrackingTabButton(
                                label: "Parks",
                                systemImage: "building.columns.fill",
                                isActive: selectedTab == .parks
                            ) {
                                withAnimation(reduceMotion ? .none : .easeInOut(duration: 0.2)) {
                                    selectedTab = .parks
                                }
                            }

                            TrackingTabButton(
                                label: "Trails",
                                systemImage: "figure.hiking",
                                isActive: selectedTab == .trails
                            ) {
                                withAnimation(reduceMotion ? .none : .easeInOut(duration: 0.2)) {
                                    selectedTab = .trails
                                }
                            }
                        }
                        .padding(.horizontal, theme.spacing.xl)
                        .padding(.top, theme.spacing.s)

                        Divider()
                            .background(theme.colors.border)

                        // Tab content
                        Group {
                            if selectedTab == .parks {
                                ParksListView(
                                    isLoading: viewModel.isLoadingParks,
                                    errorMessage: viewModel.parksLoadError,
                                    onRefresh: {
                                        await viewModel.fetchParksIfNeeded(container: modelContext.container)
                                        let allParks = (try? modelContext.fetch(
                                            FetchDescriptor<NationalPark>()
                                        )) ?? []
                                        viewModel.buildParkAnnotations(from: allParks)
                                    }
                                )
                            } else {
                                TrailsListView()
                            }
                        }
                        .animation(reduceMotion ? .none : .easeInOut(duration: 0.2), value: selectedTab)
                    }
                }
            }
        }       // end ZStack
        }       // end GeometryReader — modifiers below attach to its result (RESEARCH.md Pitfall 1)
        .toolbarVisibility(.hidden, for: .navigationBar)

        // MARK: Fetch parks + load GeoJSON on appear
        .task {
            // 0. Seed bundled trails on first launch (idempotent — no-op if already seeded)
            TrailSeedLoader.seedIfNeeded(context: modelContext)

            // 1. Fetch NPS parks if cache is stale or empty
            await viewModel.fetchParksIfNeeded(container: modelContext.container)

            // 2. Build park annotations from freshly cached parks
            let allParks = (try? modelContext.fetch(FetchDescriptor<NationalPark>())) ?? []
            viewModel.buildParkAnnotations(from: allParks)

            // 3. Load GeoJSON fills for visited states and countries.
            // 08-02: build sets from canonical stateCode/countryCode (USPS 2-letter / ISO),
            // then translate each code to its GeoJSON feature name via RegionCatalog before
            // passing to loadGeoJSON (GeoJSON features use full names like "Utah", not "UT").
            // This is the single translation point — TrackingViewModel receives feature names.
            let visitedStateCodes = Set(visitedPlaces.compactMap { $0.stateCode }.filter { !$0.isEmpty })
            let visitedCountryCodes = Set(visitedPlaces.compactMap { $0.countryCode }.filter { !$0.isEmpty })
            let visitedRegions = Set(visitedStateCodes.compactMap { RegionCatalog.geoJSONStateName(forCode: $0) })
            let visitedCountries = Set(visitedCountryCodes.compactMap { RegionCatalog.geoJSONCountryName(forCode: $0) })
            await viewModel.loadGeoJSON(visitedRegions: visitedRegions, visitedCountries: visitedCountries)

            // 4. Compute initial stats
            viewModel.recomputeStats(context: modelContext)

            // 5. Re-frame the globe to visited content now that polygons are loaded (08-03).
            // requestGlobeReframe() increments globeFrameToken; TrackingMapView's updateUIView
            // detects the new token and calls setRegion with the current visitedRegion.
            viewModel.requestGlobeReframe()
        }

        // MARK: Pitfall 6 — Reactive stats recompute on any mark action (TRACK-07, T-03-21)
        // WR-04: observe the canonical codes (not .count) so membership changes that keep
        // the count constant — one place unmarked while another is marked, or a visited
        // place's location edited — still rebuild the GeoJSON fills. Mirrors the parks
        // observer fix (CR-05), which watches the full array for the same reason.
        .onChange(of: visitedPlaces.map { "\($0.stateCode ?? "")|\($0.countryCode ?? "")" }) { _, _ in
            viewModel.recomputeStats(context: modelContext)
            // 08-02: same canonical code → GeoJSON feature name translation as in .task above.
            // Single translation point per plan (TrackingView builds the sets before handing off).
            let visitedStateCodes = Set(visitedPlaces.compactMap { $0.stateCode }.filter { !$0.isEmpty })
            let visitedCountryCodes = Set(visitedPlaces.compactMap { $0.countryCode }.filter { !$0.isEmpty })
            let visitedRegions = Set(visitedStateCodes.compactMap { RegionCatalog.geoJSONStateName(forCode: $0) })
            let visitedCountries = Set(visitedCountryCodes.compactMap { RegionCatalog.geoJSONCountryName(forCode: $0) })
            // Use scheduleGeoJSONLoad to cancel any in-flight task before starting a new
            // one — prevents a visitedPolygons race on rapid mark/unmark actions (WR-06).
            viewModel.scheduleGeoJSONLoad(
                visitedRegions: visitedRegions,
                visitedCountries: visitedCountries
            )
        }

        // Use the full array (not just .count) so membership changes — including
        // un-marking a park — trigger a rebuild even when the count stays the same (CR-05).
        .onChange(of: visitedParks) { _, _ in
            viewModel.recomputeStats(context: modelContext)
            // Rebuild park annotations so globe pins update immediately
            let allParks = (try? modelContext.fetch(FetchDescriptor<NationalPark>())) ?? []
            viewModel.buildParkAnnotations(from: allParks)
        }

        .onChange(of: completedTrails.count) { _, _ in
            viewModel.recomputeStats(context: modelContext)
        }

        // 08-03: Re-frame the globe on tab re-entry so any accidental pan (e.g. to Antarctica)
        // is reset to visited content when the user returns to the Passport tab.
        // .onAppear fires on first appear AND on each tab re-entry; the .task above already
        // handles the initial load case (requestGlobeReframe after GeoJSON), so this onAppear
        // call is additive — a double increment on first appear is harmless (both resolve to
        // the same visited region). On subsequent tab returns, this is the sole trigger.
        .onAppear {
            viewModel.requestGlobeReframe()
        }
    }
}

// MARK: - Passport Empty State

/// Shown in the BottomSheetView peek area when all three visited @Query arrays are empty.
/// CTA calls `onMarkVisited` which RootView wires to `{ selectedTab = 1 }` (Places tab).
/// Adapts the PlannerView.emptyState layout pattern with UI-SPEC PassportEmptyState values.
private struct PassportEmptyState: View {
    var onMarkVisited: () -> Void

    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: theme.spacing.m) {
            Image(systemName: "globe.americas")
                .font(.system(size: 40)) // intentional: passport globe icon, between iconSmall and iconLarge for visual balance
                .foregroundStyle(theme.colors.accentMuted)

            Text("Your Passport is empty")
                .font(theme.typography.headline)
                .foregroundStyle(theme.colors.textPrimary)

            Text("Mark places, parks, and trails visited to fill your Passport.")
                .font(theme.typography.body)
                .foregroundStyle(theme.colors.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, theme.spacing.xl)

            Button(action: onMarkVisited) {
                Text("Mark a place visited")
                    .font(theme.typography.callout)
                    .fontWeight(.semibold)
                    .foregroundStyle(theme.colors.accent)
            }
            .accessibilityLabel("Mark a place visited")
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Tracking Tab Button

/// Custom tab bar button for the Parks/Trails selector in the full sheet state.
/// Uses accent text + 2 pt bottom border for active state; textTertiary for inactive.
/// No system Picker — custom tab bar for visual consistency with sheet aesthetic (UI-SPEC §4).
private struct TrackingTabButton: View {
    let label: String
    let systemImage: String
    let isActive: Bool
    let action: () -> Void

    @Environment(\.theme) private var theme

    var body: some View {
        Button(action: action) {
            VStack(spacing: theme.spacing.xs) {
                HStack(spacing: theme.spacing.xs) {
                    Image(systemName: systemImage)
                        .font(theme.typography.body)
                    Text(label)
                        .font(theme.typography.headline)
                }
                .foregroundStyle(isActive ? theme.colors.accent : theme.colors.textTertiary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, theme.spacing.s)

                // 2 pt bottom border for active tab (UI-SPEC §4)
                Rectangle()
                    .fill(isActive ? theme.colors.accent : Color.clear)
                    .frame(height: 2)
            }
        }
        .buttonStyle(.plain)
        .frame(minHeight: 44)
    }
}

#Preview {
    TrackingView()
        .environment(\.theme, Theme.resolve(preset: .forest, scheme: .light))
}
