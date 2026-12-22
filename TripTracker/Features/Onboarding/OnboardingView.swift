import SwiftUI

struct OnboardingView: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let onExplore: () -> Void
    let onSaveFirstPlace: () -> Void

    @State private var page: WelcomePage = .save

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    theme.colors.background,
                    theme.colors.accentMuted.opacity(0.18),
                    theme.colors.surface
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            TerrainLines()
                .opacity(0.34)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                welcomeHeader

                TabView(selection: $page) {
                    WelcomePageContent(
                        eyebrow: "YOUR LIVING ATLAS",
                        title: "Save what calls you",
                        message: "Keep every trail, café, overlook, and someday place together—then see where your curiosity is taking you.",
                        prompt: "Tap the atlas to save a spark"
                    ) {
                        PinDropScene()
                    }
                    .tag(WelcomePage.save)

                    WelcomePageContent(
                        eyebrow: "FROM SCATTERED TO POSSIBLE",
                        title: "Turn pins into a real plan",
                        message: "Bring nearby places together, understand the drive, and shape an adventure that fits the time you actually have.",
                        prompt: "Your places become the route"
                    ) {
                        RouteScene(isActive: page == .plan)
                    }
                    .tag(WelcomePage.plan)

                    WelcomePageContent(
                        eyebrow: "A PASSPORT THAT'S YOURS",
                        title: "Remember where you've been",
                        message: "Mark the places you visit and let every trip become part of a personal map worth looking back on.",
                        prompt: "Tap to stamp the memory"
                    ) {
                        PassportScene()
                    }
                    .tag(WelcomePage.remember)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(reduceMotion ? nil : .easeInOut, value: page)

                welcomeControls
            }
        }
        .accessibilityIdentifier("triptracker-welcome")
    }

    private var welcomeHeader: some View {
        HStack {
            Label("TripTracker", systemImage: "map.fill")
                .font(theme.typography.headline)
                .foregroundStyle(theme.colors.textPrimary)

            Spacer()

            Button("Explore first", action: onExplore)
                .font(theme.typography.callout)
                .foregroundStyle(theme.colors.textSecondary)
                .padding(.vertical, theme.spacing.s)
                .padding(.horizontal, theme.spacing.m)
                .background(theme.colors.surface.opacity(0.72), in: Capsule())
                .accessibilityHint("Skips the welcome and opens the map")
        }
        .padding(.horizontal, theme.spacing.xl)
        .padding(.top, theme.spacing.m)
    }

    private var welcomeControls: some View {
        VStack(spacing: theme.spacing.l) {
            HStack(spacing: theme.spacing.s) {
                ForEach(WelcomePage.allCases) { item in
                    Capsule()
                        .fill(item == page ? theme.colors.accent : theme.colors.border)
                        .frame(
                            width: item == page ? theme.spacing.xl : theme.spacing.s,
                            height: theme.spacing.xs
                        )
                        .animation(reduceMotion ? nil : .spring(response: 0.32), value: page)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Page \(page.rawValue + 1) of \(WelcomePage.allCases.count)")

            Button(action: advance) {
                HStack(spacing: theme.spacing.s) {
                    Text(page == .remember ? "Save my first place" : "Continue")
                    Image(systemName: page == .remember ? "plus" : "arrow.right")
                }
                .font(theme.typography.headline)
                .foregroundStyle(theme.colors.background)
                .frame(maxWidth: .infinity)
                .padding(.vertical, theme.spacing.l)
                .background(theme.colors.accent, in: RoundedRectangle(cornerRadius: theme.radii.lg))
            }
            .buttonStyle(.plain)
            .accessibilityHint(page == .remember ? "Opens the Add Place flow" : "Shows the next TripTracker experience")
        }
        .padding(.horizontal, theme.spacing.xl)
        .padding(.bottom, theme.spacing.xl)
    }

    private func advance() {
        guard let nextPage = WelcomePage(rawValue: page.rawValue + 1) else {
            onSaveFirstPlace()
            return
        }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.35)) {
            page = nextPage
        }
    }
}

