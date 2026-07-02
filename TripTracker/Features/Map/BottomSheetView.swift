//
//  BottomSheetView.swift
//  TripTracker
//
//  Custom two-state draggable bottom sheet. Replaces .sheet(presentationDetents:)
//  per D-14. DragGesture is attached to the drag handle Capsule ONLY — not the outer
//  VStack — to avoid conflicting with the ScrollView inside the Full state (RESEARCH.md Pitfall 4).
//

import SwiftUI

// MARK: - Sheet State

enum SheetState {
    case peek
    case full
}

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

    private let peekFraction: CGFloat = 0.25
    private let fullFraction: CGFloat = 0.80

    var body: some View {
        GeometryReader { geometry in
            let screenHeight = geometry.size.height
            let peekHeight = screenHeight * peekFraction
            let fullHeight = screenHeight * fullFraction
            let currentHeight = state == .peek ? peekHeight : fullHeight
            let targetOffset = screenHeight - currentHeight + dragOffset - bottomInset

            VStack(spacing: 0) {
                // Drag handle — DragGesture attaches HERE ONLY, not to the VStack.
                Capsule()
                    .fill(theme.colors.border)
                    .frame(width: 36, height: 4)
                    .padding(.top, theme.spacing.s)
                    .padding(.bottom, theme.spacing.s)
                    .gesture(
                        DragGesture(minimumDistance: 4)
                            .onChanged { value in
                                dragOffset = value.translation.height
                            }
                            .onEnded { value in
                                let velocity = value.predictedEndTranslation.height
                                let midpoint = (peekHeight + fullHeight) / 2
                                let newState: SheetState
                                if abs(velocity) > 300 {
                                    // Flick gesture: snap direction based on velocity sign
                                    newState = velocity > 0 ? .peek : .full
                                } else {
                                    // Position-based snap to nearest state
                                    newState = currentHeight < midpoint ? .peek : .full
                                }
                                if reduceMotion {
                                    state = newState
                                } else {
                                    withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                                        state = newState
                                    }
                                }
                                dragOffset = 0
                            }
                    )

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
