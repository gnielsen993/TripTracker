//
//  CelebrationOverlay.swift
//  TripTracker
//
//  Reusable celebration stamp overlay consumed by all four mark-visited surfaces.
//  Implements Plan 09-05 D-13 / D-14 / D-15.
//
//  Design contract (09-UI-SPEC §Component Inventory):
//    - Scrim: theme.colors.textPrimary.opacity(0.35) — NEVER a raw black tint (UI-SPEC line 110)
//    - Card: theme.colors.surface, radius theme.radii.lg
//    - Stamp: checkmark.seal.fill at 72pt, theme.colors.accent
//    - Headline: theme.typography.title, theme.colors.textPrimary
//    - Reduce Motion (D-15): crossfade (.opacity transition) instead of spring; haptic still fires
//    - Auto-dismiss: 2.5 seconds; also tap-to-dismiss
//    - VoiceOver: .accessibilityLabel("Milestone: <message>")
//    - Haptic: .sensoryFeedback(.success, trigger:) — first haptic in the project
//
//  Usage (ViewModifier convenience):
//    .celebrationOverlay(isPresented: $showCelebration, message: celebrationMessage)
//

import SwiftUI

// MARK: - CelebrationOverlayModifier

private struct CelebrationOverlayModifier: ViewModifier {
    @Binding var isPresented: Bool
    let message: String

    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // One-shot haptic counter — incremented only when overlay presents (not on dismiss).
    // sensoryFeedback observes this int so it never fires on the false→true→false cycle
    // that would otherwise trigger a spurious success haptic on auto-dismiss. (WR-05)
    @State private var hapticTrigger: Int = 0

    func body(content: Content) -> some View {
        content
            .overlay {
                if isPresented {
                    CelebrationOverlayContent(
                        isPresented: $isPresented,
                        message: message
                    )
                    // D-15: Motion OFF → crossfade (.opacity); Motion ON → spring scale + opacity.
                    // Corrected from the original: transition was inverted (CR-01).
                    .transition(reduceMotion ? .opacity : .scale.combined(with: .opacity))
                    .animation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.6), value: isPresented)
                }
            }
            // D-13 / D-15: haptic fires on present only; never on auto-dismiss. (WR-05 fix)
            .onChange(of: isPresented) { _, newValue in
                if newValue { hapticTrigger += 1 }
            }
            .sensoryFeedback(.success, trigger: hapticTrigger)
    }
}

// MARK: - CelebrationOverlayContent

/// The full-screen stamp card shown over any mark-visited surface.
private struct CelebrationOverlayContent: View {
    @Binding var isPresented: Bool
    let message: String

    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var stampScale: CGFloat = 0.1

    var body: some View {
        ZStack {
            // Scrim — theme token (textPrimary.opacity); see UI-SPEC line 110
            theme.colors.textPrimary.opacity(0.35)
                .ignoresSafeArea()
                .onTapGesture {
                    isPresented = false
                }

            // Celebration card
            VStack(spacing: theme.spacing.l) {
                // Stamp icon — 72pt is intentional icon size — celebration stamp
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 72)) // intentional icon size — celebration stamp
                    .foregroundStyle(theme.colors.accent)
                    .scaleEffect(stampScale)
                    .animation(
                        reduceMotion ? .none : .spring(response: 0.45, dampingFraction: 0.6),
                        value: stampScale
                    )

                // Milestone message
                Text(message)
                    .font(theme.typography.title)
                    .foregroundStyle(theme.colors.textPrimary)
                    .multilineTextAlignment(.center)
            }
            .padding(theme.spacing.xl)
            .background(
                RoundedRectangle(cornerRadius: theme.radii.lg, style: .continuous)
                    .fill(theme.colors.surface)
            )
            .padding(.horizontal, theme.spacing.xxl)
            .accessibilityLabel("Milestone: \(message)")
            .onTapGesture {
                isPresented = false
            }
        }
        .onAppear {
            // Trigger spring into view
            withAnimation(reduceMotion ? .none : .spring(response: 0.45, dampingFraction: 0.6)) {
                stampScale = 1.0
            }
        }
        // Auto-dismiss after 2.5 seconds (UI-SPEC §Interaction Contracts)
        .task {
            try? await Task.sleep(for: .seconds(2.5))
            isPresented = false
        }
    }
}

// MARK: - View Extension

extension View {
    /// Overlays the celebration stamp when `isPresented` is true.
    ///
    /// Fires `.sensoryFeedback(.success)` on presentation (D-13 — first haptic in project).
    /// Respects `@Environment(\.accessibilityReduceMotion)`:
    ///   - Motion ON: spring scale animation on the stamp
    ///   - Motion OFF (D-15): crossfade transition only; haptic still fires
    ///
    /// - Parameters:
    ///   - isPresented: Binding controlling overlay visibility. Set to `false` to dismiss.
    ///   - message: The milestone message shown in the stamp card.
    func celebrationOverlay(isPresented: Binding<Bool>, message: String) -> some View {
        modifier(CelebrationOverlayModifier(isPresented: isPresented, message: message))
    }
}
