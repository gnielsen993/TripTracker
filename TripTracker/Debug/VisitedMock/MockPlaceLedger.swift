#if DEBUG
import SwiftUI

/// The written half of a place page: visits, trails and a line from you.
struct MockPlaceLedger: View {
    let ink: Color
    let soft: Color
    let accent: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            Text("Started up the chains in the dark. Nobody else on the ridge until sunrise.")
                .font(.system(.title3, design: .serif))
                .italic()
                .foregroundStyle(ink)
            VStack(alignment: .leading, spacing: 12) {
                heading("Two visits")
                row("October 2025", "3 days, Southern Utah")
                row("February 2023", "1 day, in the snow")
            }
            VStack(alignment: .leading, spacing: 12) {
                heading("On foot")
                trail("Angels Landing", done: true)
                trail("The Narrows", done: true)
                trail("Observation Point", done: false)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(24)
    }

    private func heading(_ text: LocalizedStringKey) -> some View {
        Text(text).font(.system(.headline, design: .serif)).foregroundStyle(accent)
    }

    private func row(_ title: LocalizedStringKey, _ detail: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).foregroundStyle(ink)
            Spacer()
            Text(detail).foregroundStyle(soft)
        }
        .font(.system(.subheadline, design: .serif))
    }

    private func trail(_ name: LocalizedStringKey, done: Bool) -> some View {
        HStack {
            Text(name).foregroundStyle(done ? ink : soft)
            Spacer()
            Image(systemName: done ? "checkmark" : "bookmark")
                .foregroundStyle(done ? accent : soft)
                .accessibilityLabel(done ? "Done" : "Saved for next time")
        }
        .font(.system(.subheadline, design: .serif))
    }
}
#endif
