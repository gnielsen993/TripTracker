#if DEBUG
import SwiftUI

/// Style B. Prints laid by hand over the park's shape cut from colored paper.
/// Drag any print to move it.
struct MockZionScrapbook: View {
    private let prints = [
        MockPrint(photo: "mock-zion-angels", size: .init(width: 222, height: 152), at: .init(x: 270, y: 196), tilt: 4),
        MockPrint(photo: "mock-zion-narrows", size: .init(width: 132, height: 184), at: .init(x: 88, y: 386), tilt: -5),
        MockPrint(photo: "mock-zion-climbers", size: .init(width: 92, height: 128), at: .init(x: 338, y: 384), tilt: 6),
        MockPrint(photo: "mock-zion-squirrel", size: .init(width: 112, height: 112), at: .init(x: 206, y: 500), tilt: -7),
        MockPrint(photo: "mock-zion-snowfall", size: .init(width: 110, height: 142), at: .init(x: 82, y: 588), tilt: 3),
        MockPrint(photo: "mock-zion-road", size: .init(width: 158, height: 114), at: .init(x: 300, y: 628), tilt: -3)
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                ZStack(alignment: .topLeading) {
                    MockPark.named("ZION").outline
                        .fill(KeepsakePalette.emberDeep)
                        .shadow(color: KeepsakePalette.ink.opacity(0.3), radius: 2, y: 2)
                        .frame(width: 372, height: 540)
                        .offset(x: 15, y: 104)
                    ForEach(prints) { MockDraggablePrint(item: $0) }
                    Text("Zion")
                        .font(.system(size: 76, weight: .black, design: .serif))
                        .foregroundStyle(KeepsakePalette.ink)
                        .offset(x: 22, y: 14)
                }
                .frame(width: 402, height: 712)
                MockPlaceLedger(
                    ink: KeepsakePalette.ink,
                    soft: KeepsakePalette.inkSoft,
                    accent: KeepsakePalette.emberDeep
                )
            }
        }
        .background(KeepsakePalette.paper)
        .preferredColorScheme(.light)
    }
}

private struct MockPrint: Identifiable {
    let photo: String
    let size: CGSize
    let at: CGPoint
    let tilt: Double
    var id: String { photo }
}

private struct MockDraggablePrint: View {
    let item: MockPrint
    @State private var moved = CGSize.zero
    @GestureState private var drag = CGSize.zero

    var body: some View {
        MockPhotoView(name: item.photo)
            .frame(width: item.size.width, height: item.size.height)
            .padding(7)
            .background(KeepsakePalette.print)
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(KeepsakePalette.tape.opacity(0.82))
                    .frame(width: 52, height: 17)
                    .rotationEffect(.degrees(-item.tilt * 1.6))
                    .offset(y: -9)
            }
            .shadow(color: KeepsakePalette.ink.opacity(drag == .zero ? 0.28 : 0.42), radius: drag == .zero ? 4 : 14, y: 4)
            .rotationEffect(.degrees(item.tilt))
            .position(item.at)
            .offset(x: moved.width + drag.width, y: moved.height + drag.height)
            .gesture(
                DragGesture()
                    .updating($drag) { value, state, _ in state = value.translation }
                    .onEnded { moved.width += $0.translation.width; moved.height += $0.translation.height }
            )
    }
}

#Preview("4 Zion, scrapbook") { MockZionScrapbook() }
#endif
