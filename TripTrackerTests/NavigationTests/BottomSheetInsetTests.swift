// Self-contained arithmetic contract for the D-08 bottomInset fix. Plan 02's production
// BottomSheetView peek-offset formula MUST match bottomSheetTargetOffset() — Plan 02's
// acceptance criteria proves the production formula equals 616/699 for these inputs.
//
// This file compiles and passes GREEN in Wave 0 with no production dependency.
// The pure helper is defined locally below — no import of TripTracker module required.
import Testing
import CoreGraphics

/// Encodes the bottomInset arithmetic contract.
///
/// This is the formula Plan 02's production `BottomSheetView` peek-offset formula must match:
///   `targetOffset = screenHeight - currentHeight + dragOffset - bottomInset`
/// where for the peek state: `currentHeight = screenHeight * peekFraction`.
///
/// Callers of `BottomSheetView` on the Passport tab supply `bottomInset: 49 + safeAreaInsets.bottom`
/// (49pt tab bar height + safe area). Default of 0 preserves Map-tab behavior.
private func bottomSheetTargetOffset(
    screenHeight: CGFloat,
    peekFraction: CGFloat,
    dragOffset: CGFloat,
    bottomInset: CGFloat
) -> CGFloat {
    screenHeight - screenHeight * peekFraction + dragOffset - bottomInset
}

@MainActor
struct BottomSheetInsetTests {

    /// The inset (49pt tab bar + 34pt safe area = 83pt) subtracts correctly from the peek offset.
    /// Without inset: targetOffset = 932 - 233 + 0 - 0 = 699.
    /// With inset 83: targetOffset = 932 - 233 + 0 - 83 = 616.
    /// The difference of 83pt proves the inset equals the tab-bar+safe-area height, not full device height.
    @Test func insetSubtractsFromPeekOffset() {
        let withInset = bottomSheetTargetOffset(screenHeight: 932, peekFraction: 0.25, dragOffset: 0, bottomInset: 83)
        let withoutInset = bottomSheetTargetOffset(screenHeight: 932, peekFraction: 0.25, dragOffset: 0, bottomInset: 0)
        #expect(withInset == 616)
        #expect(withoutInset - withInset == 83)
    }

    /// A default bottomInset of 0 leaves the targetOffset unchanged (699 for screenHeight 932 / peekFraction 0.25).
    /// This preserves existing Map-tab behavior where bottomInset defaults to 0.
    @Test func defaultInsetPreservesBehavior() {
        let result = bottomSheetTargetOffset(screenHeight: 932, peekFraction: 0.25, dragOffset: 0, bottomInset: 0)
        #expect(result == 699)
    }
}
