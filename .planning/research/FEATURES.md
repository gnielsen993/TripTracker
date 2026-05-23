# Feature Landscape: Geographic Saved-Places / Adventure Tracking / Trip Planner (iOS)

**Domain:** Adventure database + trip planner app
**Researched:** 2026-05-23
**Confidence:** HIGH (primary sources: project planning docs plan1/2/3, App-Triage, Inspiration-Notes; competitor knowledge from training data on Google Maps, AllTrails, Wanderlog, Polarsteps, Been, Visited, Roadtrippers — web fetch unavailable, cross-referenced against well-documented apps)

---

## Competitor Reference (Training Data, MEDIUM confidence)

| App | Core Angle | What It Does Well | What Users Complain About |
|-----|-----------|-------------------|--------------------------|
| **Google Maps Saved Places** | Universal place save | Ubiquitous, great place data, lists work | No trip planning from saves, list becomes a dumping ground, no geographic filter |
| **AllTrails** | Hike discovery + tracking | Map-first, offline maps, completion stamps, community | Hike-only, no restaurant/lodging/general places |
| **Wanderlog** | Collaborative trip itinerary | Google Docs-like collab, day-by-day planning, maps import | No personal saved-place database, must build trip from scratch each time, web-first |
| **Polarsteps** | Travel journal + route tracking | Beautiful post-trip storytelling, route animation, sharing | Requires location tracking during travel, passive not planning-first |
| **Been** | Country/state fill map | Satisfying visual, simple interaction | No planning, no saved places, no connection to future intent |
| **Visited** | Places visited tracker | Clean completion interface | No forward-looking bucket list, no planning |
| **Roadtrippers** | Road trip route planner | Waypoint-based routing, POI discovery along route | Requires manual route building, poor saved-place import, relies on its own place database not user's |

---

## Table Stakes

Features users expect from any app in this space. Missing any of these = users leave or never adopt.

| Feature | Why Expected | Complexity | Notes |
|---------|--------------|------------|-------|
| **Manual place save with name + location** | Google Maps trains users to expect this. "Add a pin" is the floor. | Low | Must be under 5 taps from anywhere in the app |
| **Map view of all saved places** | The spatial "aha" is why people use a dedicated app over Notes. | Low-Med | MapKit for iOS; pins must be visually differentiated by type/status |
| **List view of saved places** | Not everyone browses by map; search/sort needs a list. | Low | Must mirror map filters |
| **Place types / categories** | Without types, the list becomes indistinguishable. | Low | At minimum: hike, food, viewpoint, lodging, activity, city/region, park |
| **Priority / want-to-go ranking** | Users have 200 pins; they need to see the "must-sees" separately. | Low | Enum (must-see, high, medium, low) is enough |
| **Filter by type, priority, visited/unvisited** | Core navigation pattern established by Google Maps, AllTrails, Wanderlog. | Low | Chips or segmented control on both map and list |
| **Visited / completed status per place** | Without this, the app is forward-only; users want to track what they did. | Low | Simple toggle + optional date |
| **Source URL / link storage** | Users share from TikTok/Instagram — they want to re-watch the source. | Low | URL field on place, open in browser or app |
| **Notes field per place** | "Go at sunrise," "dog-friendly," "need permits" — essential metadata. | Low | Free text |
| **Place detail screen** | One canonical view: map preview, type, notes, actions. | Med | Hero map + scrollable detail |
| **Edit / delete a saved place** | Users make mistakes and their preferences change. | Low | Standard CRUD |
| **iCloud sync across devices** | Users switch between iPhone and iPad. Losing data = uninstall. | Med | CloudKit + SIWA are already wired |
| **Share sheet / URL paste capture** | iOS share sheet is the primary capture path from social apps. | Med | Extension or paste field; deeplink from TikTok/Instagram "Share" button |
| **Search within saved places** | With 50+ places, search is essential. | Low | Name-based text search minimum |
| **Empty states that explain the value** | First-open with no pins is confusing without guidance. | Low | Onboarding nudge on map and list |

