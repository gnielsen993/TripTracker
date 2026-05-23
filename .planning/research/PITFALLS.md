# Domain Pitfalls

**Domain:** iOS adventure database + trip planner (MapKit / SwiftData / CloudKit / social import / AI place extraction)
**Researched:** 2026-05-23
**Confidence note:** Based on Apple platform engineering knowledge through August 2025. Apple documentation on SwiftData+CloudKit, MapKit SwiftUI APIs, and App Review guidelines is the primary source. TikTok/AI extraction claims are MEDIUM confidence — third-party API behavior changes frequently and should be re-verified before implementation.

---

## Critical Pitfalls

Mistakes that cause rewrites, data loss, or major product-loop failure.

---

### Pitfall C1: SwiftData + CloudKit Schema Lock-In

**What goes wrong:** Once a SwiftData model is synced through CloudKit (CKSyncEngine or the NSPersistentCloudKitContainer bridge), the CloudKit schema in production is effectively permanent for the fields that have been used. Renaming a field, changing a field type, or removing a field that already holds data in production requires either a migration path that CloudKit itself does not automate or abandoning old records. Developers who add CloudKit sync early (which TripTracker's architecture requires) and then iterate rapidly on the schema discover this the hard way after the first TestFlight build syncs real data.

**Why it happens:** CloudKit's record type system creates record types the first time a model syncs. Those record types and field names are registered in the container. Unlike a local SQLite migration, there is no `ALTER TABLE` equivalent — you can add fields (forward-compatible), but renaming, removing, or changing field types breaks sync for existing records or causes silent data loss.

**Consequences:** Users who sync between devices receive corrupt or empty data after a schema-breaking update. The only recovery is wiping the CloudKit container (destroying all user data in development) or shipping a migration that manually re-maps records — which SwiftData has no out-of-box support for as of iOS 18.

**Prevention:**
- Lock the first schema narrow and stable before enabling sync. Resist adding "maybe useful later" fields in Phase 1.
- Treat every SwiftData model property as a CloudKit field name from day one — naming conventions matter.
- Use `@Attribute(.preserveValueOnDeletion)` for soft-delete fields rather than physical removal.
- Add new fields as optional (`?`) so old records remain valid.
- Version the local SwiftData schema explicitly (`VersionedSchema` + `SchemaMigrationPlan`) from the first shipping build so future additive migrations are possible.
- Never rename a `@Model` class or a stored property on a synced model in production without a migration plan.

**Detection:** A build that syncs successfully but shows empty or duplicated data on a second device after a schema change. Watch CloudKit Dashboard for unexpected new record types.

**Phase mapping:** Critical in Phase 1 (SwiftData models). The schema defined here propagates to CloudKit when Phase 2 (sync) is wired. Address before first TestFlight distribution.

---

### Pitfall C2: MapKit SwiftUI Annotation Performance Regression

**What goes wrong:** Placing hundreds of `MapAnnotation` views (the SwiftUI-native overlay API) on a `Map` causes visible jank during pan and zoom. The SwiftUI `Map` view re-evaluates its content closure on every region change, recreating all annotation views. At 500+ pins this is a rendering bottleneck. Apps often start with a handful of test pins, ship to users who have 300-1000 saves, and then discover the map is the slowest screen.

**Why it happens:** The SwiftUI `Map` annotation system prior to iOS 17 re-computed annotations eagerly. iOS 17 introduced `MapContentBuilder` with `Marker` and `Annotation` types that are more efficient, but the fundamental issue remains: custom `Annotation` closures with non-trivial SwiftUI views (a pin with color, icon, and priority badge) are expensive to lay out at scale.

**Consequences:** Map screen becomes the worst-performing screen in the app. Users with large save libraries (the exact users with highest retention value) see the most jank. Region-change callbacks can trigger SwiftUI state updates that cascade into view refreshes.

**Prevention:**
- Use `Marker` (the system-drawn callout pin) instead of custom `Annotation` for the primary map display. Reserve custom `Annotation` only for the selected/active pin.
- Implement annotation clustering via `MKClusterAnnotation` when using `MKMapView` wrapped in `UIViewRepresentable`, or use the `MapContentBuilder` cluster support in iOS 17+.
- Keep the annotation data source a flat value-type array (`[MKAnnotation]`-equivalent structs) rather than `@Query` results passed directly into the Map closure. Filter and transform in a ViewModel before the Map sees the data.
- Use `equatable` conformance on annotation structs so SwiftUI can skip re-renders when the underlying data hasn't changed.
- Benchmark with 1000 pins before Phase 2 ships to real users.

**Detection:** Instrument with Xcode's Metal/Core Animation profiler on a real device with 500+ annotations. Look for dropped frames on pan.

**Phase mapping:** Phase 2 (Map). Establish the rendering approach early — retrofitting clustering into a view that was built without it is messy.

---

### Pitfall C3: SwiftData Threading Violations in Swift 6

**What goes wrong:** Swift 6's strict concurrency enforcement (Sendable checking, actor isolation) conflicts with SwiftData's `ModelContext`, which must be used on the thread/actor it was created on. Background operations — import parsing, AI extraction, geocoding callbacks — that touch a `ModelContext` created on the main actor crash at runtime or produce compile-time actor isolation errors that require significant refactoring.

**Why it happens:** SwiftData `ModelContext` is not `Sendable`. It is inherently tied to the actor/thread that owns it. Swift 6 makes these violations compiler errors rather than runtime warnings. Common pattern that breaks: a `Task { }` block in a service class that is not marked `@MainActor` attempts to insert into the shared main context.

**Consequences:** If threading is not designed correctly upfront, every background import (the TikTok URL fetch, geocoding call, AI extraction) requires a major refactor to fix actor violations. The refactor is not trivial — it touches the entire service → model layer boundary.

**Prevention:**
- Create a dedicated `@ModelActor` context for background insertion (SwiftData's `ModelActor` macro, introduced in iOS 17 / Swift 5.9). Do all background import operations in this actor, then pass lightweight value types back to the main actor — never pass `ModelContext` or model objects across actor boundaries.
- Define clean data transfer objects (DTOs): `PlaceImportCandidate` as a pure `Sendable` struct that travels from service → main actor → user confirmation → `ModelActor` for insertion.
- Mark all service protocols as `@MainActor` only if they are inherently UI-facing; keep `ImportService` and `GeocodingService` as `actor` types that return `Sendable` results.
- Enable strict concurrency checking (`SWIFT_STRICT_CONCURRENCY = complete`) from the start of Phase 1, not after Phase 3.

**Detection:** Build errors with strict concurrency enabled. If they accumulate over multiple phases, the fix cost compounds.

**Phase mapping:** Phase 1 (models + services setup). Set `SWIFT_STRICT_CONCURRENCY = complete` before writing any service code.

---

### Pitfall C4: CloudKit "Not Signed In to iCloud" Unhandled State

**What goes wrong:** CloudKit sync silently fails when a user is not signed in to iCloud, has iCloud Drive disabled, or is in Low Power Mode with Background App Refresh off. Apps that treat CloudKit as "always available" show stale or empty data with no explanation. Users interpret this as data loss and leave negative reviews.

**Why it happens:** `CKContainer.accountStatus` is async and apps frequently check it once at launch, cache the result, and never re-check. Sign-out mid-session, parental controls, or corporate MDM profiles can change account status at any time.

**Consequences:** User saves a place, sees it locally, switches to another device, sees nothing. Or worse: sync error silently drops the record. User blames the app.

**Prevention:**
- Subscribe to `CKAccountChanged` notification and re-check account status on every state transition.
- Show a non-blocking, dismissible banner (not a modal blocker) when iCloud is unavailable: "Your places are saved on this device. Sign in to iCloud to sync across devices."
- The app must be fully functional offline — CloudKit is an enhancement, not a requirement for the core save/list/map loop.
- Never make CloudKit account availability a gate for app entry. SIWA (Sign in with Apple) and CloudKit account state are separate — a user can be SIWA authenticated but have iCloud disabled.

**Detection:** Test in Simulator with iCloud signed out. Test with "iCloud Drive" toggled off in Settings > [Name] > iCloud while app is running.

**Phase mapping:** Phase 2 (CloudKit sync wiring). Design the offline fallback before sync goes live.

---

### Pitfall C5: TikTok URL Structure Changes Breaking Import

**What goes wrong:** TikTok's URL format, redirect chain, and metadata embed patterns change without notice. An import pipeline that relies on parsing `vm.tiktok.com` short links, scraping Open Graph tags, or following a specific redirect pattern to extract the creator's location caption will break silently when TikTok changes its web renderer, introduces bot detection, or retires the web view entirely.

**Why it happens:** TikTok has no official public API for video metadata extraction. Any scraping approach is reverse-engineering a private surface. TikTok actively changes their web app to improve performance and/or frustrate scrapers.

**Consequences:** The import feature that is central to the product's value proposition returns empty results or the wrong location for every video, with no warning to the user. Users stop using import and the paid value prop collapses.

**Prevention:**
- Design the import pipeline as a multi-layer fallback, not a single scraping path:
  1. **Layer 1:** Parse Open Graph / JSON-LD from the resolved URL (fast, works when TikTok's web renderer cooperates).
  2. **Layer 2:** Extract location/text from the share sheet's provided `NSItemProvider` metadata (description, title, URL) — no network call required.
  3. **Layer 3:** Pass the creator's caption text + video title to an LLM for place extraction when scraping fails.
  4. **Layer 4:** Fall back to a manual confirmation form pre-populated with whatever was extracted.
- Never treat the extracted location as confirmed — always route through user confirmation (IMPORT-02, IMPORT-03 in PROJECT.md already mandate this).
- Store the raw source URL and the original share text verbatim alongside every `SavedPlace`. This gives a fallback to re-process if the extraction layer is repaired later.
- Implement extraction behind `ImportService` protocol so the implementation can be swapped without touching models or UI.

**Detection:** Monthly smoke test: share a recent TikTok video to the app and verify extraction still works. CI cannot catch this — it requires a live network test.

**Phase mapping:** Phase 4 (import helpers). Do not build a brittle single-path scraper — build the layered fallback from the start.

---

### Pitfall C6: AI Place Extraction Hallucinations and Confidence Washing

**What goes wrong:** An LLM prompted with a TikTok caption like "We found the most insane waterfall outside the city!" returns a specific place name and coordinates — sometimes correct for a popular destination, but silently wrong for an obscure one. The model generates plausible-sounding location data (e.g., "Ramona Falls, OR") with high confidence even when the video is actually about a different waterfall in a different state. The user confirms without scrutinizing, and a wrong pin is saved.

**Why it happens:** LLMs are trained to be helpful and to produce structured output when asked. When the evidence in the caption is thin, the model fills in from its training distribution rather than saying "I don't know." Place disambiguation ("Central Park" could be in 40+ US cities) is a genuine hard problem that current LLMs handle inconsistently.

**Consequences:** Saved places with wrong coordinates that the user trusts because the AI sounded confident. A user who drives to the wrong waterfall because TripTracker mapped it wrong will churn immediately and write an angry review.

**Prevention:**
- Never surface an AI-extracted coordinate without a user-visible confidence indicator (IMPORT-02 already requires this — hold to it).
- Implement confidence as a structured field from the LLM, not a post-hoc calculation: prompt the model to return `{place_name, confidence: "high|medium|low", reasoning: "..."}` and use that reasoning in the UI.
- For `confidence: low`, require the user to manually confirm coordinates on the map — do not pre-fill the map pin.
- Implement same-name disambiguation by always appending geocoding verification: after extraction, run the place name through `CLGeocoder` or `MKLocalSearch` and compare the returned region to any region signal in the caption. If they conflict, downgrade confidence to low.
- For extraction, prefer named place disambiguation with broader context: "Given caption: [X], the video creator is in [inferred state/country from their profile or prior place]: what specific named place is this most likely referring to?"
- Log extraction accuracy internally (user accepted as-is, user edited name, user edited coordinates) so confidence calibration can be improved over time.

**Detection:** Manual accuracy audit: take 20 TikTok videos with varied location specificity (famous landmark, obscure trail, city reference) and measure how often the extracted pin is within 10km of the correct location.

**Phase mapping:** Phase 4 (import) and any AI planning phase. Accuracy must be measured before the feature ships as a paid value prop.

---

## Moderate Pitfalls

---

### Pitfall M1: SwiftData VersionedSchema Not Added From the Start

**What goes wrong:** The initial SwiftData schema is defined without a `VersionedSchema` and `SchemaMigrationPlan`. When the first schema change is needed (adding a field, renaming an enum case), there is no migration infrastructure in place. The migration that SwiftData performs automatically — a destructive "lightweight migration" that drops and recreates the store — wipes all locally cached data for existing users.

**Prevention:** Add `VersionedSchema` from Phase 1, even if it is a trivial v1 with no migrations yet. The structural cost is low (one file); the future benefit is enormous.

**Phase mapping:** Phase 1 (models).

---

### Pitfall M2: MapKit Region Change Causing Excessive SwiftUI Re-Renders

**What goes wrong:** Binding `Map(coordinateRegion:)` or using `@State var cameraPosition` in a SwiftUI view that also renders the annotation list causes every camera move (pan, pinch-zoom) to invalidate the view, which re-runs `@Query` or re-filters the place array. On an iPhone with 500 pins, this creates a cascade: every 1pt of drag triggers a filter recomputation.

**Prevention:**
- Separate camera state from annotation data. Use a dedicated `MapViewModel` that debounces region changes (100-250ms) before triggering any filtering.
- Cache the current filtered annotation array and only recompute when the debounced region settles.
- Do not put `@Query` directly inside the Map view — query in the parent ViewModel.

**Phase mapping:** Phase 2 (Map).

---

### Pitfall M3: Geocoding API Rate Limits and Cost Surprises

**What goes wrong:** `CLGeocoder` has undocumented rate limits. At high import volume (a user batch-importing 200 TikTok saves in one session), geocoding calls get throttled silently — they return no results rather than an error. Apps that treat geocoding as always-available will silently save places with no coordinates.

**Prevention:**
- Add a serial geocoding queue with a minimum 500ms inter-request delay.
- Treat coordinate-less saves as a valid state — a place can be saved with a name and region string but no lat/long until geocoding succeeds later.
- Expose a "re-geocode" action in place detail for places where it failed.
- Cache geocoding results so the same place name in the same session doesn't trigger duplicate calls.

**Phase mapping:** Phase 4 (import) and Phase 2 (geocoding in manual add).

---

### Pitfall M4: SIWA Token Revocation and Stale Identity State

**What goes wrong:** A user can revoke SIWA authorization from Settings > [Name] > Password & Security > Apps Using Apple ID. The app receives a `userDeletedCredential` response on the next auth check, but apps that only verify credentials at launch (not on foreground) remain in an authenticated state until the next cold launch, potentially allowing data access after revocation.

**Prevention:**
- Verify credential state on every `applicationDidBecomeActive` using `ASAuthorizationAppleIDProvider.getCredentialState(forUserID:)`.
- Handle `.revoked` and `.notFound` states by signing the user out and clearing local session state — but preserve local SwiftData records (the user may re-authenticate).
- Do not mix SIWA identity verification with CloudKit availability — they are independent states.

**Phase mapping:** Phase 2 (CloudKit/SIWA foundation wiring).

---

### Pitfall M5: App Review — Location Permission String and Extension Entitlements

**What goes wrong:** App Review rejects extensions (Share Sheet) that declare capabilities or request permissions not justified in the NSExtension's Info.plist. A share sheet extension that attempts to access location without its own `NSLocationWhenInUseUsageDescription` will be rejected even if the main app has the string. Separately, apps that request `NSLocationAlwaysAndWhenInUseUsageDescription` without a clear user benefit visible in the UI are routinely rejected.

**Prevention:**
- Add `NSLocationWhenInUseUsageDescription` to the Share Extension's Info.plist separately from the main app's — even if the extension never uses location directly, if the code path touches CoreLocation, the string must be there.
- Use only `NSLocationWhenInUseUsageDescription`, never `NSLocationAlwaysAndWhenInUseUsageDescription`, in v1. The App Review team reads permission copy carefully for travel/tracking apps.
- The location permission copy must describe a specific user benefit: "TripTracker uses your location to show nearby saved places" — not a generic "We use location to improve your experience."
- CloudKit entitlements must match exactly between main app, Share Extension, and any Widget extension. A mismatch (container ID typo, missing entitlement in the extension target) causes silent CloudKit failures that are hard to debug and may cause App Review to flag data loss.

**Detection:** Run App Review Guidelines §5.1.1 through §5.1.5 checklist before submitting any build with location or CloudKit. Check each target's entitlements file individually.

**Phase mapping:** Phase 4 (share sheet extension). Audit entitlements before first TestFlight external distribution.

---

### Pitfall M6: Place Name Real-World Changes (Link Rot and Name Drift)

**What goes wrong:** A saved place's name in the app becomes stale when the real-world place changes — restaurant closes, trail is renamed, viewpoint gets a new official name. The user's saved record still says "The Canyon Bistro" but the place is now a different restaurant. More acutely: a `sourceURL` pointing to a TikTok video that has since been deleted or made private becomes a dead link. The user taps the source link and gets a 404.

**Prevention:**
- Store the source URL as raw data, not as a live-verified resource. Display it with a "source may be unavailable" affordance rather than treating it as a guaranteed live link.
- Do not derive the place's truth from the source URL — the user's confirmed name, coordinates, and notes are the canonical record.
- For the MVP, do not implement any "refresh place from source" automation — the risk of overwriting user-confirmed data with stale or wrong re-extracted data is high.
- Consider soft-archiving rather than deleting visited places. A visited waterfall that no longer has a valid source URL is still a valid memory.

**Phase mapping:** Phase 1 (model design). Ensure `PlaceStatus` includes an archived/historical state.

---

### Pitfall M7: CloudKit Development vs Production Container Confusion

**What goes wrong:** CloudKit has two environments: Development (writable schema, for Xcode/TestFlight builds) and Production (locked schema for App Store). Records created in Development do not transfer to Production. Developers who test with real data in Development lose all records when deploying to Production for the first time. The schema must be explicitly promoted from Development to Production via CloudKit Dashboard before the App Store build goes live.

**Prevention:**
- Document the schema promotion step as a required pre-release checklist item.
- Never ask beta users to "use real data" in TestFlight builds before the Production schema is promoted and confirmed.
- Keep a separate iCloud test account for development testing that is not the developer's personal account — this avoids accidental data in the Development container that looks like Production data.

**Phase mapping:** Pre-launch checklist. Flag this explicitly before first App Store submission.

---

## Minor Pitfalls

---

### Pitfall Mi1: Coordinate Precision Overkill

**What goes wrong:** Storing coordinates at full `Double` precision (15+ decimal places) is unnecessary — a place pin accurate to 1.1cm is absurd for a travel app. The real issue is that two saves of the "same" waterfall from two different TikTok videos may have coordinates that differ by 0.001°, defeating naive duplicate detection that uses exact coordinate equality.

**Prevention:** Implement duplicate detection by proximity radius (e.g., 150 meters), not coordinate equality. Round stored coordinates to 5 decimal places (~1.1m precision) for display and clustering — store full precision internally but do not depend on it for business logic.

**Phase mapping:** Phase 1 (duplicate detection, PLACE-03).

---

### Pitfall Mi2: Scope Creep — Social Feed Pressure

**What goes wrong:** Adventure database apps that add a public social feed ("see what others are saving near you") before the personal database is solid consistently report the same outcome: the social feed becomes the product, the personal database deteriorates, and the original user (the person who wanted to organize their own saves) churns because the app no longer serves them. The feed requires moderation, spam filtering, and content policy — none of which are scoped for v1.

**Prevention:** Explicitly define what "social" means in v1 and hold the line: in TripTracker's case, social means sharing a single trip plan or saved list with a friend — not a public discovery feed. Any feature that requires reading other users' data is a separate product lane that should not be designed into the core data model until the personal loop is validated.

**Warning sign:** If a design review adds "and users can see popular places near them" without it being an explicit product decision, that is scope creep starting.

**Phase mapping:** Out of scope for v1. If social features emerge post-validation, they belong in a separate research spike before any implementation.

---

### Pitfall Mi3: Export/Import JSON Schema Without Version Field

**What goes wrong:** A user exports their 500 saved places to JSON, upgrades the app to a version that changed the schema, and the import fails silently or partially because field names changed. Without a `schemaVersion` field, there is no way to detect the mismatch.

**Prevention:** Every exported JSON must include `schemaVersion` as the first field. Import must check this field first and either migrate or reject with a clear error. App-Triage.md already mandates this — enforce it in code from Phase 1.

**Phase mapping:** Phase 1 (export/import design) and Phase 5 (polish/backup).

---

### Pitfall Mi4: App Review — AI Feature Disclosure

**What goes wrong:** Apps that send user data (place names, notes, source URLs) to a third-party AI API without disclosing this in the App Privacy section of App Store Connect and in-app privacy copy are flagged during App Review's privacy nutrition label check. With Apple's App Privacy Labels, any data type sent to a third party for non-essential purposes must be disclosed under the correct category.

**Prevention:** When AI import is added, add explicit in-flow disclosure: "To extract the place from this link, TripTracker will send the video title and description to [provider]. No notes or personal details are sent." This matches the App-Triage.md mandate and satisfies the App Review requirement.

**Phase mapping:** Phase 4 (import with AI). Required before first App Store submission that includes AI extraction.

---

## Phase-Specific Warning Summary

| Phase | Topic | Likely Pitfall | Mitigation |
|-------|-------|---------------|------------|
| Phase 1 | SwiftData model design | Schema lock-in via CloudKit | Lock narrow schema, add `VersionedSchema` immediately |
| Phase 1 | Duplicate detection | Coordinate equality fails | Use proximity radius, not exact coordinate match |
| Phase 1 | Export/import | No `schemaVersion` field | Mandate `schemaVersion` before first export is shipped |
| Phase 2 | Map annotations | Re-render cascade on pan | Debounce region changes, use `Marker` not `Annotation` for bulk |
| Phase 2 | CloudKit sync | iCloud not signed in | Offline-first UI, non-blocking sync status banner |
| Phase 2 | SIWA | Token revocation | Check credential state on every foreground event |
| Phase 2 | CloudKit | Dev vs Prod container | Never use real personal data in Development container |
| Phase 3 | Swift 6 concurrency | ModelContext threading violation | `@ModelActor` for background ops, strict concurrency on from day one |
| Phase 4 | TikTok import | URL structure changes | Multi-layer fallback, always route through user confirmation |
| Phase 4 | AI extraction | Hallucinated coordinates | Geocoding cross-check, confidence downgrade on mismatch |
| Phase 4 | Share extension | Missing entitlements in extension target | Audit each target's entitlements independently |
| Phase 4 | AI data disclosure | App Review privacy label | In-flow disclosure copy before any AI call |
| Pre-launch | CloudKit schema | Dev → Prod schema not promoted | Explicit checklist step, separate test iCloud account |

---

## Sources

**Confidence assessment:**
- Apple SwiftData + CloudKit integration behavior (schema lock-in, `VersionedSchema` requirement, `ModelActor`): HIGH — based on Apple WWDC 2023/2024 sessions and official SwiftData documentation.
- MapKit SwiftUI annotation performance: HIGH — well-documented regression reproduced by many developers; `Marker` vs `Annotation` recommendation is from Apple's own MapKit migration guide.
- Swift 6 concurrency + SwiftData threading: HIGH — `ModelContext` non-Sendable is an official constraint; `@ModelActor` is the documented solution.
- CloudKit account state handling: HIGH — `CKAccountChanged` notification and `getCredentialState` are official APIs with documented behavior.
- TikTok URL import brittleness: MEDIUM — no official TikTok public API exists; scraping reliability is inferred from general knowledge of their web app patterns and rate of change. Must be re-verified before implementation.
- AI hallucination in place extraction: MEDIUM — general LLM behavior for ambiguous named-entity extraction; specific accuracy numbers require measurement on real TikTok data.
- App Review location/extension pitfalls: HIGH — from Apple's App Review Guidelines §5.1 and developer community reports of common rejection reasons.
- CloudKit Dev vs Prod container split: HIGH — official CloudKit architecture; schema promotion is a required manual step documented in the CloudKit Dashboard.
