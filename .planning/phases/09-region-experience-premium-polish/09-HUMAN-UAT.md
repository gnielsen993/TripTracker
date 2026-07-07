---
status: partial
phase: 09-region-experience-premium-polish
source: [09-VERIFICATION.md]
started: 2026-07-06T12:00:00Z
updated: 2026-07-06T12:00:00Z
---

## Current Test

[awaiting human testing]

## Tests

### 1. Spring animation on mark-visited indicator (PlaceDetailView)
expected: Tapping "Mark as Visited" causes the visited date row to briefly scale up to ~1.2x and spring back to 1.0 — feels snappy and satisfying, not just a state swap.
result: [pending]

### 2. Haptic on all four mark-visited surfaces
expected: `.sensoryFeedback(.success)` fires exactly once (not twice, including after the 2.5s overlay auto-dismiss) on the visited transition in PlaceDetailView, ParkDetailSheet, TrailDetailSheet, and the ItineraryDraftView trip-complete path. Requires a physical device — simulators produce no haptics.
result: [pending]

### 3. CelebrationOverlay Reduce Motion crossfade vs spring
expected: With Accessibility > Motion > Reduce Motion ON, the stamp card appears via crossfade (no scale spring) and the haptic still fires; with Reduce Motion OFF, the stamp springs in from a small scale.
result: [pending]

### 4. Region chip camera jump
expected: Tapping a region chip (e.g. "Utah") animates the map camera to encompass the matching pins with ~20% padding; the chip rail stays visible at top; a dismissible "Utah ×" filter pill appears below and clears the filter on tap.
result: [pending]

### 5. Cluster bubbles at low zoom + tap-to-zoom
expected: At latitudeDelta > 10°, individual Marker pins disappear and themed count bubbles appear per grid cell; tapping a bubble animates the camera into that cluster's bounding region; pins reappear below the threshold. Test with a seeded ~500-place dataset.
result: [pending]

### 6. ImportTipCard first-launch behavior
expected: On first launch with zero saved places, the import tip card appears in the empty Places state; tapping "Got it" (or "Show me how") dismisses it permanently; relaunching does not show it again.
result: [pending]

### 7. Region-grouped list with count headers
expected: Places list renders sections titled like "Southern Utah (34)" with places sorted by name within each section; an "Unsorted" section catches nil-code places; headers use theme.typography.headline.
result: [pending]

### 8. "Show me how" CTA product decision (IN-01)
expected: Product decision needed — does "Show me how" open a tutorial/demo, or is it intentionally identical to "Got it"? Currently both call onDismiss. Either accept as-is or schedule a follow-up to build the tutorial flow.
result: [pending]

## Summary

total: 8
passed: 0
issues: 0
pending: 8
skipped: 0
blocked: 0

## Gaps