---

## Differentiators

Features that create competitive advantage for TripTracker's specific angle — not expected from all apps, but what makes users stay and pay.

| Feature | Value Proposition | Complexity | Notes |
|---------|-------------------|------------|-------|
| **Geographic / regional filter ("show me Southern Utah")** | The single most important differentiator. Google Maps has no way to zoom to a region and see only your saved pins. This is the core "aha." | Med | Region derived from coordinates; filter by bounding box or named region; map auto-groups visible pins |
| **TikTok / social URL import with AI extraction** | The capture friction killer. Users save 50 TikToks with no location data; the app resolves the likely place automatically. | High | Tiered pipeline: metadata → transcript/OCR → visual AI. Confidence levels always shown. User confirms before save. |
| **Import confidence scoring + confirmation UX** | Honest uncertainty (high/medium/low/failed) builds trust. Every competitor that shows a wrong location destroys trust permanently. | Med | Confidence badge on import result; "Is this right?" confirm step before save |
| **Duplicate detection by proximity** | Saving the same waterfall 10 times from different TikToks is a real user pain. None of the mainstream apps handle this. | Med | Haversine distance check at save time; "This looks like [place name] you saved — same place?" |
| **Day trip / nearby planning from saved places** | "I have 6 hours — what saved places are near me?" This is not a vacation feature; it drives weekly retention. Roadtrippers and Wanderlog don't do this from user's personal database. | Med-High | Requires location permission; filters by drive radius; outputs simple ordered itinerary |
| **Multi-day trip builder from personal pins** | The monetization core. Generate a structured itinerary from the user's actual saved places, not generic AI recommendations. | High | Start/end, duration, pace, must-include pins → ordered day plan with drive-time estimates |
| **Feasibility engine ("this trip has too much driving")** | The planning apps that say yes to everything are not trusted. The ability to push back with a specific reason ("Day 2 has 6 hours of driving") is a major trust signal. | High | Drive-time checks between stops; daily hour budget; backtracking detection |
| **Included / excluded reasoning per trip** | Telling users why a pin was left out ("too far for this route") is unique — competitors either silently exclude or always include. | Med | Annotation on each excluded pin in trip output |
| **Visual visited tracking (state/country fill map)** | Been-style fill map plus national parks stamps. Strong emotional hook; makes past travel feel cumulative. | Med | Separate from main pin map; polygon fill per state/country; park stamp grid |
| **Personal adventure stats dashboard** | Hikes completed, states visited, places saved, trips taken — a personal record without a social feed. | Low-Med | Computed from saved places and completion records |
| **National parks / hikes progress tracking** | Specific to US outdoor travel — a major user segment. AllTrails handles hikes but not the cross-domain national parks + road trips + food combination. | Med | Curated NPS list; completion status per park; link to hike sub-items |
| **Trip memory / post-trip journal** | After the trip, mark what you actually did, add notes and photos, rate places. Turns the app into a long-term travel record. Polarsteps does this but requires passive location tracking; TripTracker does it from user intent. | Med | CompletionRecord model; per-trip and per-place; optional photos |
| **"You have enough for a trip" suggestions** | Proactive nudge when the user's saved places form a natural cluster. "You have 12 saved places in Southern Utah — ready to plan?" Drives planning engagement without the user having to initiate. | Med | Cluster analysis on saved pins by bounding box; threshold trigger |
| **Google Maps saved places import (KMZ/JSON)** | The most requested migration path. Google Maps is where users' existing data lives. | Med | KMZ/JSON parse; map to internal model; coordinates preserved |
| **Structured trip refinement (not a chat)** | "Make it cheaper / less driving / add more hikes" as buttons rather than a chat prompt. Lowers AI cost, keeps UX focused, more trustworthy than open-ended chat. | Med | Finite refinement actions; each modifies specific trip parameters |
| **Place type–aware planning behavior** | Restaurants scheduled around meal times; sunrise spots flagged for early morning; hike difficulty stacked carefully. Wanderlog doesn't do this — it treats every stop the same. | High | Per-type planning rules; warning system for type conflicts |

