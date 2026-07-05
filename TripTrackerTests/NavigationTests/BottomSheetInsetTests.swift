//
//  BottomSheetInsetTests.swift
//  TripTrackerTests
//
//  Pins the PRODUCTION bottom-sheet arithmetic (WR-13): bottomSheetTargetOffset and
//  bottomSheetSnapState are the file-level free functions in BottomSheetView.swift,
//  imported via @testable. The previous version of this file defined private local
//  copies of both helpers and tested those — the production functions could regress
//  arbitrarily while every test stayed green (a known false-green trap in this
//  codebase per project MEMORY).
//
//  08-03: BottomSheetSnapTests cover the dragOffset-aware snap logic extracted into
//  bottomSheetSnapState(). Production and tests now share literally one implementation.
//

import Testing
import CoreGraphics
@testable import TripTracker

// MARK: - Offset contract (D-08 bottomInset fix)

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

    /// The shared peek fraction constant (WR-02) matches the value these contracts assume.
    @Test func sharedPeekFractionIsQuarterHeight() {
        #expect(bottomSheetPeekFraction == 0.25)
    }
}

// MARK: - 08-03: Snap decision contract (production bottomSheetSnapState)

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
