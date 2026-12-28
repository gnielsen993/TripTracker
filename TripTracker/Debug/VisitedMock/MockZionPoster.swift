#if DEBUG
import SwiftUI

/// Style C. A printed poster on a visible four-column grid, with the park's
/// shape knocked out of a color block (after the Filatov Grid Logic reference).
struct MockZionPoster: View {
    private let cell = CGSize(width: 93, height: 112)
    private let rows = 7

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                poster.padding(.vertical, 8)
                MockPlaceLedger(
                    ink: KeepsakePalette.ink,
                    soft: KeepsakePalette.inkSoft,
                    accent: KeepsakePalette.emberDeep
                )
            }
            .frame(maxWidth: .infinity)
        }
        .background(KeepsakePalette.paper)
        .preferredColorScheme(.light)
    }

    private var poster: some View {
        ZStack(alignment: .topLeading) {
            grid
            place(2, 0, 2, 2) {
                KeepsakePalette.emberDeep.overlay {
                    MockPark.named("ZION").outline.fill(KeepsakePalette.paper).padding(20)
                }
            }
            place(0, 0, 1, 1) { caption("National\nPark, Utah", .topLeading) }
            place(1, 0, 1, 1) { caption("October\n2025", .topLeading) }
            place(0, 3, 3, 2) { MockPhotoView(name: "mock-zion-angels") }
            place(3, 3, 1, 1) { caption("Angels Landing\n1,488 ft up", .bottomLeading) }
            place(3, 4, 1, 1) { MockPhotoView(name: "mock-zion-squirrel") }
            place(0, 5, 1, 2) { MockPhotoView(name: "mock-zion-climbers") }
            place(1, 5, 1, 1) { KeepsakePalette.emberDeep }
            place(2, 5, 2, 2) { MockPhotoView(name: "mock-zion-narrows") }
            place(1, 6, 1, 1) { caption("The\nNarrows", .bottomLeading) }
            Text("Zion")
                .font(.system(size: 203, weight: .bold))
                .tracking(-10)
                .foregroundStyle(KeepsakePalette.ink)
                .fixedSize()
                .frame(height: cell.height)
                .offset(x: -5, y: cell.height * 2 - 4)
        }
        .frame(width: cell.width * 4, height: cell.height * CGFloat(rows), alignment: .topLeading)
    }

    private var grid: some View {
        Path { path in
            for column in 0...4 {
                path.move(to: .init(x: cell.width * CGFloat(column), y: 0))
                path.addLine(to: .init(x: cell.width * CGFloat(column), y: cell.height * CGFloat(rows)))
            }
            for row in 0...rows {
                path.move(to: .init(x: 0, y: cell.height * CGFloat(row)))
                path.addLine(to: .init(x: cell.width * 4, y: cell.height * CGFloat(row)))
            }
        }
        .stroke(KeepsakePalette.emberDeep, lineWidth: 0.8)
    }

    private func place(
        _ column: Int, _ row: Int, _ width: Int, _ height: Int,
        @ViewBuilder content: () -> some View
    ) -> some View {
        content()
            .frame(width: cell.width * CGFloat(width), height: cell.height * CGFloat(height))
            .offset(x: cell.width * CGFloat(column), y: cell.height * CGFloat(row))
    }

    private func caption(_ text: LocalizedStringKey, _ alignment: Alignment) -> some View {
        Text(text)
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(KeepsakePalette.ink)
            .padding(8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
    }
}

#Preview("5 Zion, poster") { MockZionPoster() }
#endif
