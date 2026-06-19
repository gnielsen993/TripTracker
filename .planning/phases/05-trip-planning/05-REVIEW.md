---
phase: 05-trip-planning
reviewed: 2026-06-19T14:21:24Z
depth: standard
files_reviewed: 4
files_reviewed_list:
  - TripTracker/Core/FeasibilityEngine.swift
  - TripTracker/Features/Planner/ItineraryDraftView.swift
  - TripTracker/Features/Planner/MultiDaySetupView.swift
  - TripTracker/Features/Planner/Components/DaySection.swift
findings:
  critical: 1
  warning: 6
  info: 4
  total: 11
status: issues_found
---

# Phase 05: Code Review Report

**Reviewed:** 2026-06-19T14:21:24Z
**Depth:** standard
**Files Reviewed:** 4
**Status:** issues_found

## Summary

This review covers the 05-05 gap-closure changes that fixed three prior blockers:
per-day feasibility grouping (`feasibilityWarnings(for:)`), day-local `moveStop`/`deleteStop`
with contiguous `sortIndex`, and the rewired multi-day `List`/`Section` reorder/delete wiring.

The three frozen pure check functions (`checkExcessiveDriving`, `checkOverpackedStops`,
`checkBacktracking`) were NOT regressed — they retain their original signatures, defaults,
and logic, and `feasibilityWarnings(for:)` correctly delegates to them per day in ascending
`dayNumber` order with per-day `sortIndex` sorting. The single-day path is preserved
(day-trip stops carry `dayNumber == 1`, producing a single group). The new
`moveStop(for:)`/`deleteStop(for:)` sortIndex reassignment is contiguous, gap-free, and
preserves global day order — the `ItineraryEditingTests` cases confirm this for the move and
delete cases.

However, the multi-day edit wiring has one correctness defect that breaks drive-time display
after a reorder (refinement walks the *global* array while the displayed pill is computed from
*day-local* order, and these diverge once a non-terminal day is reordered; the affected legs are
never reset to a fresh haversine baseline). Several warnings concern double-counted drive legs in
feasibility, a debounce-free `MKLocalSearch` fired on every keystroke, and an unkeyed
feasibility-banner `ForEach` that collapses duplicate-message warnings. Details below.

## Critical Issues

### CR-01: Multi-day drive-time refinement uses global array indices but displayed pills are day-local — reordering a day corrupts its leg times with no haversine fallback

**File:** `TripTracker/Features/Planner/ItineraryDraftView.swift:564-574` (with `503-521`, `537-541`)
**Issue:**
`refineDriveTimes()` iterates the *flattened* `draft.stops` and refines leg `i` as the route
from `stops[i-1]` to `stops[i]`:

```swift
for i in 1..<stops.count {
    guard let prevCoord = stops[i - 1].coordinate,
          let currCoord = stops[i].coordinate else { continue }
    await viewModel.refineLeg(index: i, from: prevCoord, to: currCoord)
}
```

For a multi-day draft this crosses day boundaries. For global order
`[D1s0, D1s1, D2s0, D2s1]`, at `i = 2` it refines `D2s0.driveTimeSeconds` to the MKDirections
route from `D1s1 → D2s0` (a cross-day leg). `MultiDaySetupView` originally set `D2s0`'s value to
the **origin → D2s0** estimate (line 346), and the multi-day body never displays a pill for a
day's first stop (`if index > 0` on the day-local index, line 506), so the corrupted first-stop
value is merely hidden — tolerable on its own.

The defect surfaces on reorder. `moveStop(for:)` rebuilds `draft.stops` in day order and
`updateSortIndexes()` renumbers globally, but it does **not** recompute any `driveTimeSeconds`.
The `.onMove` closure (line 537) then calls `refineDriveTimes()`, which again refines by global
index. After moving a stop within a day, the stop now at day-local index 1 (whose pill IS
displayed) keeps the `driveTimeSeconds`/`isRefined` it carried for its *old* neighbor pair; the
move changed adjacency but no code reset the affected legs to a fresh haversine estimate. The
displayed pill therefore shows the drive time of a leg that no longer exists until — and only if —
the async MKDirections call for that global index succeeds. On refine failure (offline, throttled;
D-07 says "keep estimate"), the pill keeps the *stale* estimate for the wrong pair, with no "~"
correction signalling it is unreliable.

Root cause: `driveTimeSeconds` is a per-leg value bound to a (prev, curr) coordinate pair, but
`moveStop`/`deleteStop`/`addStop` mutate adjacency without re-deriving the affected legs. Refinement
is keyed to the global array, which interleaves cross-day legs that the day-local pills never want.

**Fix:** Recompute haversine leg estimates synchronously inside `moveStop`/`deleteStop`/`addStop`
(resetting `isRefined = false`) before launching async refinement, and key refinement to day-local
neighbors rather than the global array:

