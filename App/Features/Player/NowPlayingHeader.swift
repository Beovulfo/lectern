import SwiftUI
import UIKit

/// The top of the player: a small artwork tile, then which chapter of which playlist is playing.
/// It sits above the transcript card, so what is being said and what is playing never mix.
struct NowPlayingHeader: View {
    let caption: String
    let title: String
    let playlistName: String
    /// The playlist's artwork, or nil for the Lectern mark.
    var artwork: UIImage?

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            PlaylistArtworkTile(image: artwork)
                .frame(width: 64, height: 64)
            // The hidden copy is always as tall as a two-line title, so nothing below moves
            // from chapter to chapter.
            ZStack(alignment: .leading) {
                text(title: "Two\nlines").hidden().accessibilityHidden(true)
                text(title: title)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func text(title: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(caption)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.accent)
                .lineLimit(1)
            Text(title)
                .font(.title3.weight(.semibold))
                .tracking(-0.3)
                .foregroundStyle(Theme.ink)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
                .accessibilityAddTraits(.isHeader)
            Label(playlistName, systemImage: "folder.fill")
                .labelStyle(.titleAndIcon)
                .font(.footnote)
                .foregroundStyle(Theme.inkSubtle)
                .lineLimit(1)
        }
    }
}

/// The Lectern mark on the palette's gradient: with Midnight, the app icon in miniature.
struct BrandTile: View {
    var cornerRadius: CGFloat = 14

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(LinearGradient(colors: [Theme.deep, Theme.deepEnd],
                                 startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay {
                GeometryReader { proxy in
                    let side = min(proxy.size.width, proxy.size.height)
                    ZStack {
                        WaveLMark().stroke(Theme.accent, style: .init(lineWidth: side * 0.09, lineCap: .round, lineJoin: .round))
                        WaveLMark().stroke(Theme.signal, style: .init(lineWidth: side * 0.06, lineCap: .round, lineJoin: .round))
                    }
                }
            }
            .overlay(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).strokeBorder(.white.opacity(0.08)))
            .shadow(color: Theme.deep.opacity(0.45), radius: cornerRadius, y: cornerRadius * 0.4)
            .accessibilityHidden(true)
    }
}

/// The logo's L that turns into sound bars, drawn from the icon's 1024-point outline.
struct WaveLMark: Shape {
    func path(in rect: CGRect) -> Path {
        let scale = min(rect.width, rect.height) / 1024
        func point(_ left: CGFloat, _ top: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + left * scale, y: rect.minY + top * scale)
        }
        var path = Path()
        path.move(to: point(260, 280))
        path.addLine(to: point(260, 744))
        path.addLine(to: point(386, 744))
        path.addLine(to: point(386, 600))
        for (left, top) in [(512.0, 440.0), (638.0, 524.0), (764.0, 632.0)] {
            path.move(to: point(left, 744))
            path.addLine(to: point(left, top))
        }
        return path
    }
}

/// Where this chapter sits in the playlist: one segment per chapter, the ones before it lit softly,
/// this one in full. Past 40 chapters the segments get too thin, so it becomes one bar.
struct ChapterStrip: View {
    let count: Int
    let current: Int

    var body: some View {
        Group {
            if count > 40 {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Theme.track)
                        Capsule().fill(Theme.accent.opacity(0.6))
                            .frame(width: proxy.size.width * CGFloat(current + 1) / CGFloat(max(count, 1)))
                    }
                }
            } else {
                HStack(spacing: 3) {
                    ForEach(0..<count, id: \.self) { index in
                        Capsule().fill(color(for: index))
                    }
                }
            }
        }
        .frame(height: 3)
        .animation(.easeOut(duration: 0.3), value: current)
        .accessibilityHidden(true)
    }

    private func color(for index: Int) -> Color {
        if index == current { return Theme.accent }
        return index < current ? Theme.accent.opacity(0.35) : Theme.track
    }
}

/// The transcript card: a panel washed with the palette's brand colour from the top, with a hairline edge.
struct StageCardBackground: View {
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        shape
            .fill(LinearGradient(colors: [Theme.deep.opacity(0.30), Theme.panel.opacity(0.85)],
                                 startPoint: .top, endPoint: .bottom))
            .overlay(shape.strokeBorder(LinearGradient(colors: [Theme.deep.opacity(0.7), Theme.hairline],
                                                       startPoint: .top, endPoint: .bottom), lineWidth: 1))
    }
}
