# Phase 2: Core Save Loop - Discussion Log

> **Audit trail only.** Do not use as input to planning, research, or execution agents.
> Decisions are captured in CONTEXT.md — this log preserves the alternatives considered.

**Date:** 2026-05-25
**Phase:** 02-core-save-loop
**Areas discussed:** Location capture, Map + sheet model, Peek card vs detail, Add Place entry point, Custom UI styling

---

## Location Capture

| Option | Description | Selected |
|--------|-------------|----------|
| Search-first (MKLocalSearch) | User types name/address, taps candidate, coordinates auto-filled | ✓ |
| Map picker first | User drags a pin on a mini map | |
| Both — search with map fallback | Search primary, map picker for unnamed pull-offs | |
| Current location button | One tap saves GPS coordinates | |

**User's choice:** Search-first

---

| Option | Description | Selected |
|--------|-------------|----------|
| Name + Type only | Minimal form; everything else editable in detail after save | ✓ |
| Name + Type + Priority | Adds one more field upfront | |
| Full form upfront | All fields at save time | |

**User's choice:** Name + Type only

---

| Option | Description | Selected |
|--------|-------------|----------|
| Yes — first row in search results | "Use Current Location" as first row when search field is empty | ✓ |
| No — search only for Phase 2 | Skip current location in Phase 2 | |

**User's choice:** Yes — first row in search results

---

## Map + Sheet Model

| Option | Description | Selected |
|--------|-------------|----------|
| Viewport-automatic | Map region IS the filter; list updates as user pans/zooms | ✓ |
| Explicit "Search this area" button | Button required to apply current viewport | |
| Region selector (dropdown/chip) | Named region picker | |

**User's choice:** Viewport-automatic

---

| Option | Description | Selected |
|--------|-------------|----------|
| Peek + Full only | Two snap states: 25% and 80% | ✓ |
| Peek + Half + Full | Three snap states | |
| Hidden + Full toggle | List toggle button | |

**User's choice:** Peek + Full only

---

| Option | Description | Selected |
|--------|-------------|----------|
| Filter chips inside the sheet header | Chips always visible in peek; "Filters" pill for secondary filters | ✓ |
| Floating chips above the map | Chips float on the map surface | |
| Filters only in full sheet state | Chips hidden in peek | |

**User's choice:** Filter chips inside sheet header

---

| Option | Description | Selected |
|--------|-------------|----------|
| Shared FilterState (@Observable) | Single filter state across Map and Places tabs via environment | ✓ |
| Independent filter state per tab | Each tab has its own filter state | |

**User's choice:** Shared FilterState

---

## Peek Card vs Detail

| Option | Description | Selected |
|--------|-------------|----------|
| Name + type icon + priority + status badge | Compact callout; AllTrails pattern | ✓ |
| Name + type + locality | Adds region string | |
| Name + type + first line of notes | Adds note preview | |

**User's choice:** Name + type icon + priority + status badge

---

| Option | Description | Selected |
|--------|-------------|----------|
| All fields inline-editable | Tap any field to edit in-place; SwiftData writes on change | ✓ |
| Read-only + Edit button opens form | Separate editing sheet | |
| Read-only + field-level edit popovers | Per-field popovers | |

**User's choice:** All fields inline-editable

---

| Option | Description | Selected |
|--------|-------------|----------|
| Direct tap — no peek card in list | List rows go straight to Place Detail | ✓ |
| Tap row opens same peek card sheet | Intermediate card in list context | |

**User's choice:** Direct tap — no peek card in list

---

## Add Place Entry Point

| Option | Description | Selected |
|--------|-------------|----------|
| FAB on Map + nav bar button on Places | Two context-appropriate entry points; no Capture tab | ✓ |
| Dedicated Capture tab | Replaces Home tab | |
| FAB on Map tab only | Single entry point | |

**User's choice:** FAB on Map + nav bar button on Places

---

| Option | Description | Selected |
|--------|-------------|----------|
| Home tab stays as placeholder stub | Not built in Phase 2 | ✓ |
| Recent activity / quick recap | Simple dashboard content | |
| Remove Home tab from Phase 2 shell | Structural change | |

**User's choice:** Placeholder stub

---

| Option | Description | Selected |
|--------|-------------|----------|
| Sheet (.sheet()) | Slides up over active tab; swipe-dismissible | ✓ |
| Full-screen cover (.fullScreenCover) | Takes over full screen | |

**User's choice:** Sheet

---

## Custom UI Styling

**User's note (freeform):** "For sheets such as the bottom pop up, or tabs such as the picker pill, it should be custom, throughout the app. I don't like Apple native pop-ups or the gray pill style picker."

| Element | Styled | Decision |
|---------|--------|----------|
| Bottom sheets / drawers | ✓ Selected | Custom drag handle, themed background, themed corner radius |
| Segmented pickers / toggle pills | ✓ Selected | Custom-drawn; not UISegmentedControl or gray pill |
| Alert / confirmation dialogs | Not selected | Native acceptable for Phase 2 |
| Form pickers (type, priority) | Not selected | Native acceptable for Phase 2 |

**User's note:** "Just those for now, if anything feels off we can fix on the go"

---

## Claude's Discretion

- `FilterState` field structure (`selectedTypes: Set<PlaceType>`, `selectedPriorities: Set<PlacePriority>`, `showVisited: Bool`, `showUnvisited: Bool`) — Claude's call on the exact shape.
- Visited pin tint color — Claude to pick a theme-appropriate tint (e.g., muted gray-green vs. accent for want-to-go) from the active Theme tokens.
- Duplicate detection inline warning copy — Claude to write the copy for "A place called X is Nm away."

## Deferred Ideas

None — discussion stayed within phase scope.
