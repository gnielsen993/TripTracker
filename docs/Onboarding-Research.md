# TripTracker onboarding research

## Product goal

The first session should make TripTracker feel like a living personal atlas and move a new user toward the activation event that matters: saving a real first place. It should not try to explain every tab.

## Findings applied

1. **Keep it fast, enjoyable, and optional.** Apple recommends that onboarding be brief and skippable. TripTracker uses three short moments and an always-visible “Explore first” exit.
2. **Teach through interaction.** Each moment gives the user something safe to touch: drop a demo pin, redraw a route, and stamp a demo memory. These interactions never write sample records to SwiftData.
3. **End in the product, not at a dead end.** The final action opens the production Add Place flow so the welcome can lead directly to first value.
4. **Use progressive disclosure.** The entrance communicates the save → plan → remember story. Detailed import, filters, planning controls, Passport lists, sync, and export stay contextual to their real screens.
5. **Defer trust requests.** Location, Sign in with Apple, ratings, payments, and any future AI disclosure are absent from onboarding. They belong at the moment a user chooses the feature that needs them.
6. **Make it recoverable.** Completion is versioned and persisted, while Settings offers “Replay Welcome” without treating a returning user as new.
7. **Respect accessibility from the first frame.** The experience uses Dynamic Type-aware theme fonts, explicit VoiceOver labels, theme contrast, and static end states when Reduce Motion is enabled.

## Sources

- [Apple Human Interface Guidelines: Onboarding](https://developer.apple.com/design/human-interface-guidelines/onboarding)
- [Apple Human Interface Guidelines: Privacy](https://developer.apple.com/design/human-interface-guidelines/privacy)
- [Apple WWDC21: Discoverable design](https://developer.apple.com/videos/play/wwdc2021/10126/)
- [Apple WWDC17: Love at First Launch](https://developer.apple.com/videos/play/wwdc2017/816/)

## Follow-up measurement

If analytics are added later, measure meaningful behavior rather than tour completion: welcome skip rate, final CTA rate, first saved place completion, time to first save, and seven-day return after a first save. Do not add an analytics SDK solely for onboarding.

## Launch and entry continuity

TripTracker's native launch storyboard and first SwiftUI frame share the same Folded Atlas artwork, centered mark size, and adaptive Forest background. The static launch screen contains no text or loading UI. The in-app frame owns the restrained settling/crossfade animation and reveals onboarding or the map as soon as the SwiftData container is ready.

Startup follows the existing CloudKit → local → memory persistence fallback order. Container creation now runs behind a retryable coordinator instead of ending in `fatalError` if every store fails. CloudKit account and Sign in with Apple checks remain non-blocking after the interactive destination appears.

A linear progress treatment is withheld for a grace period so fast launches never flash a spinner. Reduce Motion removes the logo scale and keeps only a brief opacity transition.

Sources:

- [Apple Human Interface Guidelines: Launching](https://developer.apple.com/design/human-interface-guidelines/launching)
- [Apple: Specifying your app's launch screen](https://developer.apple.com/documentation/xcode/specifying-your-apps-launch-screen/)
