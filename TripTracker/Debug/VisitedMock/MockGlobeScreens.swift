#if DEBUG
import SwiftUI

/// Overview. No photos: the map answers "how much have I seen?"
struct MockGlobeOverview: View {
    var body: some View {
        MockVisitedMap(focus: .everything)
            .ignoresSafeArea()
            .overlay(alignment: .bottom) {
                MockGlassPanel { MockScoreboard() }
            }
            .preferredColorScheme(.dark)
    }
}

/// One trip opened. A single chosen print stands at each stop.
struct MockGlobeTrip: View {
    var body: some View {
        MockVisitedMap(focus: .trip)
            .ignoresSafeArea()
            .overlay(alignment: .bottom) {
                MockGlassPanel { MockTripStrip() }
            }
            .preferredColorScheme(.dark)
    }
}

struct MockGlassPanel<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.theme) private var theme

    var body: some View {
        content
            .padding(theme.spacing.xl)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(
                .regular.tint(KeepsakePalette.night.opacity(0.55)),
                in: .rect(cornerRadius: theme.spacing.xxl)
            )
            .padding(.horizontal, theme.spacing.s)
    }
}

/// Every national park as its own silhouette, lit when visited.
private struct MockScoreboard: View {
    private let parks = MockPark.all.sorted { rank($0) < rank($1) }
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 13)

    private static func rank(_ park: MockPark) -> Int {
        switch park.status { case .been: 0; case .saved: 1; case .notYet: 2 }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .lastTextBaseline, spacing: 10) {
                Text("16")
                    .font(.system(size: 68, weight: .medium, design: .serif))
                    .foregroundStyle(KeepsakePalette.ember)
                Text("of 63\nnational parks")
                    .font(.system(.subheadline, design: .serif))
                    .foregroundStyle(KeepsakePalette.moon)
                Spacer()
                MockTally(value: "14", label: "states")
                MockTally(value: "9", label: "trips")
            }
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(parks) { MockEmblem(park: $0).frame(height: 19) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("16 of 63 national parks visited, 7 saved")
        }
    }
}

private struct MockTally: View {
    let value: String
    let label: String

    var body: some View {
        VStack(alignment: .trailing, spacing: 0) {
            Text(value).font(.system(.title2, design: .serif, weight: .medium))
                .foregroundStyle(KeepsakePalette.moon)
            Text(label).font(.system(.caption, design: .serif))
                .foregroundStyle(KeepsakePalette.moonDim)
        }
        .padding(.leading, 8)
    }
}

struct MockEmblem: View {
    let park: MockPark

    var body: some View {
        switch park.status {
        case .been: park.outline.fill(KeepsakePalette.ember)
        case .saved: park.outline.stroke(KeepsakePalette.saved, lineWidth: 1)
        case .notYet: park.outline.fill(KeepsakePalette.unvisited)
        }
    }
}

private struct MockTripStrip: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .firstTextBaseline) {
                Text("Southern Utah")
                    .font(.system(size: 34, weight: .medium, design: .serif))
                    .foregroundStyle(KeepsakePalette.moon)
                Spacer()
                Text("Oct 2–8, 2025")
                    .font(.system(.subheadline, design: .serif))
                    .foregroundStyle(KeepsakePalette.moonDim)
            }
            HStack(alignment: .top, spacing: 10) {
                ForEach(MockStop.southernUtah) { stop in
                    VStack(spacing: 6) {
                        MockEmblem(park: stop.park).frame(height: 44)
                        Text(stop.park.name)
                            .font(.system(.footnote, design: .serif, weight: .semibold))
                            .foregroundStyle(KeepsakePalette.moon)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Text(stop.days)
                            .font(.system(.caption2, design: .serif))
                            .foregroundStyle(KeepsakePalette.moonDim)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }
}

#Preview("1 Globe, overview") { MockGlobeOverview() }
#Preview("2 Globe, trip open") { MockGlobeTrip() }
#endif
