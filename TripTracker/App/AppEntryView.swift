import SwiftUI

struct AppEntryView<StartupOutput, Content: View>: View {
    @Environment(\.colorScheme) private var systemScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Bindable var coordinator: StartupCoordinator<StartupOutput>
    @ViewBuilder let content: () -> Content

    @State private var isMarkSettled = false

    var body: some View {
        let brandTheme = Theme.resolve(preset: .forest, scheme: systemScheme)

        ZStack {
            content()
                .opacity(coordinator.phase == .ready ? 1 : 0)
                .accessibilityHidden(coordinator.phase != .ready)

            if coordinator.phase == .launching {
                BrandedEntryFrame(
                    theme: brandTheme,
                    isSettled: isMarkSettled,
                    isShowingProgress: coordinator.isShowingProgress
                )
                .transition(.opacity)
                .zIndex(1)
            }

            if case .failed(let message) = coordinator.phase {
                StartupRecoveryView(
                    theme: brandTheme,
                    message: message,
                    onRetry: { Task { await coordinator.retry() } }
                )
                .transition(.opacity)
                .zIndex(2)
            }
        }
        .background(brandTheme.colors.background.ignoresSafeArea())
        .animation(
            .easeOut(duration: reduceMotion ? brandTheme.motion.quick : brandTheme.motion.entranceReveal),
            value: coordinator.phase
        )
        .task {
            if reduceMotion {
                isMarkSettled = true
            } else {
                withAnimation(.easeOut(duration: brandTheme.motion.entranceSettle)) {
                    isMarkSettled = true
                }
            }
            await coordinator.start()
        }
    }
}

private struct BrandedEntryFrame: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let theme: Theme
    let isSettled: Bool
    let isShowingProgress: Bool

    var body: some View {
        ZStack {
            theme.colors.background
                .ignoresSafeArea()

            VStack(spacing: theme.spacing.xl) {
                Image("LaunchMark")
                    .resizable()
                    .scaledToFit()
                    .frame(width: theme.spacing.brandMark, height: theme.spacing.brandMark)
                    .scaleEffect(
                        reduceMotion || isSettled
                            ? 1
                            : theme.motion.entranceInitialScale
                    )

                if isShowingProgress {
                    ProgressView {
                        Text("Preparing your atlas")
                            .font(theme.typography.caption)
                            .foregroundStyle(theme.colors.textSecondary)
                    }
                    .progressViewStyle(.linear)
                    .tint(theme.colors.accent)
                    .frame(maxWidth: theme.spacing.brandProgress)
                    .transition(.opacity)
                    .accessibilityIdentifier("Preparing your atlas")
                }
            }
            .padding(theme.spacing.xl)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("TripTracker")
        .accessibilityIdentifier("triptracker-brand-entry")
        .allowsHitTesting(false)
    }
}

private struct StartupRecoveryView: View {
    let theme: Theme
    let message: String
    let onRetry: () -> Void

    var body: some View {
        ZStack {
            theme.colors.background
                .ignoresSafeArea()

            VStack(spacing: theme.spacing.xl) {
                Image("LaunchMark")
                    .resizable()
                    .scaledToFit()
                    .frame(width: theme.spacing.brandMark, height: theme.spacing.brandMark)

                VStack(spacing: theme.spacing.m) {
                    Text("TripTracker couldn't finish starting")
                        .font(theme.typography.title)
                        .foregroundStyle(theme.colors.textPrimary)
                        .multilineTextAlignment(.center)

                    Text(message)
                        .font(theme.typography.body)
                        .foregroundStyle(theme.colors.textSecondary)
                        .multilineTextAlignment(.center)
                }

                Button("Try Again", action: onRetry)
                    .font(theme.typography.headline)
                    .foregroundStyle(theme.colors.background)
                    .padding(.horizontal, theme.spacing.xl)
                    .padding(.vertical, theme.spacing.m)
                    .background(theme.colors.accent, in: RoundedRectangle(cornerRadius: theme.radii.md))
            }
            .padding(theme.spacing.xl)
        }
        .accessibilityIdentifier("triptracker-startup-recovery")
    }
}

#Preview("Entry") {
    AppEntryView(coordinator: StartupCoordinator {
        try await Task.sleep(for: .seconds(3))
    }) {
        Color.clear
    }
}

#Preview("Recovery") {
    AppEntryView(coordinator: StartupCoordinator {
        throw StartupSimulationPreviewError.example
    }) {
        Color.clear
    }
}

private enum StartupSimulationPreviewError: Error {
    case example
}