private enum WelcomePage: Int, CaseIterable, Identifiable {
    case save
    case plan
    case remember

    var id: Int { rawValue }
}

private struct WelcomePageContent<Scene: View>: View {
    @Environment(\.theme) private var theme

    let eyebrow: String
    let title: String
    let message: String
    let prompt: String
    @ViewBuilder let scene: () -> Scene

    var body: some View {
        VStack(spacing: theme.spacing.xl) {
            scene()
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            VStack(spacing: theme.spacing.m) {
                Text(eyebrow)
                    .font(theme.typography.caption.weight(.bold))
                    .tracking(1.4)
                    .foregroundStyle(theme.colors.accent)

                Text(title)
                    .font(theme.typography.largeTitle)
                    .foregroundStyle(theme.colors.textPrimary)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.8)

                Text(message)
                    .font(theme.typography.body)
                    .foregroundStyle(theme.colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(theme.spacing.xs)
                    .fixedSize(horizontal: false, vertical: true)

                Label(prompt, systemImage: "hand.tap")
                    .font(theme.typography.caption)
                    .foregroundStyle(theme.colors.textTertiary)
            }
            .padding(.horizontal, theme.spacing.xl)
        }
        .padding(.top, theme.spacing.m)
        .padding(.bottom, theme.spacing.l)
    }
}

// MARK: - Living atlas scene

private struct PinDropScene: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var droppedPin = false

    var body: some View {
        Button {
            withAnimation(reduceMotion ? nil : .spring(response: 0.48, dampingFraction: 0.68)) {
                droppedPin.toggle()
            }
        } label: {
            GeometryReader { geometry in
                ZStack {
                    AtlasPlate()

                    routePath(in: geometry.size)
                        .stroke(
                            theme.colors.accentMuted.opacity(0.68),
                            style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [6, 7])
                        )

                    DemoPin(icon: "figure.hiking", label: "Zion")
                        .position(x: geometry.size.width * 0.24, y: geometry.size.height * 0.62)

                    DemoPin(icon: "cup.and.saucer.fill", label: "Moab")
                        .position(x: geometry.size.width * 0.73, y: geometry.size.height * 0.35)

                    if droppedPin {
                        DemoPin(icon: "sparkles", label: "Saved")
                            .position(x: geometry.size.width * 0.54, y: geometry.size.height * 0.7)
                            .transition(.scale.combined(with: .opacity))
                    } else {
                        Circle()
                            .stroke(theme.colors.accent, style: StrokeStyle(lineWidth: 2, dash: [4]))
                            .frame(width: theme.spacing.xxl, height: theme.spacing.xxl)
                            .position(x: geometry.size.width * 0.54, y: geometry.size.height * 0.7)
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(droppedPin ? "Demo place saved. Tap to reset." : "Tap to save a demo place on the atlas")
        .padding(.horizontal, theme.spacing.xl)
        .padding(.vertical, theme.spacing.m)
    }

    private func routePath(in size: CGSize) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: size.width * 0.24, y: size.height * 0.62))
        path.addCurve(
            to: CGPoint(x: size.width * 0.73, y: size.height * 0.35),
            control1: CGPoint(x: size.width * 0.35, y: size.height * 0.2),
            control2: CGPoint(x: size.width * 0.6, y: size.height * 0.75)
        )
        return path
    }
}

// MARK: - Route scene

