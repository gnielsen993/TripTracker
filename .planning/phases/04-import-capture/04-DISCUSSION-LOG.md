# Phase 4: Import & Capture - Discussion Log

> **Audit trail only.** Do not use as input to planning, research, or execution agents.
> Decisions are captured in CONTEXT.md — this log preserves the alternatives considered.

**Date:** 2026-05-29
**Phase:** 4-import-capture
**Areas discussed:** Import trigger & pending state, Confirmation screen design, KMZ/KML bulk review UX, Confidence badge placement & behavior

---

## Import Trigger & Pending State

### Q1: Trigger on app foreground

| Option | Description | Selected |
|--------|-------------|----------|
| Immediate modal | Sheet launches automatically on foreground — fastest capture path | ✓ |
| Home tab badge / notification dot | URL sits in pending queue; user processes whenever | |
| Bottom sheet peek | Non-blocking peek card slides up on active tab | |

**User's choice:** Immediate modal

### Q2: Multiple URLs queued

| Option | Description | Selected |
|--------|-------------|----------|
| Process one at a time, queue the rest | FIFO queue; next URL presents after current is resolved | ✓ |
| Replace — latest URL wins | Each share overwrites pending URL; simplest implementation | |
| You decide | Claude picks based on pipeline complexity | |

**User's choice:** Process one at a time, queue the rest

### Q3: Loading state during extraction

| Option | Description | Selected |
|--------|-------------|----------|
| Sheet opens immediately, inline loading indicator | Sheet appears right away with shimmer/spinner; result fills in when ready | ✓ |
| Sheet opens only after extraction completes | Background processing first; sheet appears only when result is ready | |
| You decide | Claude picks for best perceived performance | |

**User's choice:** Sheet opens immediately, inline loading indicator

### Q4: Extraction failure handling

| Option | Description | Selected |
|--------|-------------|----------|
| Fall through to manual entry | Degraded state with manual form; source URL pre-filled | ✓ |
| Dismiss with error toast | Brief error message, sheet dismissed, URL discarded | |
| You decide | Claude picks based on "capture must be fast" constraint | |

**User's choice:** Fall through to manual entry

---

## Confirmation Screen Design

### Q1: Correction affordances

| Option | Description | Selected |
|--------|-------------|----------|
| Rename + re-search | Edit name + new MKLocalSearch to pick different location | ✓ |
| Rename + map pin drag | Edit name + drag auto-placed pin | |
| Rename only | Name correction only; coordinates fixed | |

**User's choice:** Rename + re-search (Recommended)

### Q2: View architecture

| Option | Description | Selected |
|--------|-------------|----------|
| New ImportConfirmView | Dedicated view for import-specific context; shares save logic | ✓ |
| Extend AddPlaceConfirmView | Add optional import props to existing view | |

**User's choice:** New ImportConfirmView (Recommended)

### Q3: Pre-filled fields

| Option | Description | Selected |
|--------|-------------|----------|
| Name + Type + sourceURL | Best-effort type inference; sourceURL auto-filled; priority defaults medium | ✓ |
| Name + sourceURL only | No type inference; everything defaults to .activity | |
| You decide | Claude picks based on what's extractable from pipeline | |

**User's choice:** Name + Type + sourceURL (Recommended)

---

## KMZ/KML Bulk Review UX

### Q1: Review screen layout

| Option | Description | Selected |
|--------|-------------|----------|
| List with checkboxes | Select-all + individual checkboxes; Import Selected button | ✓ |
| Map overview with pins | Full-screen map; tap pins to include/exclude | |
| One-by-one swipe review | Tinder-style; thorough but slow for large exports | |

**User's choice:** List with checkboxes (Recommended)

### Q2: Duplicate surfacing in bulk

| Option | Description | Selected |
|--------|-------------|----------|
| Inline warning badge per row | "Possible duplicate" badge; still checked by default | ✓ |
| Pre-filtered: duplicates deselected by default | Duplicates start unchecked; user opts back in | |
| Separate duplicates section at the top | Collapsible duplicates group above main list | |

**User's choice:** Inline warning badge per row (Recommended)

### Q3: KML category mapping

| Option | Description | Selected |
|--------|-------------|----------|
| Best-effort mapping | Google categories → PlaceType; unmapped → .activity | ✓ |
| All default to .activity | No mapping; user sets types manually | |
| You decide | Claude decides based on KML category→PlaceType cleanness | |

**User's choice:** Best-effort mapping (Recommended)

---

## Confidence Badge Placement & Behavior

### Q1: Confidence tier thresholds

| Option | Description | Selected |
|--------|-------------|----------|
| Named entity + geocoded = high; metadata only = medium; fallback = low | Pipeline outcome–based tiers | ✓ |
| Single score threshold: ≥0.7 = high, 0.4–0.7 = medium, <0.4 = low | Numeric bands on existing Double field | |
| You decide | Claude defines based on available pipeline signals | |

**User's choice:** Named entity found + geocoded successfully = high; metadata only = medium; fallback/partial = low (Recommended)

### Q2: Badge placement

| Option | Description | Selected |
|--------|-------------|----------|
| Below the extracted place name | Small pill badge beneath name field | ✓ |
| In sheet header next to source URL | Source-centric placement at top of sheet | |
| As explanatory note below map preview | Badge + text below mini map | |

**User's choice:** Below the extracted place name (Recommended)

### Q3: Low-confidence UI behavior

| Option | Description | Selected |
|--------|-------------|----------|
| Low confidence = badge + expanded search field | Field editable by default with hint text on low confidence | ✓ |
| Badge color only | No UI change; badge is informational only | |
| Low confidence shows a full warning header | Red/amber banner; pin not placed until user confirms search | |

**User's choice:** Low confidence = badge + expanded search field (Recommended)

---

## Claude's Discretion

No "you decide" items — all gray areas resolved by user selection.

## Deferred Ideas

- AI-assisted extraction fallback (Claude Haiku, server-side) → IMPORT-V2-01
- Batch TikTok saved video import → IMPORT-V2-02
- Instagram saved posts import → IMPORT-V2-03
- Peek card "Quick Import" action → future Phase 4 enhancement
