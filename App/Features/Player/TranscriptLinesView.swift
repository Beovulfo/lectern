import PlayerCore
import SwiftUI

/// The transcript around the playhead: the line before, the line being spoken, and the next one.
struct TranscriptLinesView: View {
    let cues: [TranscriptCue]
    let time: TimeInterval

    var body: some View {
        let index = TranscriptBuilder.index(in: cues, at: time)
        VStack(spacing: 16) {
            line(index.map { $0 - 1 }, font: .callout, color: Theme.inkSubtle, limit: 2)
            line(index ?? (cues.isEmpty ? nil : 0), font: .title3.weight(.semibold), color: Theme.ink, limit: 4)
                .accessibilityLabel(index.flatMap { cues.indices.contains($0) ? cues[$0].text : nil } ?? "")
            line(index.map { $0 + 1 } ?? 1, font: .callout, color: Theme.inkSubtle, limit: 2)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(.easeInOut(duration: 0.25), value: index)
    }

    private func line(_ index: Int?, font: Font, color: Color, limit: Int) -> some View {
        let text = index.flatMap { cues.indices.contains($0) ? cues[$0].text : nil } ?? " "
        return Text(text)
            .font(font)
            .foregroundStyle(color)
            .lineLimit(limit)
            .frame(maxWidth: .infinity)
            // The old line goes at once and the new one rises in, so two lines never overlap.
            .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 10)), removal: .identity))
            .id(index)
    }
}