```swift
// After rebuilding draft.stops & updateSortIndexes():
func recomputeLegEstimates(routingService: DefaultRoutingService) {
    for dayNumber in dayNumbers {
        let dayStops = stops(for: dayNumber)
        for (localIndex, stop) in dayStops.enumerated() {
            guard let gIdx = draftIndex(of: stop) else { continue }
            if localIndex == 0 {
                draft.stops[gIdx].isRefined = false   // origin-estimate; no in-day predecessor
            } else if let prev = dayStops[localIndex - 1].coordinate,
                      let curr = stop.coordinate {
                draft.stops[gIdx].driveTimeSeconds =
                    routingService.estimatedDriveTime(from: prev, to: curr)
                draft.stops[gIdx].isRefined = false   // ~estimate until MKDirections confirms
            }
        }
    }
}
```

Then have `refineDriveTimes()` walk day-local pairs (skipping each day's first stop) so cross-day
adjacency never feeds a displayed pill:

```swift
for dayNumber in viewModel.dayNumbers {
    let dayStops = viewModel.stops(for: dayNumber)
    guard dayStops.count > 1 else { continue }
    for localIndex in 1..<dayStops.count {
        guard let prev = dayStops[localIndex - 1].coordinate,
              let curr = dayStops[localIndex].coordinate,
              let gIdx = viewModel.draftIndex(of: dayStops[localIndex]) else { continue }
        await viewModel.refineLeg(index: gIdx, from: prev, to: curr)
    }
}
```

(This also gives `draftIndex(of:)` a real consumer — see WR-05.)

## Warnings

### WR-01: Feasibility double-counts the origin (and cross-day) leg as in-day driving

**File:** `TripTracker/Features/Planner/MultiDaySetupView.swift:341-347` + `TripTracker/Core/FeasibilityEngine.swift:149`
**Issue:** Each day's first stop is given `driveTimeSeconds = origin → stop` (line 346) — and after
CR-01's global refinement, a prior-day's-last-stop → this-stop value. `feasibilityWarnings(for:)`
then sums **all** `driveTimeSeconds` in the day (`dayStops.reduce(0.0) { $0 + $1.driveTimeSeconds }`,
line 149) to test the 6h excessive-driving threshold. The origin→first-stop leg is not in-day
touring driving and inflates every day's total by one full leg, biasing `checkExcessiveDriving`
toward false positives — directly undermining the stated PLAN-03 goal that a multi-day trip "whose
individual days are each under 6h doesn't incorrectly warn." A long origin-to-region drive on day 1,
or any long cross-day transit, trips the warning even when actual touring is short.
**Fix:** Exclude each day's first stop from the drive-time sum, or store the origin leg separately:
```swift
let totalDrive = dayStops.dropFirst().reduce(0.0) { $0 + $1.driveTimeSeconds }
```
Add a unit test: a 7h origin leg on a day whose in-day legs total 1h must yield no `excessiveDriving`
warning.

### WR-02: `searchLocation` fires an unthrottled `MKLocalSearch` on every keystroke and ignores stale-response ordering

**File:** `TripTracker/Features/Planner/MultiDaySetupView.swift:252-266`
**Issue:** `onChange(of: locationQuery)` calls `searchLocation` on every character (≥2 chars), each
spawning a new detached `Task` with a live `MKLocalSearch`. There is no debounce and no
request-generation guard, so (a) typing "Southern Utah" issues ~10 network searches, and (b)
out-of-order responses can overwrite `searchResults` with results for a stale prefix
(`viewModel.searchResults = ...` keeps whichever Task finishes last). It also swallows errors with
`try?`, so transient failures are invisible.
**Fix:** Debounce with a cancellable task and re-check cancellation after the await:
```swift
private func searchLocation(query: String) {
    searchTask?.cancel()
    guard query.count >= 2 else { viewModel.searchResults = []; return }
    searchTask = Task {
        try? await Task.sleep(for: .milliseconds(300))
        guard !Task.isCancelled else { return }
        let request = MKLocalSearch.Request(); request.naturalLanguageQuery = query
        let results = try? await MKLocalSearch(request: request).start()
        guard !Task.isCancelled else { return }
        viewModel.searchResults = results?.mapItems.prefix(5).map { $0 } ?? []
    }
}
```

### WR-03: Feasibility banner `ForEach(id: \.message)` collapses warnings that share a message

**File:** `TripTracker/Features/Planner/ItineraryDraftView.swift:251`
**Issue:** `ForEach(viewModel.draft.feasibilityWarnings, id: \.message)` keys on the message string.
`feasibilityWarnings(for:)` can legitimately produce duplicate messages across days — e.g. two
different days each exceeding 6h both yield `"~Nh driving — long day"` for the same rounded N, and
two days with the same stop count both yield `"N stops may be tight"`. SwiftUI requires unique
`ForEach` IDs; duplicate IDs silently drop all-but-one element and can trigger diffing/animation
glitches. The user sees fewer banners than were computed, hiding real per-day warnings.
**Fix:** Make `FeasibilityWarning` `Identifiable`/`Hashable` and key on identity, or enumerate:
```swift
ForEach(Array(viewModel.draft.feasibilityWarnings.enumerated()), id: \.offset) { _, warning in
    FeasibilityBannerView(warning: warning)
}
```

### WR-04: `addStop` always appends to the last day — interior days cannot receive new stops in multi-day mode

**File:** `TripTracker/Features/Planner/ItineraryDraftView.swift:110-138` (with `266-287`)
**Issue:** `addStop` sets `targetDay = dayNumbers.last ?? 1` and unconditionally appends, and the
single global "Add Stop" button (line 267) carries no per-day context. For a multi-day trip there
is no way to add a stop to day 1 or day 2 — every added place lands on the final day. This is a
functional gap alongside the BLOCKER-1 reorder/delete fix, and the new stop's `driveTimeSeconds`
is derived from the last stop of the last day, an assumption that would break if the picker were
ever wired per-day.
**Fix:** Pass the target `dayNumber` into the add flow (a per-day "Add Stop" affordance per Section
for multi-day) and default to that section's day rather than the last day.

### WR-05: `draftIndex(of:)` is unused dead code; day-local mutations rely on placeID/id matching instead

**File:** `TripTracker/Features/Planner/ItineraryDraftView.swift:59-61`
**Issue:** `draftIndex(of:)` is defined but referenced nowhere. The day-local delete/move paths
match by `id` via `removeAll`/`contains`, while dedup (`existingPlaceIDs`) keys on `placeID`. The
unused id-index helper implies an index-based path that does not exist, a maintenance trap. Note the
CR-01 fix legitimately needs `draftIndex(of:)`, so the cleanest resolution is to wire it into the
leg-recompute/refine paths rather than delete it.
**Fix:** Either remove `draftIndex(of:)` or adopt it per CR-01.

### WR-06: Edit-mode has two sources of truth (`EditButton` + custom `editMode` binding) plus a no-op `onChange`

**File:** `TripTracker/Features/Planner/ItineraryDraftView.swift:350-358`
**Issue:** A standard `EditButton()` drives `\.editMode`. The code additionally installs a custom
`.environment(\.editMode, Binding(...))` mirroring `viewModel.isEditMode`, and attaches
`.onChange(of: viewModel.isEditMode) { _, _ in }` (an empty, dead closure). Rows read
`viewModel.isEditMode` (`ItineraryStopRow(isEditing:)`, `DaySection(isEditing:)`), while
`EditButton` toggles the system `editMode`; the custom binding bridges them, but having both an
`EditButton` and a parallel bool invites desync where drag handles/row chrome disagree with actual
list editability.
**Fix:** Use a single source of truth: drop the empty `onChange`, and either read
`@Environment(\.editMode)` directly in the rows, or keep the custom binding and drive it with a
custom toolbar button instead of `EditButton`.

## Info

### IN-01: Backtracking threshold doc comment is misleading relative to the code

**File:** `TripTracker/Core/FeasibilityEngine.swift:83,104,109`
**Issue:** The comment says default 0.4 flags when overhead `> 0.4 × 2 = 80%`, and the code flags
`overhead > detourThreshold * 2` (i.e. `> 0.8`, the detour being 80% *longer* than the direct leg).
The phrase "80% of direct distance" (line 83) reads as an absolute fraction, not the +80% overhead
the code computes. Behavior is unchanged and tests pass; the comment invites future miscalibration.
**Fix:** Reword to "flagged when the two-leg detour is more than 80% longer than the direct
prev→next leg."

### IN-02: `checkExcessiveDriving` message rounds hours to whole numbers, hiding sub-hour overages

**File:** `TripTracker/Core/FeasibilityEngine.swift:50-54`
**Issue:** `String(format: "%.0f", hours)` renders 6.4h as "6h driving — long day", reading as
at-threshold even though the warning only fires above 6h. Cosmetic; warning correctness unaffected.
**Fix:** Use one decimal (`%.1f`) or round up for the display string.

### IN-03: Magic numbers in List frame-height heuristics risk Dynamic Type clipping

**File:** `TripTracker/Features/Planner/ItineraryDraftView.swift:460,557`
**Issue:** `count * 72`, `* 72 + dayNumbers.count * 52`, and floors of 100/200 are unexplained
constants driving a fixed `.frame(height:)` on a `List` inside a `ScrollView`. Beyond being opaque,
fixed per-row heights break at large Dynamic Type sizes and can clip rows.
**Fix:** Extract named constants with a comment, validate against the largest Dynamic Type setting,
or let the List size naturally.

### IN-04: `selectLocation` overwrites `locationQuery`, re-triggering the search

**File:** `TripTracker/Features/Planner/MultiDaySetupView.swift:268-273`
**Issue:** Setting `viewModel.locationQuery = viewModel.resolvedLocationName` after resolving
re-fires `onChange` → `searchLocation`, producing a redundant search and a momentary re-population
of `searchResults` (the `&& !locationQuery.isEmpty` guard at line 63 keeps the list visible).
Combined with WR-02 this is a visible flicker.
**Fix:** Covered by the WR-02 debounce/suppression fix (e.g. clear `searchResults` and short-circuit
when the query equals the resolved name).

---

_Reviewed: 2026-06-19T14:21:24Z_
_Reviewer: Claude (gsd-code-reviewer)_
_Depth: standard_