private struct RouteScene: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let isActive: Bool
    @State private var routeProgress: CGFloat = 0

    var body: some View {
        Button(action: animateRoute) {
            GeometryReader { geometry in
                ZStack {
                    AtlasPlate()

                    AdventureRoute()
                        .trim(from: 0, to: routeProgress)
                        .stroke(
                            theme.colors.accent,
                            style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)
                        )
                        .padding(.horizontal, theme.spacing.xxl)
                        .padding(.vertical, theme.spacing.xl)

                    RouteStop(number: "1", label: "Trailhead")
                        .position(x: geometry.size.width * 0.2, y: geometry.size.height * 0.7)
                    RouteStop(number: "2", label: "Canyon")
                        .position(x: geometry.size.width * 0.52, y: geometry.size.height * 0.3)
                    RouteStop(number: "3", label: "Sunset")
                        .position(x: geometry.size.width * 0.8, y: geometry.size.height * 0.58)

                    VStack(spacing: theme.spacing.xs) {
                        Text("WEEKEND ADVENTURE")
                            .font(theme.typography.caption.weight(.bold))
                            .foregroundStyle(theme.colors.accent)
                        Text("3 stops  •  2 hr 18 min")
                            .font(theme.typography.callout)
                            .foregroundStyle(theme.colors.textPrimary)
                    }
                    .padding(.horizontal, theme.spacing.l)
                    .padding(.vertical, theme.spacing.m)
                    .background(theme.colors.surfaceElevated.opacity(0.94), in: RoundedRectangle(cornerRadius: theme.radii.md))
                    .overlay {
                        RoundedRectangle(cornerRadius: theme.radii.md)
                            .stroke(theme.colors.border)
                    }
                    .position(x: geometry.size.width * 0.5, y: geometry.size.height * 0.82)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("A three-stop weekend route. Tap to draw it again.")
        .padding(.horizontal, theme.spacing.xl)
        .padding(.vertical, theme.spacing.m)
        .onChange(of: isActive) { _, active in
            if active { animateRoute() }
        }
        .onAppear {
            if isActive { animateRoute() }
        }
    }

    private func animateRoute() {
        routeProgress = reduceMotion ? 1 : 0
        guard !reduceMotion else { return }
        withAnimation(.easeInOut(duration: 1.1)) {
            routeProgress = 1
        }
    }
}

// MARK: - Passport scene

private struct PassportScene: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isStamped = false

    var body: some View {
        Button {
            withAnimation(reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.62)) {
                isStamped.toggle()
            }
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: theme.radii.lg)
                    .fill(theme.colors.surface.opacity(0.9))
                    .overlay {
                        RoundedRectangle(cornerRadius: theme.radii.lg)
                            .stroke(theme.colors.border)
                    }

                VStack(spacing: theme.spacing.xl) {
                    HStack(spacing: theme.spacing.m) {
                        PassportMetric(value: "12", label: "states")
                        PassportMetric(value: "4", label: "parks")
                        PassportMetric(value: "38", label: "places")
                    }

                    ZStack {
                        Circle()
                            .stroke(theme.colors.accent.opacity(0.32), lineWidth: 2)
                        Circle()
                            .stroke(theme.colors.accent, style: StrokeStyle(lineWidth: 3, dash: [3, 5]))
                            .padding(theme.spacing.s)
                        VStack(spacing: theme.spacing.xs) {
                            Image(systemName: "mountain.2.fill")
                                .font(theme.typography.title)
                            Text(isStamped ? "ADVENTURE LOGGED" : "TAP TO VISIT")
                                .font(theme.typography.caption.weight(.bold))
                        }
                        .foregroundStyle(theme.colors.accent)
                    }
                    .frame(width: theme.spacing.iconLarge * 2.25, height: theme.spacing.iconLarge * 2.25)
                    .rotationEffect(.degrees(isStamped ? -8 : 0))
                    .scaleEffect(isStamped ? 1.08 : 0.86)
                    .opacity(isStamped ? 1 : 0.58)
                }
                .padding(theme.spacing.xl)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isStamped ? "Adventure logged. Tap to reset the demo stamp." : "Tap to stamp a demo adventure")
        .padding(.horizontal, theme.spacing.xl)
        .padding(.vertical, theme.spacing.m)
    }
}

