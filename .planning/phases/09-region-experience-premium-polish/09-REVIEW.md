---
phase: 09-region-experience-premium-polish
reviewed: 2026-07-06T00:00:00Z
depth: standard
files_reviewed: 28
files_reviewed_list:
  - TripTracker/Core/CanonicalRegion.swift
  - TripTracker/Core/FilterState.swift
  - TripTracker/Core/MapClusterEngine.swift
  - TripTracker/Features/Map/ClusterAnnotationView.swift
  - TripTracker/Features/Map/RegionChipRail.swift
  - TripTracker/Features/Map/SavedPlacesMapView.swift
  - TripTracker/Features/Places/ImportTipCard.swift
  - TripTracker/Features/Places/PlaceDetailView.swift
  - TripTracker/Features/Places/PlacesView.swift
  - TripTracker/Features/Tracking/ParkDetailSheet.swift
  - TripTracker/Features/Tracking/TrailDetailSheet.swift
  - TripTracker/Features/Planner/ItineraryDraftView.swift
  - TripTracker/Shared/CelebrationOverlay.swift
  - TripTracker/Theme/Theme.swift
  - TripTracker/Features/Planner/MultiDaySetupView.swift
  - TripTracker/Features/Planner/DayTripSetupView.swift
  - TripTracker/Features/Planner/TripDetailView.swift
  - TripTracker/Features/Planner/PlannerView.swift
  - TripTracker/Features/Planner/Components/DaySection.swift
  - TripTracker/Features/Planner/Components/ItineraryStopRow.swift
  - TripTracker/Features/Planner/Components/TripCardView.swift
  - TripTracker/Features/Capture/AddPlaceConfirmView.swift
  - TripTracker/Features/Capture/ImportConfirmView.swift
  - TripTracker/Features/Map/FilterChipRow.swift
  - TripTracker/Features/Map/PlaceCardView.swift
  - TripTracker/Features/Tracking/ParksListView.swift
  - TripTracker/Features/Tracking/TrailsListView.swift
  - TripTracker/Features/Tracking/TrackingView.swift
findings:
  critical: 3
  warning: 8
  info: 3
  total: 14
status: needs-attention
---

# Phase 9: Code Review Report

**Reviewed:** 2026-07-06
**Depth:** standard
**Files Reviewed:** 28
**Status:** needs-attention

## Summary

Phase 9 delivered region chips, map density clustering, Places search with grouped sections, a celebration overlay, and a theme-token cleanup pass. The architecture is generally sound — the @Query-subview pattern is correctly applied, the Pitfall 4 (codesBefore snapshot) is handled properly in PlaceDetailView, and the Reduce Motion guard appears in all the right animation sites. Three blockers stand out: a reversed Reduce Motion animation logic in CelebrationOverlay that delivers the _wrong_ transition to reduced-motion users; a data-loss-class race condition when the user double-taps "Mark as Visited" on PlaceDetailView before the animation settles; and a region filter logic bug in PlacesView that silently shows all places when a non-US region chip (countryCode only, no stateCode) is active. Eight warnings follow, mostly animation logic reversals, a dangling MKMapItem reference in DayTripSetupView, a soundness gap in the cluster cell boundary, and missing accessibility traits.

---

## Critical Issues

### CR-01: CelebrationOverlay Reduce Motion logic is inverted — spring plays when motion is reduced, crossfade plays when motion is allowed

**File:** `TripTracker/Shared/CelebrationOverlay.swift:41-42`

**Issue:** The `transition` and `animation` arguments to the overlay are swapped relative to the stated spec (D-15). When `reduceMotion == true` the code applies `.transition(.opacity)` — a crossfade — which is correct. But the `animation` modifier applies `.easeInOut(duration: 0.3)` only when `reduceMotion == true` and `nil` when it is false. The design comment says "Motion ON: spring scale animation" and "Motion OFF (D-15): crossfade transition only". This means:

- When Reduce Motion is **off** (normal users): `animation` is `nil`, so the crossfade transition fires without timing — it snaps.
- When Reduce Motion is **on** (reduced-motion users): `animation` is `.easeInOut(0.3)`, so the easeInOut drives the scale spring _and_ gives motion to the transition — the opposite of what D-15 requires.

