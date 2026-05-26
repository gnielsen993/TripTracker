# Phase 3: Adventure Tracking - Discussion Log

> **Audit trail only.** Do not use as input to planning, research, or execution agents.
> Decisions are captured in CONTEXT.md — this log preserves the alternatives considered.

**Date:** 2026-05-25
**Phase:** 3-Adventure Tracking
**Areas discussed:** Fill map perspective, Parks on the tracking map, Parks & trails data model, Mark-visited trigger points

---

## Fill Map Perspective

| Option | Description | Selected |
|--------|-------------|----------|
| Flat 2D map | Standard SwiftUI Map view with MapPolygon overlays. Simpler, panning/zooming native. | |
| Globe / 3D camera | Dramatic rotating globe like Flighty. UIViewRepresentable + MKMapView .globe camera. More complex but spectacular. | ✓ |

**User's choice:** Globe first — "could be a spectacular landing page; if it comes off as hard to do/difficult to navigate we can switch back"

| Option | Description | Selected |
|--------|-------------|----------|
| Fully interactive (pan, rotate, zoom) | Full MKMapView interaction enabled. | ✓ |
| Semi-interactive — rotate only | One-finger drag only, no zoom. Cleaner gesture handling with bottom sheet. | |

**User's choice:** Fully interactive

| Option | Description | Selected |
|--------|-------------|----------|
| Active theme accent color | Visited fills use current ThemePreset accent. Ties into theme system. | |
| Fixed color regardless of theme | Specific adventure color, consistent regardless of theme. | ✓ |

**User's choice:** Fixed color

| Option | Description | Selected |
|--------|-------------|----------|
| Vivid teal / adventure green | Punchy saturated green-teal (~#00C48C). Feels like an adventure brand. | ✓ |
| Warm amber / golden | Rich golden-orange, National Geographic cartography feel. | |
| I'll pick an exact hex in the code | Claude uses placeholder, user adjusts at implementation. | |

**User's choice:** Vivid teal / adventure green

---

## Parks on the Tracking Map

| Option | Description | Selected |
|--------|-------------|----------|
| Yes — pins on globe for visited parks | Visited parks as Marker pins on globe using SF Symbol. Layered with polygon fills. | ✓ |
| No — parks are list-only | Parks don't appear on globe at all. List-only. | |

**User's choice:** Yes, visited parks appear as pins on the globe

| Option | Description | Selected |
|--------|-------------|----------|
| System Marker with leaf/tree symbol | SF Symbol (leaf.fill or mountain.2), consistent with Marker-only rule. | ✓ |
| Custom Annotation view | Custom SwiftUI view, park stamp/badge. Breaks MAP-08 Marker-only rule. | |

**User's choice:** System Marker with leaf/tree symbol

| Option | Description | Selected |
|--------|-------------|----------|
| Visited parks only | Only parks you've checked off appear as pins. Cleaner globe. | |
| All parks, styled differently | All 400+ parks shown; visited are teal, unvisited are faint. | |
| Toggle on/off (user's suggestion) | Default visited-only; toggle reveals all parks since 400+ is a large number. | ✓ |

**User's choice:** Toggle on/off — "could show up as a setting, like toggle on/off since it is a large amount"

| Option | Description | Selected |
|--------|-------------|----------|
| In the tracking map's bottom sheet | Toggle in sheet header, discoverable and in-context. | ✓ |
| In Settings | Less discoverable but cleaner tracking screen header. | |

**User's choice:** In the bottom sheet header

---

## Parks & Trails Data Model

| Option | Description | Selected |
|--------|-------------|----------|
| NPS public API, fetched + cached in SwiftData | Authoritative, always current, includes name/coords/park codes. Free. | ✓ |
| Bundled JSON at build time | Snapshot embedded in app, no network, goes stale. | |
| Bundled JSON + background refresh | Best of both but more code. | |

**User's choice:** NPS public API, fetched + cached in SwiftData

| Option | Description | Selected |
|--------|-------------|----------|
| New @Model for each (NationalPark, Trail) + CompletionRecord | Clean, CloudKit-syncable, stores visited dates/ratings/notes. | ✓ |
| Lightweight — store only visited IDs in AppStorage | Simple but can't store dates, ratings, or photos. | |

**User's choice:** New @Model for each + CompletionRecord

| Option | Description | Selected |
|--------|-------------|----------|
| Bundled JSON only for Phase 3 | Curated notable trail list in app bundle. Simple MVP. | ✓ |
| NPS API trails endpoint | Trails per-park from NPS. Significant added complexity. | |
| User-created only | No predefined list. User adds manually. Misses checklist appeal. | |

**User's choice:** Bundled JSON only for Phase 3

---

## Mark-Visited Trigger Points

| Option | Description | Selected |
|--------|-------------|----------|
| Place Detail only (Phase 3) | Mark Visited in Place Detail only. Consistent with D-09 inline-edit pattern. | ✓ |
| Place Detail + peek card quick action | Peek card also gets Mark Visited button. | |

**User's choice:** Place Detail only in Phase 3

| Option | Description | Selected |
|--------|-------------|----------|
| Prominent button with date picker | Dedicated button + inline date picker defaulting to today. Clear and intentional. | ✓ |
| Inline status toggle | PlaceStatus field becomes a two-state toggle. Minimal. | |

**User's choice:** Prominent button with date picker

| Option | Description | Selected |
|--------|-------------|----------|
| Yes — toggle back from Place Detail | Mark as Not Visited option in same screen. | ✓ (hidden) |
| No — once visited, always visited | Delete and re-add if mistake. Simpler. | |

**User's choice:** Un-mark supported but hidden — "it should be hidden/away from normal viewing so that a user doesn't always see it, since most of the time you won't want to unvisit"

---

## Claude's Discretion

- Exact globe initial camera altitude and center coordinates — Claude to pick reasonable defaults (~15,000 km altitude, centered at 0,0)
- GeoJSON data source selection — Natural Earth Data (world countries) + US Census TIGER (US states) as Claude's choice; both are public domain
- CompletionRecord field detail — Claude chose `visitedAt: Date`, `rating: Int?`, `notes: String?`, `photosReference: [UUID]?`
- Stats derivation approach — Claude chose to derive counts via SwiftData predicates rather than storing aggregates
- NPS API refresh cadence — Claude to determine reasonable refresh interval (~30 days suggested)

## Deferred Ideas

None — discussion stayed within phase scope.
