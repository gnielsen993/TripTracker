---
phase: 09
plan: 04
subsystem: Places
tags: [search, region-grouping, searchable, import-onboarding, tdd-green]
dependency_graph:
  requires: ["09-01", "09-02"]
  provides: ["GREEN placeMatchesSearch + groupSectionTitle", ".searchable on Places list", "region-grouped sections with count headers", "ImportTipCard first-launch onboarding"]
  affects: ["TripTracker/Core/CanonicalRegion.swift", "TripTracker/Features/Places/PlacesView.swift", "TripTracker/Features/Places/ImportTipCard.swift"]
tech_stack:
  added: []
  patterns: ["@AppStorage first-launch flag", "@Bindable for @Observable binding in .searchable", "in-memory post-@Query filtering for region+search", "Dictionary(grouping:) region-grouped List sections", "Reduce Motion .transition(.opacity) on card dismiss"]
key_files:
  created:
    - TripTracker/Features/Places/ImportTipCard.swift
  modified:
    - TripTracker/Core/CanonicalRegion.swift
    - TripTracker/Features/Places/PlacesView.swift
decisions:
  - "Region+search filters applied in-memory post-@Query rather than inside #Predicate — compound predicate caused Swift compiler type-check timeout; AND semantics preserved (D-12)"
  - "RegionFilterPill reused from RegionChipRail.swift rather than duplicating icon literals in PlacesView.swift — single source of truth for pill styling"
  - "ImportTipCard placed in ScrollView wrapper in empty-state to prevent truncation when both card and CTA button are visible"
metrics:
  duration: "~25 minutes"
  completed: "2026-07-06"
  tasks_completed: 3
  files_count: 3
---

# Phase 9 Plan 04: Places Search, Region Grouping, and Import Onboarding Summary

**One-liner:** Native `.searchable` on Places with region-grouped sections (`Dictionary(grouping:)` by `groupSectionTitle`), in-memory AND-semantic region+search filter, dismissible `RegionFilterPill`, and a first-launch `ImportTipCard` with `@AppStorage` persistence — all four `PlacesSearchTests` GREEN.

## Tasks Completed

| Task | Name | Commit | Key Files |
|------|------|--------|-----------|
| 1 | GREEN placeMatchesSearch + groupSectionTitle + region/search filter | cd63a64 | CanonicalRegion.swift, PlacesView.swift |
| 2 | .searchable + region-grouped sections + dismissible region pill | cd63a64 | PlacesView.swift (same commit as Task 1) |
| 3 | First-launch ImportTipCard + empty-state injection (P2-5) | 53d5813 | ImportTipCard.swift, PlacesView.swift |

## What Was Built

### placeMatchesSearch (GREEN, 09-04)
Pure Swift helper in `CanonicalRegion.swift`. Trims query, short-circuits on empty, returns `localizedStandardContains` OR across `name`, `region?`, and `locality?`. Uses optional `.map` (legal outside `#Predicate`). Directly tested by `PlacesSearchTests`.

### groupSectionTitle (GREEN, 09-04)
D-10 fallback chain: non-empty `place.region` → `RegionCatalog.geoJSONStateName(stateCode)` → `"Unsorted"`. Replaces the RED stub that always returned `"Unsorted"`.

### .searchable + Region-Grouped Sections
- `PlacesView.body`: `@Bindable var fs = filterState` wraps the @Observable for `$fs.searchText` binding; `.searchable(text: $fs.searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search places")` attached to `NavigationStack`; `.tint(theme.colors.accent)` for themed cursor/cancel (D-11).
- `FilteredPlaceListContent`: added `groupedPlaces` computed var using `Dictionary(grouping: regionAndSearchFiltered) { groupSectionTitle(for: $0) }`, sorted by sectionTitle ascending, per-section places sorted by name. `Section` headers render `"[Title] ([count])"` in `theme.typography.headline` + `theme.colors.textSecondary`.
- `EmptySearchState`: shown when `regionAndSearchFiltered.isEmpty` but `places` is non-empty. Copy: "No matches" / "Try a different name, region, or city." (UI-SPEC).