The stamp `scaleEffect` in `CelebrationOverlayContent` (line 79 and 102) correctly wraps with a conditional, but the outer modifier in `CelebrationOverlayModifier` defeats it for the transition.

```swift
// BROKEN (lines 41–42):
.transition(reduceMotion ? .opacity : .identity)
.animation(reduceMotion ? .easeInOut(duration: 0.3) : nil, value: isPresented)

// CORRECT — the transition used when motion is OFF should be .opacity (crossfade);
// the animation is only provided when motion is ON:
.transition(reduceMotion ? .opacity : .scale.combined(with: .opacity))
.animation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.6), value: isPresented)
```

The inner `CelebrationOverlayContent.onAppear` block (line 102) also passes `.none` to `withAnimation` when reduceMotion is true — that part is correct — but the outer modifier counteracts it by attaching an animation value regardless.

**Severity:** BLOCKER — Reduce Motion users get _more_ animation than standard users; this is an accessibility regression that violates WCAG 2.1 SC 2.3.3.

---

### CR-02: Double-tap "Mark as Visited" can call `markVisited()` twice before `place.status` updates

**File:** `TripTracker/Features/Places/PlaceDetailView.swift:153-185`

**Issue:** The "Mark as Visited" button in `PlaceDetailView` has no `.disabled` guard during the mutation. The button is shown only when `place.status != .visited`, but SwiftData autosave is asynchronous — the status is not `.visited` until the next RunLoop cycle after `markVisited(place)` returns. A user who double-taps the button quickly (or VoiceOver double-tap) will:

1. Execute `markVisited(place)` on tap 1 — status change is queued but not yet committed.
2. Execute `markVisited(place)` on tap 2 — button is still visible because `place.status` hasn't reflected yet.

This can produce duplicate `CompletionRecord` entries or re-fire the milestone/celebration path for the same place, which is a data integrity issue for the `visitedAt` timestamp.

```swift
// Add a @State guard:
@State private var isMarkingVisited: Bool = false

// In the button action:
Button {
    guard !isMarkingVisited else { return }
    isMarkingVisited = true
    let codesBefore = Set(visitedPlaces.compactMap(\.stateCode).filter { !$0.isEmpty })
    markVisited(place)
    // ... rest of action
} label: { ... }
.disabled(isMarkingVisited)
// Reset after animation settles:
.onChange(of: place.status) { _, newStatus in
    if newStatus == .visited { isMarkingVisited = false }
}
```

The same gap exists in `ParkDetailSheet.swift:63` (park mark-visited) and `TrailDetailSheet.swift:62` (trail mark-completed). Those sheets are modal, reducing the likelihood, but the structural problem is present in all three.

**Severity:** BLOCKER — data integrity (duplicate records / duplicate celebration triggers).

---

### CR-03: Region filter logic in `FilteredPlaceListContent` produces wrong results for non-US country chips

**File:** `TripTracker/Features/Places/PlacesView.swift:175-179`

**Issue:** The region filter applies an AND between `stateCode` and `countryCode` conditions:

```swift
guard (regionStateCode == nil || place.stateCode == regionStateCode)
    && (regionCountryCode == nil || place.countryCode == regionCountryCode)
else { return false }
```

For a US state chip (e.g., Utah), `stateCode = "UT"` and `countryCode = "US"`. Since all US-state places have `countryCode == "US"`, the AND passes correctly.

For a non-US country chip (e.g., Iceland), `stateCode = nil` and `countryCode = "IS"`. The first clause is vacuously true (`nil == nil`), so the filter reduces to `place.countryCode == "IS"` — correct.

However: a place that has `stateCode = "UT"` and `countryCode = "US"` will be tested against an Iceland chip as: `(nil == nil || ...) && (place.countryCode == "IS")` → `true && false` → excluded. That part is fine. The bug manifests when `regionFilter` has **only** `countryCode` set (non-US chip) and a place has `countryCode = nil`. The first clause: `nil == nil` → `true`. The second clause: `nil == "IS"` → `false`. So nil-countryCode places are correctly excluded. Seems okay.

