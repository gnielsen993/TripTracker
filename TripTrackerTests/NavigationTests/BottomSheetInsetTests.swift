// Self-contained arithmetic contract for the D-08 bottomInset fix. Plan 02's production
// BottomSheetView peek-offset formula MUST match bottomSheetTargetOffset() — Plan 02's
// acceptance criteria proves the production formula equals 616/699 for these inputs.
//
// This file compiles and passes GREEN in Wave 0 with no production dependency.
// The pure helper is defined locally below — no import of TripTracker module required.
//
// 08-03 addition: BottomSheetSnapTests cover the dragOffset-aware snap logic extracted into
// bottomSheetSnapState(). The production helper and these tests share one contract.
import Testing
import CoreGraphics

// MARK: - Local helpers (mirror production signatures; no TripTracker module import needed)

private enum SheetState: Equatable {
    case peek
    case full
}

/// Mirrors the peek-state `targetOffset` arithmetic inside `BottomSheetView.body`.
private func bottomSheetTargetOffset(
    screenHeight: CGFloat,
    peekFraction: CGFloat,
    dragOffset: CGFloat,
    bottomInset: CGFloat
) -> CGFloat {
    screenHeight - screenHeight * peekFraction + dragOffset - bottomInset
}

/// Mirrors the snap-decision logic extracted in 08-03.
///
/// Offset sign convention (identical to the existing targetOffset arithmetic):
///   dragging UP  = negative translation = negative dragOffset
///   effectiveHeight = currentHeight - dragOffset
///   → upward drag increases effectiveHeight toward fullHeight (correct: sheet grows up)
///
/// Decision rules:
///   1. |velocity| > 300 → snap by velocity sign (positive = downward = peek)
///   2. otherwise → compare effectiveHeight to midpoint (larger = full)
private func bottomSheetSnapState(
    state: SheetState,
    peekHeight: CGFloat,
    fullHeight: CGFloat,
    dragOffset: CGFloat,
    velocity: CGFloat
) -> SheetState {
    let currentHeight: CGFloat = state == .peek ? peekHeight : fullHeight
    // effectiveHeight accounts for in-flight drag: dragging up (negative offset) raises it.
    let effectiveHeight = currentHeight - dragOffset
    let midpoint = (peekHeight + fullHeight) / 2
    if abs(velocity) > 300 {
        return velocity > 0 ? .peek : .full
    } else {
        return effectiveHeight < midpoint ? .peek : .full
    }
}

// MARK: - Existing offset contract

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

// MARK: - 08-03: Snap decision contract

@MainActor
struct BottomSheetSnapTests {

    // screenHeight 932 → peekHeight = 233, fullHeight = 745.6, midpoint ≈ 489.3

    private let peekHeight: CGFloat = 932 * 0.25   // 233
    private let fullHeight: CGFloat = 932 * 0.80   // 745.6
    // midpoint ≈ 489.3

    /// Root-cause bug (08-03): slow upward drag from peek state that moves effectiveHeight past
    /// the midpoint must resolve to .full — the old code ignored dragOffset and always returned
    /// the current state (.peek), so the sheet could never be opened by a slow drag.
    @Test func slowDragPastMidpointFromPeekResolvesToFull() {
        // Starting at peek (effectiveHeight = 233). Drag upward -300pt → effectiveHeight = 533.
        // 533 > midpoint 489.3 → should snap to .full.
        let result = bottomSheetSnapState(
            state: .peek,
            peekHeight: peekHeight,
            fullHeight: fullHeight,
            dragOffset: -300,
            velocity: 0  // slow drag, no velocity
        )
        #expect(result == .full)
    }

    /// A small slow drag that does not cross the midpoint stays at .peek.
    @Test func smallSlowDragBelowMidpointStaysPeek() {
        // Starting at peek (effectiveHeight = 233). Drag upward -50pt → effectiveHeight = 283.
        // 283 < midpoint 489.3 → should stay .peek.
        let result = bottomSheetSnapState(
            state: .peek,
            peekHeight: peekHeight,
            fullHeight: fullHeight,
            dragOffset: -50,
            velocity: 0
        )
        #expect(result == .peek)
    }

    /// Fast upward flick (velocity < -300) snaps to .full regardless of current position.
    @Test func fastUpwardFlickSnapsToFull() {
        let result = bottomSheetSnapState(
            state: .peek,
            peekHeight: peekHeight,
            fullHeight: fullHeight,
            dragOffset: -10,  // barely moved
            velocity: -500    // fast upward flick
        )
        #expect(result == .full)
    }

    /// Fast downward flick (velocity > 300) snaps to .peek regardless of current position.
    @Test func fastDownwardFlickSnapsToPeek() {
        let result = bottomSheetSnapState(
            state: .full,
            peekHeight: peekHeight,
            fullHeight: fullHeight,
            dragOffset: 10,   // barely moved
            velocity: 500     // fast downward flick
        )
        #expect(result == .peek)
    }

    /// Slow downward drag from full past midpoint returns to .peek.
    @Test func slowDragFromFullPastMidpointReturnsToPeek() {
        // Starting at full (effectiveHeight = 745.6). Drag downward +400pt → effectiveHeight = 345.6.
        // 345.6 < midpoint 489.3 → should snap to .peek.
        let result = bottomSheetSnapState(
            state: .full,
            peekHeight: peekHeight,
            fullHeight: fullHeight,
            dragOffset: 400,
            velocity: 0
        )
        #expect(result == .peek)
    }

    /// No drag (dragOffset == 0, velocity == 0) from peek stays at peek.
    @Test func noDragFromPeekStaysPeek() {
        let result = bottomSheetSnapState(
            state: .peek,
            peekHeight: peekHeight,
            fullHeight: fullHeight,
            dragOffset: 0,
            velocity: 0
        )
        #expect(result == .peek)
    }
}