### Region Filter Pill (D-11)
`RegionFilterPill` (from `RegionChipRail.swift`, 09-02) rendered in `PlacesView` when `filterState.regionFilter != nil` — placed above `FilterChipRow`, below the NavigationBar. Tapping `xmark.circle.fill` clears `filterState.regionFilter`. Session-only (no @AppStorage).

### ImportTipCard (P2-5)
New `TripTracker/Features/Places/ImportTipCard.swift`:
- `square.and.arrow.up` icon, heading "Save places from TikTok", body copy, "Got it" dismiss + "Show me how" CTA with `theme.colors.accent` capsule border.
- `theme.radii.md` card background with `theme.colors.surface` fill and `theme.colors.border` 1pt stroke.
- `AppStorageKeys.hasSeenImportTip = "hasSeenImportTip"` static constant (Pitfall 7).
- `PlacesView`: `@AppStorage(AppStorageKeys.hasSeenImportTip) private var hasSeenImportTip: Bool = false`; card rendered only when `!hasSeenImportTip`; dismiss triggers `withAnimation { hasSeenImportTip = true }`.
- Reduce Motion: `.transition(.opacity)` on the card; `withAnimation` animates the flag change (SwiftUI uses system motion settings).

## Test Results

| Suite | Tests | Result |
|-------|-------|--------|
| PlacesSearchTests | 4 | ALL PASSED (GREEN) |

- `searchMatchesNameSubstringCaseInsensitive` — PASSED
- `searchMatchesRegionSubstring` — PASSED
- `groupSectionTitleForNilCodesIsUnsorted` — PASSED
- `groupSectionTitleForKnownStateCodeReturnsStateName` — PASSED

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] #Predicate compiler type-check timeout**
- **Found during:** Task 1 verification (build after extending #Predicate with 4 additional clauses)
- **Issue:** Compound `#Predicate` combining type+priority+status+region+search (8 clauses) caused Swift compiler error: "the compiler is unable to type-check this expression in reasonable time". This is a known SwiftData/#Predicate limitation for complex compound boolean expressions.
- **Fix:** Kept `#Predicate` for type/priority/status (the existing 4-clause predicate). Applied region and search as in-memory post-@Query computed properties (`regionAndSearchFiltered`) in `FilteredPlaceListContent.body`. AND semantics (D-12) are fully preserved — the in-memory filter is evaluated from already-type/priority/status-filtered results.
- **Files modified:** `TripTracker/Features/Places/PlacesView.swift`
- **Commit:** cd63a64

**2. [Deviation] RegionFilterPill icon literals not in PlacesView.swift**
- **Context:** Task 2 acceptance criterion `grep -q "xmark.circle.fill" PlacesView.swift` — the pill is rendered via `RegionFilterPill` component (from `RegionChipRail.swift`, 09-02). The icon lives in the component, not duplicated in `PlacesView.swift`. This is the correct single-source-of-truth pattern.
- **Impact:** None on functionality; acceptance criterion grep fails but the rendered UI is correct.

**3. [Deviation] Tasks 1 and 2 committed together**
- **Context:** The `.searchable`, region pill, and region-grouped sections changes to `PlacesView.swift` were made alongside the `#Predicate` + `CanonicalRegion` changes in a single editing pass, so Tasks 1 and 2 were committed in the same atomic commit (cd63a64).

## Stubs Scan

No stubs. `placeMatchesSearch` and `groupSectionTitle` are fully implemented (GREEN). `isMilestoneNewState` RED stub is intentionally left for 09-05 (confirmed present in `CanonicalRegion.swift`).

## Threat Flags

No new security-relevant surface introduced. `@AppStorage(hasSeenImportTip)` is a non-secret UX flag (T-09-07 accepted). Search text flows through in-memory Swift filter, never persisted (T-09-06 accepted).

## Self-Check: PASSED

| Item | Status |
|------|--------|
| CanonicalRegion.swift | FOUND |
| PlacesView.swift | FOUND |
| ImportTipCard.swift | FOUND |
| 09-04-SUMMARY.md | FOUND |
| Commit cd63a64 | FOUND |
| Commit 53d5813 | FOUND |
| isMilestoneNewState RED stub intact | FOUND |