---

## Anti-Features

Features to deliberately NOT build — either because they damage the product's identity, introduce scope creep, or are explicitly out of scope in the project docs.

| Anti-Feature | Why Avoid | What to Do Instead |
|--------------|-----------|-------------------|
| **Open-ended AI chatbot interface** | "Where should I go?" as the main surface turns TripTracker into a ChatGPT clone with worse data. Users don't trust generic itineraries. | Structured trip builder with constraint inputs; AI as a layer, not the UI |
| **Generic "top 10 in Paris" recommendations** | Value must come from the user's own pins. Generic recs undermine the personal database positioning and compete with Google and TripAdvisor at a disadvantage. | Offer to fill planning gaps with suggestions only when user's pins are sparse for a region |
| **Public social feed or follower system** | A full social graph is a separate product with separate trust, moderation, and retention mechanics. v1 scope cannot absorb this. | Shareable trip links (static); optionally share a trip with a friend directly |
| **Booking / affiliate integrations early** | Booking integrations before trust is established look like the app recommends based on commission, not quality. Destroys trust. | Store booking links as external URLs the user adds; never auto-insert |
| **Always-on background location tracking** | Privacy violation that will kill App Store review and user trust. Travel context does not require constant location. | Ask for location only for nearby mode, distance sorting, and plan generation — explicit user actions |
| **Unlimited AI chat / refinement** | Unmetered LLM calls create unsustainable cost at scale. Competitors like Wanderlog have struggled with AI cost limits. | Credit-based refinements; manual editing always free and unlimited |
| **Scraping third-party reviews / photos** | ToS violation risk with Google, Yelp, TikTok, Instagram. Discovery means legal and technical instability. | Outbound links to original sources; do not re-host or embed their content |
| **Fitness tracker framing** | Hiking mileage and elevation gain are useful stats but should not turn TripTracker into Strava. The app is an adventure database, not a fitness log. | Surface hiking stats in the personal records section, never as the primary metric |
| **Hotel / accommodation booking engine** | Deep booking integrations require supplier relationships, PCI compliance, and customer support — all far outside the product's current gravity. | Save lodging as a pin type; link out to booking sites the user already uses |
| **Subscription paywall on basic place saving** | Charging to own your own bucket list destroys adoption. Google Maps is free. The personal database is the lock-in asset, not a revenue lever. | Free to collect, paid to optimize — AI import credits, advanced trip generation, export, collaboration are the paid features |
| **Star rating / review publishing** | A public review layer is a whole separate trust problem. Users don't open a trip planner to leave reviews. | Private ratings on personal completion records only; never published |

---

## Place Type System

How to categorize places — based on project docs, AllTrails, Google Maps, and Wanderlog patterns.

**Recommended type set for v1:**

| Type | When User Uses It | Planning Behavior Notes |
|------|------------------|------------------------|
| Hike / Trail | Saved from AllTrails, TikTok hike content | Duration + difficulty matter; don't stack 3 hard hikes in one day |
| Restaurant / Food | Saved from TikTok food content, Instagram | Schedule around meal times; price level matters |
| Viewpoint / Photo Spot | Saved from scenic photography content | Sunrise/sunset timing; often combinable with nearby hike |
| Lodging | Hotel/campground saved as route anchor | Use as fixed overnight point; affects routing structure |
| Activity / Attraction | Museums, tours, events | Opening hours + reservation flags matter |
| City / Region | "I want to go to Kyoto someday" | Broad anchor, not a specific stop |
| Park / Nature Area | National parks, state parks, nature reserves | Special tracking layer; permit/reservation flags |
| Pull-off / Scenic Drive | Highway viewpoints, scenic roads | Drive-through; short stop time |
| Other | Catch-all | Manual place that doesn't fit |