// MARK: - Scene components

private struct AtlasPlate: View {
    @Environment(\.theme) private var theme

    var body: some View {
        RoundedRectangle(cornerRadius: theme.radii.lg)
            .fill(theme.colors.surface.opacity(0.82))
            .overlay {
                RoundedRectangle(cornerRadius: theme.radii.lg)
                    .stroke(theme.colors.border)
            }
            .overlay {
                TerrainLines()
                    .clipShape(RoundedRectangle(cornerRadius: theme.radii.lg))
            }
            .shadow(color: theme.colors.textPrimary.opacity(0.08), radius: theme.spacing.l, y: theme.spacing.s)
    }
}

private struct TerrainLines: View {
    @Environment(\.theme) private var theme

    var body: some View {
        Canvas { context, size in
            let step = max(size.width, size.height) / 7
            for index in 0..<9 {
                let inset = CGFloat(index) * step * 0.42
                let rect = CGRect(
                    x: size.width * 0.5 - inset,
                    y: size.height * 0.42 - inset * 0.72,
                    width: inset * 2,
                    height: inset * 1.45
                )
                context.stroke(
                    Path(ellipseIn: rect),
                    with: .color(theme.colors.accentMuted.opacity(0.18)),
                    lineWidth: 1
                )
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct DemoPin: View {
    @Environment(\.theme) private var theme
    let icon: String
    let label: String

    var body: some View {
        VStack(spacing: theme.spacing.xs) {
            Image(systemName: icon)
                .font(theme.typography.headline)
                .foregroundStyle(theme.colors.background)
                .padding(theme.spacing.m)
                .background(theme.colors.accent, in: Circle())
                .overlay(alignment: .bottom) {
                    Circle()
                        .fill(theme.colors.accent)
                        .frame(width: theme.spacing.s, height: theme.spacing.s)
                        .offset(y: theme.spacing.xs)
                }
            Text(label)
                .font(theme.typography.caption.weight(.semibold))
                .foregroundStyle(theme.colors.textPrimary)
                .padding(.horizontal, theme.spacing.s)
                .padding(.vertical, theme.spacing.xs)
                .background(theme.colors.surfaceElevated.opacity(0.92), in: Capsule())
        }
    }
}

private nonisolated struct AdventureRoute: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY * 0.72))
        path.addCurve(
            to: CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.28),
            control1: CGPoint(x: rect.minX + rect.width * 0.18, y: rect.maxY),
            control2: CGPoint(x: rect.midX - rect.width * 0.18, y: rect.minY)
        )
        path.addCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.58),
            control1: CGPoint(x: rect.midX + rect.width * 0.2, y: rect.minY + rect.height * 0.12),
            control2: CGPoint(x: rect.maxX - rect.width * 0.2, y: rect.maxY * 0.9)
        )
        return path
    }
}

private struct RouteStop: View {
    @Environment(\.theme) private var theme
    let number: String
    let label: String

    var body: some View {
        VStack(spacing: theme.spacing.xs) {
            Text(number)
                .font(theme.typography.caption.weight(.bold))
                .foregroundStyle(theme.colors.background)
                .frame(width: theme.spacing.xxl, height: theme.spacing.xxl)
                .background(theme.colors.accent, in: Circle())
            Text(label)
                .font(theme.typography.caption)
                .foregroundStyle(theme.colors.textPrimary)
        }
    }
}

private struct PassportMetric: View {
    @Environment(\.theme) private var theme
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: theme.spacing.xs) {
            Text(value)
                .font(theme.typography.title)
                .foregroundStyle(theme.colors.textPrimary)
            Text(label)
                .font(theme.typography.caption)
                .foregroundStyle(theme.colors.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    OnboardingView(onExplore: {}, onSaveFirstPlace: {})
        .environment(\.theme, Theme.resolve(preset: .forest, scheme: .light))
}