The actual bug is subtler: `CanonicalRegion` for a US state always sets `countryCode = "US"` (line 54 of CanonicalRegion.swift). So when `filterState.regionFilter` is a Utah chip, `regionCountryCode = "US"`. Any international place with `countryCode = "IS"` would fail the country clause — correct. But any SavedPlace whose `countryCode` was not resolved (nil) will fail `place.countryCode == "US"` → excluded from Utah results even if it has `stateCode == "UT"`. A place manually saved before RegionResolver was implemented may have `stateCode = "UT"` and `countryCode = nil`, and it will be invisible when the Utah chip is active.

**Fix:** For US state chips, filter only on `stateCode`; for non-US country chips, filter only on `countryCode`. This matches how `deriveChips` and `cameraRegion` already work:

```swift
let passesRegion: Bool
if let sc = regionFilter?.stateCode {
    passesRegion = place.stateCode == sc
} else if let cc = regionFilter?.countryCode {
    passesRegion = place.countryCode == cc
} else {
    passesRegion = true
}
guard passesRegion else { return false }
```

**Severity:** BLOCKER — places with unresolved `countryCode` (legacy saves or offline captures) silently disappear from region-filtered results.

---

## Warnings

### WR-01: `DayTripSetupView` stores raw `[MKMapItem]` in `@State` — violates the Sendable rule documented in the codebase

**File:** `TripTracker/Features/Planner/DayTripSetupView.swift:41`

**Issue:** `@State private var searchResults: [MKMapItem] = []`. `MKMapItem` is not `Sendable`, and the codebase has a documented rule (MultiDaySetupViewModel line 149 comment: "MKMapItem is NOT Sendable and must never be stored in observable state"). `MultiDaySetupViewModel` correctly converts to `[PlaceLookupResult]` immediately. `DayTripSetupView` was not updated to the same pattern — it stores raw `MKMapItem` values in `@State` and passes them to the `selectLocation` helper, which reads `item.placemark.coordinate` from the @State reference. Under Swift 6 strict concurrency this will produce a warning (and is a latent crash risk if `MKMapItem` is mutated on a background thread).

**Fix:** Mirror `MultiDaySetupViewModel.scheduleSearch` — convert `MKMapItem` → `PlaceLookupResult` inside the `Task` before assigning to `@State`, then `selectLocation` takes a `PlaceLookupResult`.

---

### WR-02: `clusterFromMembers` force-unwraps `min()`/`max()` without a guard — will crash if called with empty array

**File:** `TripTracker/Core/MapClusterEngine.swift:131-134`

**Issue:**
```swift
let minLat = members.map(\.latitude).min()!
let maxLat = members.map(\.latitude).max()!
let minLon = members.map(\.longitude).min()!
let maxLon = members.map(\.longitude).max()!
```

`clusterFromMembers` is called from `computeClusters` only for cells with `count > 1`, so in practice `members` is never empty. However the function signature is `func clusterFromMembers(_ members: [CLLocationCoordinate2D]) -> PlaceCluster` with no precondition documented. If a future refactor passes an empty array (e.g., from a test or a changed filter), these four force-unwraps will crash with `Fatal error: Unexpectedly found nil`. Since the function is `private` the blast radius is limited, but the defensive cost is near zero.

**Fix:** Add a guard at the top, or use `reduce` with an explicit initial value:
```swift
guard !members.isEmpty else {
    // This should never happen; callers guarantee count > 1.
    return PlaceCluster(center: .init(), count: 0, boundingRegion: .init())
}
```

---

### WR-03: `computeClusters` row/col clamping missing — places exactly on the max boundary produce an out-of-bounds cell index

**File:** `TripTracker/Core/MapClusterEngine.swift:96-98`

**Issue:**
```swift
let row = Int(floor((lat - minLat) / cellLat))
let col = Int(floor((lon - minLon) / cellLon))
```

A place whose `lat == maxLat` (exactly on the northern boundary) computes `(maxLat - minLat) / cellLat == Double(gridSize)`, so `row = gridSize`. With `gridSize = 5`, `row = 5` — a valid dictionary key, but it represents a sixth row that falls outside the intended `0..<gridSize` grid. The bounding-box inclusion check (`lat >= minLat && lat <= maxLat`) admits this edge case. The cluster bubble is not wrong per se (it gets its own cell), but it is counted separately from the cell at `row = gridSize - 1`, potentially preventing clustering of a pin right on the boundary with its nearest neighbor.