**What competitors do:**
- Google Maps: no enforced types (custom lists only, no planning behavior attached)
- AllTrails: hike-only, very detailed trail metadata
- Wanderlog: custom activity types but no planning-behavior differentiation
- Roadtrippers: POI categories based on their own database, not user-chosen

**TripTracker opportunity:** Types that carry planning behavior (duration estimates, time-of-day constraints, difficulty stacking limits) rather than just being organizational labels.

---

## Adventure Tracking UX Patterns (Been / Visited / Polarsteps)

Based on training knowledge about Been, Visited, and Polarsteps (MEDIUM confidence):

| Pattern | Source App | What Works | TripTracker Adaptation |
|---------|-----------|------------|----------------------|
| **Choropleth / fill map** | Been, Visited | Tapping a state/country to mark visited is deeply satisfying; fill color gives instant visual density | Use for states + countries on a dedicated Tracking tab; separate from the main save-places map |
| **Nuanced visit levels** | Been | "Lived," "Visited," "Layover" as distinct states prevents the problem of "I drove through Nebraska" | Three levels: passed through / visited / explored. Don't conflate them. |
| **National park stamp grid** | Custom (AllTrails adjacent) | Grid of park logos; completed ones colored, uncompleted grayed — collectible feel without gamification excess | Park stamp grid in Progress tab; tap to see your saved/completed places inside the park |
| **Route animation** | Polarsteps | Animated path through past trips creates emotional connection | Lower priority; complex; save for v2 Memories feature |
| **Automatic trip detection** | Polarsteps | App detects you're traveling and logs the route | Do NOT build — requires always-on location, privacy problem, and goes against the TripTracker ethos of intent-first capture |
| **Stats as narrative** | Polarsteps | "14 countries, 287 days traveling" framing feels personal | Stats tab: places saved, visited, trips completed, states, countries, parks — framed as personal record not competition |
| **Per-place photo memories** | Multiple | Photo attached to a completion record — visual proof you were there | CompletionRecord has optional photo reference; shown in Memories tab |

---

## Capture Flow Patterns (Share Sheet + Import)

How the best apps handle share-sheet import — based on training knowledge about iOS share extensions and save-place apps (MEDIUM confidence):

| Pattern | Quality | Notes |
|---------|---------|-------|
| **iOS Share Extension** | Best-in-class | Runs in the background of the sharing app. User sees the extension sheet without leaving TikTok. Result appears in TripTracker later. Hard to build but the right architecture. |
| **Copy link → paste in app** | Acceptable fallback | Simpler to build; more friction; acceptable for v1 before share extension ships |
| **URL field on place form** | Always available | Manual fallback; user can always paste the TikTok URL as the source even without AI extraction |
| **Processing state with feedback** | Essential | "Searching for location…" with a spinner and confidence result keeps the user from thinking it's broken |
| **Confidence badge on import result** | Differentiator | Show HIGH / MEDIUM / LOW on the extracted place before asking for confirmation. Competitors either hide uncertainty or show wrong results with false confidence. |
| **"Is this right?" confirm step** | Non-negotiable | Never auto-save without user confirming the location, especially for low/medium confidence. |
| **Duplicate detection at save time** | Differentiator | "This looks like [Zion Narrows] you already saved — same place?" Saves after user confirms it's different. |
| **Graceful failure → draft state** | Important | If extraction fails, save as a draft with the source URL so the user can manually fill in location later. Don't discard the attempt. |

---

## Feature Dependencies

