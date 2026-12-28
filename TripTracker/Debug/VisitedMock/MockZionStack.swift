#if DEBUG
import SwiftUI

/// Style A. Full-width landscapes run edge to edge like film stills, with the
/// place name set small into the scene (after the XXI Vision Peak District reference).
struct MockZionStack: View {
    var opensAt: UnitPoint = .top

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                MockPhotoView(name: "mock-zion-fog").frame(height: 262)
                MockPhotoView(name: "mock-zion-angels", alignment: .bottom)
                    .frame(height: 316)
                    .overlay(alignment: .topLeading) { title.padding(24) }
                MockPhotoView(name: "mock-zion-narrows").frame(height: 296)
                MockPhotoView(name: "mock-zion-road").frame(height: 236)
                MockPlaceLedger(
                    ink: KeepsakePalette.moon,
                    soft: KeepsakePalette.moonDim,
                    accent: KeepsakePalette.ember
                )
                .padding(.vertical, 24)
            }
        }
        .defaultScrollAnchor(opensAt)
        .ignoresSafeArea(edges: .top)
        .background(KeepsakePalette.night)
        .preferredColorScheme(.dark)
    }

    private var title: some View {
        HStack(alignment: .center, spacing: 12) {
            MockPark.named("ZION").outline
                .stroke(KeepsakePalette.print, lineWidth: 1.5)
                .frame(width: 34, height: 42)
            VStack(alignment: .leading, spacing: 1) {
                Text("Zion").font(.system(size: 34, weight: .bold, design: .serif))
                Text("National Park").font(.system(.footnote)).tracking(3)
            }
        }
        .foregroundStyle(KeepsakePalette.print)
        .shadow(color: KeepsakePalette.night.opacity(0.45), radius: 8)
        .accessibilityElement(children: .combine)
    }
}

#Preview("3 Zion, stack") { MockZionStack() }
#Preview("3 Zion, stack, end") { MockZionStack(opensAt: .bottom) }
#endif
