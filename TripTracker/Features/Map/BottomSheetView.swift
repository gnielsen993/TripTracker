//
//  BottomSheetView.swift
//  TripTracker
//
//  Custom two-state draggable bottom sheet. Replaces .sheet(presentationDetents:)
//  per D-14.
//
//  08-03 drag fix:
//    - DragGesture is now attached to a header region via .contentShape(Rectangle()) giving
//      a hit target ≥44pt tall — not just the 36x4pt Capsule handle (RESEARCH.md Pitfall 4
//      is respected: the gesture is on the HEADER REGION ONLY, not the ScrollView content).
//    - Snap decision is extracted into the pure helper bottomSheetSnapState() so the position
//      branch compares effectiveHeight = currentHeight - dragOffset against the midpoint.
//      The old code compared the state-only currentHeight, ignoring in-flight dragOffset,
//      so a slow drag always snapped back to the current state (root cause).
//    - Tap-on-handle toggles peek ↔ full using the same helper (velocity 0 = position branch).
//

import SwiftUI

// MARK: - Sheet State

enum SheetState {
    case peek
    case full
}

// MARK: - Shared Peek Fraction

/// Fraction of the container height occupied by the sheet in the `.peek` state.
///
/// Single source of truth (WR-02): consumed by `BottomSheetView` for its own layout
/// AND by callers that must position chrome relative to the sheet's resting peek
/// height (e.g. the QuickActionPill on the Map tab). Peek height is
/// `containerHeight * bottomSheetPeekFraction` — it is NOT a fixed point value.
let bottomSheetPeekFraction: CGFloat = 0.25

// MARK: - Peek-Offset Helper

/// Returns the peek-state `targetOffset` for `BottomSheetView`.
///
/// Mirrors the peek-state `targetOffset` arithmetic inside `BottomSheetView.body`
/// (where `currentHeight = screenHeight * peekFraction`). The Wave-0
/// `BottomSheetInsetTests` pins this same arithmetic contract:
///   - `bottomSheetTargetOffset(screenHeight: 932, peekFraction: 0.25, dragOffset: 0, bottomInset: 83) == 616`
///   - `bottomSheetTargetOffset(screenHeight: 932, peekFraction: 0.25, dragOffset: 0, bottomInset: 0) == 699`
///
/// The inline `body` formula and this helper are mathematically identical for the
/// peek case — keeping them in lockstep is the goal.
func bottomSheetTargetOffset(
    screenHeight: CGFloat,
    peekFraction: CGFloat,
    dragOffset: CGFloat,
    bottomInset: CGFloat
) -> CGFloat {
    screenHeight - screenHeight * peekFraction + dragOffset - bottomInset
}

// MARK: - Snap Decision Helper

/// Decides the next sheet state after a drag or flick gesture ends.
///
/// Offset sign convention (matches the existing `targetOffset` arithmetic):
///   - Dragging UP  = negative `dragOffset`
///   - `effectiveHeight = currentHeight - dragOffset`
///   → an upward drag increases `effectiveHeight` toward `fullHeight` (sheet grows upward)
///
/// Decision rules:
///   1. `|velocity| > 300` → snap by velocity sign (positive = downward = `.peek`)
///   2. otherwise → compare `effectiveHeight` against the midpoint
///
/// Extracted as a free function (same pattern as `bottomSheetTargetOffset`) so the
/// `BottomSheetSnapTests` test suite and `BottomSheetView.body` share one contract.
func bottomSheetSnapState(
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

// MARK: - Bottom Sheet

struct BottomSheetView<Content: View>: View {
    @Binding var state: SheetState
    /// Subtracts from `targetOffset` so the sheet rests above the tab bar on screens
    /// that report full device height (e.g. Passport tab with no NavigationStack wrapper).
    /// Default of 0 preserves existing Map-tab call site behavior — no callers need to change.
    var bottomInset: CGFloat = 0
    @ViewBuilder var content: () -> Content

    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragOffset: CGFloat = 0

    private let peekFraction: CGFloat = bottomSheetPeekFraction
    private let fullFraction: CGFloat = 0.80

    var body: some View {
        GeometryReader { geometry in
            let screenHeight = geometry.size.height
            let peekHeight = screenHeight * peekFraction
            let fullHeight = screenHeight * fullFraction
            let currentHeight = state == .peek ? peekHeight : fullHeight
            let targetOffset = screenHeight - currentHeight + dragOffset - bottomInset

            VStack(spacing: 0) {
                // Drag header region — a ≥44pt tall container that covers the handle plus
                // enough padding above/below to meet the 44pt minimum tap target (HIG).
                // .contentShape(Rectangle()) extends the hit region to the full container
                // bounds, not just the visible Capsule pixels (RESEARCH.md Pitfall 4: the
                // gesture is on this HEADER REGION, not the ScrollView content below).
                VStack(spacing: 0) {
                    Capsule()
                        .fill(theme.colors.border)
                        .frame(width: 36, height: 4)
                        .padding(.vertical, theme.spacing.s)
                }
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 4)
                        .onChanged { value in
                            dragOffset = value.translation.height
                        }
                        .onEnded { value in
                            let velocity = value.predictedEndTranslation.height
                            let newState = bottomSheetSnapState(
                                state: state,
                                peekHeight: peekHeight,
                                fullHeight: fullHeight,
                                dragOffset: dragOffset,
                                velocity: velocity
                            )
                            // WR-11: reset dragOffset INSIDE the same transaction as the
                            // state change — targetOffset depends on both, so resetting the
                            // offset in a separate unanimated transaction produced a visible
                            // jump-then-settle on release.
                            if reduceMotion {
                                state = newState
                                dragOffset = 0
                            } else {
                                withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                                    state = newState
                                    dragOffset = 0
                                }
                            }
                        }
                )
                .onTapGesture {
                    // Tap on handle toggles peek ↔ full using the same snap logic
                    let newState = bottomSheetSnapState(
                        state: state,
                        peekHeight: peekHeight,
                        fullHeight: fullHeight,
                        dragOffset: 0,
                        velocity: state == .peek ? -400 : 400  // simulate a flick in the expand/collapse direction
                    )
                    if reduceMotion {
                        state = newState
                    } else {
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                            state = newState
                        }
                    }
                }

                content()
            }
            .frame(maxWidth: .infinity, minHeight: fullHeight, alignment: .top)
            .background(theme.colors.surface)
            .clipShape(
                UnevenRoundedRectangle(
                    topLeadingRadius: theme.radii.lg,
                    bottomLeadingRadius: 0,
                    bottomTrailingRadius: 0,
                    topTrailingRadius: theme.radii.lg,
                    style: .continuous
                )
            )
            .overlay(alignment: .top) {
                UnevenRoundedRectangle(
                    topLeadingRadius: theme.radii.lg,
                    bottomLeadingRadius: 0,
                    bottomTrailingRadius: 0,
                    topTrailingRadius: theme.radii.lg,
                    style: .continuous
                )
                .strokeBorder(theme.colors.border, lineWidth: 1)
                .allowsHitTesting(false)
            }
            .offset(y: targetOffset)
            .frame(maxHeight: .infinity, alignment: .bottom)
            .ignoresSafeArea(edges: .bottom)
            .animation(
                reduceMotion ? .none : .spring(response: 0.4, dampingFraction: 0.85),
                value: state
            )
        }
    }
}
