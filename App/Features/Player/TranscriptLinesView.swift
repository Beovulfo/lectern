import PlayerCore
import SwiftUI

/// The transcript around the playhead: the line before, the line being spoken, and the next one.
/// It reads like a page, left-aligned under a "Transcript" label, so it never looks like a title.
struct TranscriptLinesView: View {
    let cues: [TranscriptCue]
    let time: TimeInterval

    var body: some View {
        let index = TranscriptBuilder.index(in: cues, at: time)
        VStack(alignment: .leading, spacing: 0) {
            Label("Transcript", systemImage: "captions.bubble.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.accent)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 12)
            VStack(alignment: .leading, spacing: 14) {
                line(index.map { $0 - 1 }, font: .callout, color: Theme.inkSubtle, limit: 2)
                    .opacity(0.8)
                HStack(alignment: .top, spacing: 12) {
                    // The line being spoken is marked with the accent, like a finger on the page.
                    Capsule().fill(Theme.accent).frame(width: 3)
                    line(index ?? (cues.isEmpty ? nil : 0), font: .title3.weight(.medium), color: Theme.ink, limit: 5)
                        .accessibilityLabel(index.flatMap { cues.indices.contains($0) ? cues[$0].text : nil } ?? "")
                }
                .fixedSize(horizontal: false, vertical: true)
                line(index.map { $0 + 1 } ?? 1, font: .callout, color: Theme.inkSubtle, limit: 2)
            }
            .fontDesign(.serif)
            Spacer(minLength: 12)
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .animation(.easeInOut(duration: 0.25), value: index)
    }

    private func line(_ index: Int?, font: Font, color: Color, limit: Int) -> some View {
        let text = index.flatMap { cues.indices.contains($0) ? cues[$0].text : nil } ?? " "
        return Text(text)
            .font(font)
            .foregroundStyle(color)
            .lineLimit(limit)
            .frame(maxWidth: .infinity, alignment: .leading)
            // The old line goes at once and the new one rises in, so two lines never overlap.
            .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 10)), removal: .identity))
            .id(index)
    }
}
