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
/// Like the topic map on the scrub bar: touch it and the chapter under the finger is named above,
/// with a tick at each chapter as you slide. Letting go on another chapter plays it; letting go on
/// the one playing, or well away from the strip, changes nothing. A tap on a segment plays it.
struct ChapterStrip: View {
    let titles: [String]
    let current: Int
    let onPick: (Int) -> Void
    @State private var touched: Int?

    private var count: Int { titles.count }

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .leading) {
                bar(width: width).frame(height: touched == nil ? 3 : 5)
                if let touched {
                    Text("\(touched + 1) · \(titles[touched])")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Theme.canvas)
                        .lineLimit(1)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Theme.accent))
                        .frame(maxWidth: width - 20)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                        .offset(y: -30)
                        .transition(.opacity)
                        .accessibilityHidden(true)
                }
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                // ponytail: no 8 pt threshold here (unlike the topic map): a tap must pick a chapter.
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in touched = index(at: drag.location.x, width: width) }
                    .onEnded { drag in
                        let farOff = abs(drag.location.y - proxy.size.height / 2) > 70
                        if let touched, touched != current, !farOff { onPick(touched) }
                        touched = nil
                    }
            )
        }
        .frame(height: 24)
        .sensoryFeedback(.selection, trigger: touched)
        .animation(.easeOut(duration: 0.3), value: current)
        .animation(.easeOut(duration: 0.15), value: touched)
        .accessibilityElement()
        .accessibilityLabel("Playlist chapters")
        .accessibilityIdentifier("chapterStrip")
        .accessibilityValue(titles.indices.contains(current) ? "\(current + 1) of \(count), \(titles[current])" : "")
        .accessibilityHint("Swipe up or down to play the next or previous chapter.")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment where current + 1 < count: onPick(current + 1)
            case .decrement where current > 0: onPick(current - 1)
            default: break
            }
        }
    }

    private func index(at left: CGFloat, width: CGFloat) -> Int {
        min(max(Int(left / max(width, 1) * CGFloat(count)), 0), count - 1)
    }

    @ViewBuilder private func bar(width: CGFloat) -> some View {
        if count > 40 {
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.track)
                Capsule().fill(Theme.accent.opacity(0.6))
                    .frame(width: width * CGFloat(current + 1) / CGFloat(max(count, 1)))
                if let touched {
                    Capsule().fill(Theme.accent)
                        .frame(width: max(width / CGFloat(count), 4))
                        .offset(x: width * CGFloat(touched) / CGFloat(count))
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

    private func color(for index: Int) -> Color {
        if index == current || index == touched { return Theme.accent }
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
