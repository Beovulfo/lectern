import SwiftUI

/// The picture in a shared clip video: what was said, the note, and where it comes from.
struct ClipCard: View {
    let note: String
    let transcript: String?
    let episodeTitle: String
    let playlistName: String
    let timeLabel: String

    var body: some View {
        VStack(alignment: .leading, spacing: 36) {
            HStack(spacing: 14) {
                Image("Artwork")
                    .resizable()
                    .frame(width: 64, height: 64)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                VStack(alignment: .leading, spacing: 4) {
                    Text(episodeTitle)
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(2)
                    Text("\(playlistName) · \(timeLabel)")
                        .font(.system(size: 26))
                        .foregroundStyle(Theme.inkSubtle)
                        .lineLimit(1)
                }
            }

            if let transcript, !transcript.isEmpty {
                Text("“\(transcript)”")
                    .font(.system(size: 44, weight: .medium, design: .serif))
                    .foregroundStyle(Theme.ink)
                    .lineSpacing(6)
                    .minimumScaleFactor(0.45)
            }

            if !note.isEmpty {
                HStack(alignment: .top, spacing: 16) {
                    Capsule().fill(Theme.accent).frame(width: 6)
                    Text(note)
                        .font(.system(size: 36))
                        .foregroundStyle(Theme.inkMuted)
                        .minimumScaleFactor(0.5)
                }
                .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)

            HStack {
                Image(systemName: "waveform")
                    .foregroundStyle(Theme.accent)
                Text("Shared from Lectern")
                    .foregroundStyle(Theme.inkSubtle)
            }
            .font(.system(size: 26, weight: .medium))
        }
        .padding(80)
        .frame(width: 1080, height: 1080, alignment: .topLeading)
        .background {
            RadialGradient(colors: [Theme.glow, Theme.canvas], center: .top, startRadius: 0, endRadius: 900)
        }
    }

    /// The card as a picture for the video.
    @MainActor
    func image() -> CGImage? {
        let renderer = ImageRenderer(content: self)
        renderer.scale = 1
        renderer.proposedSize = ProposedViewSize(width: 1080, height: 1080)
        return renderer.cgImage
    }
}