**Fix:** Clamp row and col after computing:
```swift
let row = min(Int(floor((lat - minLat) / cellLat)), gridSize - 1)
let col = min(Int(floor((lon - minLon) / cellLon)), gridSize - 1)
```

---

### WR-04: `ClusterAnnotationView` diameter growth formula uses integer division — `count - 9` / `10` truncates to zero for counts 10–18

**File:** `TripTracker/Features/Map/ClusterAnnotationView.swift:51`

**Issue:**
```swift
let extra = CGFloat(max(0, count - 9) / 10) * 4
```

`max(0, count - 9) / 10` is integer division. For `count = 14`: `(14 - 9) / 10 = 5 / 10 = 0`. The bubble stays at 36pt until `count >= 19`. The first growth step is at 19 (gives 10/10 = 1 → +4pt), 29 (+8pt), etc. The comment says "grows by 4pt per additional 10 places above 9" — but the actual behavior is "grows by 4pt per additional 10 places above 18". This is a cosmetic logic error that makes small clusters indistinguishable from medium-sized ones.

**Fix:** Convert to `Double` before dividing, or use explicit integer bucketing:
```swift
let extra = CGFloat(max(0, count - 9)) / 10.0 * 4.0
```

---

### WR-05: `sensoryFeedback` in `CelebrationOverlayModifier` fires on _both_ present and dismiss — two haptics per cycle

**File:** `TripTracker/Shared/CelebrationOverlay.swift:46`

**Issue:** `.sensoryFeedback(.success, trigger: isPresented)` fires whenever `isPresented` changes value — on the transition to `true` (desired) AND on the transition back to `false` (auto-dismiss or tap-to-dismiss). The user gets a `.success` haptic when the overlay disappears, which is semantically wrong and doubles the haptic feedback for every celebration.

**Fix:** Track the previous value via `onChange` and only fire when transitioning to `true`:
```swift
.onChange(of: isPresented) { _, newValue in
    if newValue {
        // Trigger programmatic haptic here, or use a separate @State trigger
        // that is only set to true, never back to false.
    }
}
```
Alternatively, store a one-shot `@State private var hapticTrigger: Int = 0` incremented only on present, and attach `sensoryFeedback` to that.

---

### WR-06: `RegionChipRail` re-derives chips on every render via a body-level `let` — unnecessarily expensive for large place lists

**File:** `TripTracker/Features/Map/RegionChipRail.swift:27`

**Issue:**
```swift
var body: some View {
    let chips = deriveChips(from: allPlaces)
```

`deriveChips` iterates the entire `allPlaces` array on every render of `RegionChipRail`. The chips are already de-duplicated and sorted, so the result is stable between renders as long as `allPlaces` hasn't changed. SwiftUI will re-render the view whenever `allPlaces` changes (correct), but it will also re-compute chips on unrelated parent re-renders triggered by `filterState` mutations (region chip tap, search text changes). For <= 500 places this is O(n) and acceptable, but the phase context acknowledges the 500-place design ceiling — a computed property or a cached value derived via `.onChange(of: allPlaces)` into `@State` is more correct.

This is a minor quality issue at current scale but will become more visible as place count grows. No fix required before ship, but a `@State private var chips` pattern initialized in `.onAppear` / `.onChange(of: allPlaces)` would be cleaner.

---

### WR-07: `PlacesView` region filter pill is shown inside a conditional on `filterState.regionFilter != nil`, but `RegionFilterPill` re-evaluates the same condition internally — the outer guard is redundant and misaligns with the pill's own nil check

**File:** `TripTracker/Features/Places/PlacesView.swift:78-84`

**Issue:**
```swift
if filterState.regionFilter != nil {
    HStack {
        RegionFilterPill()
        ...
    }
}
```

`RegionFilterPill` already guards on `if let active = filterState.regionFilter` inside its own body. The outer `!= nil` check in `PlacesView` is harmless but creates two layers of the same nil guard that must stay in sync. If `RegionFilterPill` is ever extended to show a non-nil state for something else (e.g., an "active search" indicator), the outer check in `PlacesView` would suppress it. This is a maintainability issue, not a logic bug today.