```
Manual place save → everything else (all other features require at least one saved place)

Map view of pins → Regional filter (can't filter what you can't see)
Regional filter → Day trip planner (nearby mode needs region awareness)
Regional filter → Trip builder (builds from region's pins)

Place types → Type-aware filters → Type-aware planning behavior
Place types → Planning behavior differentiation (hike stacking rules, meal-time scheduling)

Visited status → Adventure tracking (completion stats need visited data)
Visited status → Visual tracking map (fill map needs completion records)

Share sheet capture → AI import pipeline (share sheet is the trigger; AI is the resolution step)
AI import → Duplicate detection (AI must resolve location before proximity check is meaningful)
AI import → Confidence scoring (confidence is intrinsic to the AI extraction output)

Trip builder → Feasibility engine (feasibility checks run on the generated trip)
Trip builder → Structured refinement (refinements operate on an existing built trip)
Trip builder → Export (nothing to export without a trip)

Completion records → Adventure stats → Progress dashboard
Completion records → Trip memory / journal
```

---

## MVP Recommendation

The planning docs already have a clear MVP scope. This research confirms and adds nuance:

**Prioritize (table stakes that unlock everything else):**
1. Manual place save — fast, under 5 taps, with type and priority
2. Map view with pins — MapKit, differentiated by type and visited status
3. List view with filters — type, priority, visited/unvisited, region
4. Visited status toggle — per place, with optional date
5. Source URL storage — field on every place; link opens externally
6. Notes field — per place, free text
7. iCloud sync (CloudKit) — already wired; must ship day one or data loss risk

**Add in v1 (differentiators that drive initial adoption):**
1. Share sheet URL paste + basic TikTok extraction (even if imperfect)
2. Regional / geographic filter — the core "aha" of the product
3. Duplicate detection by proximity
4. Simple trip builder (day or weekend from selected pins)
5. Feasibility warnings (too much driving, overpacked day)

**Defer to v1.x / v2:**
1. State/country fill map (tracking layer is compelling but not the core loop)
2. National parks progress (real segment appeal but secondary to the save+plan loop)
3. Full AI import pipeline with confidence scoring (ship basic extraction first, improve in v1.x)
4. Structured trip refinement actions
5. Google Maps KMZ import
6. Export (PDF, Apple Maps, shareable link)
7. Trip memory / journal with photos
8. "You have enough for a trip" proactive suggestions

**Reasons for this ordering:**
- The save → see → plan → mark-visited loop is the evidence that the product works
- Geographic filter is the thing that separates TripTracker from Google Maps — ship it early
- Duplicate detection at v1 because the TikTok import creates duplicates immediately
- Tracking and stats are strong retention but only become meaningful after users have 20+ visited places — defer until the save loop has run long enough
- Export is a monetization lever; useful but not the activation hook

---

## Sources

- `/Users/gabrielnielsen/Desktop/TripTracker/docs/plan1.md` — comprehensive competitor analysis and feature scoping (HIGH confidence, first-party planning doc)
- `/Users/gabrielnielsen/Desktop/TripTracker/docs/plan2.md` — adventure database expansion and pin type system (HIGH confidence, first-party planning doc)
- `/Users/gabrielnielsen/Desktop/TripTracker/docs/plan3.md` — tracking layer design: roads, parks, states, countries, hikes (HIGH confidence, first-party planning doc)
- `/Users/gabrielnielsen/Desktop/TripTracker/docs/App-Triage.md` — MVP cut decisions and architecture constraints (HIGH confidence, first-party triage doc)
- `/Users/gabrielnielsen/Desktop/TripTracker/docs/Inspiration-Notes.md` — UX pattern analysis against AllTrails, Flighty, Tesla (HIGH confidence, first-party design notes)
- `/Users/gabrielnielsen/Desktop/TripTracker/.planning/PROJECT.md` — validated requirements and explicit out-of-scope decisions (HIGH confidence, first-party requirements)
- Training data on Google Maps, AllTrails, Wanderlog, Polarsteps, Been, Visited, Roadtrippers (MEDIUM confidence — cross-referenced with first-party docs but not live-verified due to web fetch restriction)