**Fix:** Remove the outer nil-check and rely solely on `RegionFilterPill`'s internal guard, consistent with how `SavedPlacesMapView` uses the pill (no outer guard).

---

### WR-08: `visitedIndicatorScale` is set to `1.2` but never reset to `1.0` — the scale permanently stays inflated after mark-visited

**File:** `TripTracker/Features/Places/PlaceDetailView.swift:157-160`

**Issue:**
```swift
withAnimation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.6)) {
    visitedIndicatorScale = 1.2
}
```

There is no corresponding animation back to `1.0`. The spring animation will physically overshoot and settle at `1.2` permanently. Without a return-to-1.0 animation, `visitedIndicatorScale` stays at 1.2 for the lifetime of the view. This value is never used visually in the code shown (no `scaleEffect(visitedIndicatorScale)` appears in the body), which means the animation is actually a no-op — but the intent per D-13 was an inline spring on the visited indicator. The state variable exists, but the `scaleEffect` modifier is missing from the visited status row.

**Fix (two parts):**
1. Apply the scale effect to the visited checkmark or row.
2. Animate back to 1.0 with a follow-up `withAnimation` after a short delay (spring overshoot returns to 1.0 naturally if `dampingFraction` < 1 and you restore the target):
```swift
withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) {
    visitedIndicatorScale = 1.2
}
// Spring will naturally return; to explicitly settle, add:
Task {
    try? await Task.sleep(for: .milliseconds(300))
    withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) {
        visitedIndicatorScale = 1.0
    }
}
```

---

## Info

### IN-01: `ImportTipCard` "Show me how" button calls `onDismiss` — it does nothing functionally different from "Got it"

**File:** `TripTracker/Features/Places/ImportTipCard.swift:61`

**Issue:** The "Show me how" button has a distinct CTA label implying it will teach the user something (open a tutorial, demo the share sheet, etc.), but it calls the same `onDismiss` closure as "Got it". Both buttons produce identical behavior. This is a product gap — either the CTA should trigger an actual tutorial/demo flow, or it should be removed to avoid misleading the user. At minimum, a `TODO` comment should document the intended behavior.

---

### IN-02: `MapPlaceListContent` in `SavedPlacesMapView` uses hardcoded `.caption` and `.secondary` system values in the empty-state text

**File:** `TripTracker/Features/Map/SavedPlacesMapView.swift:547-548`

**Issue:**
```swift
Text("No places in this area")
    .font(.caption)
    .foregroundStyle(.secondary)
```

These use raw system fonts/colors instead of theme tokens (`theme.typography.caption`, `theme.colors.textSecondary`). The project rule forbids hard-coded UI values outside `Theme/`. This is in a private inner view, but the rule applies uniformly.

**Fix:**
```swift
.font(theme.typography.caption)
.foregroundStyle(theme.colors.textSecondary)
```

---

### IN-03: `DayTripSetupView.searchLocation` spawns an untracked `Task` per keystroke with no cancellation

**File:** `TripTracker/Features/Planner/DayTripSetupView.swift:178-184`

**Issue:**
```swift
private func searchLocation(query: String) {
    ...
    Task {
        let results = try? await search.start()
        await MainActor.run {
            searchResults = results?.mapItems.prefix(5).map { $0 } ?? []
        }
    }
}
```

Every keystroke launches a new untracked `Task`. If the user types quickly, multiple `MKLocalSearch` requests are in flight simultaneously. The last one to complete wins and overwrites `searchResults`, regardless of whether it corresponds to the current query. `MultiDaySetupViewModel` solved this correctly with `searchTask?.cancel()` before each new search. `DayTripSetupView` predates that fix and was not updated. At low typing speed on a fast network this is invisible, but on a slow network it can display stale results.

**Fix:** Mirror `MultiDaySetupViewModel.scheduleSearch`: store a `@State private var searchTask: Task<Void, Never>?`, cancel it before each new search, and guard on `Task.isCancelled` before updating state.

---

_Reviewed: 2026-07-06_
_Reviewer: Claude (gsd-code-reviewer)_
_Depth: standard_
