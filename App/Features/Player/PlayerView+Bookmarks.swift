import PlayerCore
import SwiftUI

/// Bookmarks in the player: ticks on the bar and previous and next bookmark.
extension PlayerView {
    /// This playlist's bookmarks, as chapter and position.
    var bookmarkSpots: [BookmarkSpot] {
        notes.notes.filter(\.entry.isBookmark).compactMap { note in
            player.chapters.firstIndex { $0.id == note.chapterID }
                .map { BookmarkSpot(chapterIndex: $0, position: note.entry.position) }
        }
    }

    /// Notes and bookmarks in the current chapter, for the ticks on the progress bar.
    var chapterMarks: [ProgressSlider.Mark] {
        let id = player.currentChapter?.id
        return notes.notes.filter { $0.chapterID == id }
            .map { ProgressSlider.Mark(position: $0.entry.position, isBookmark: $0.entry.isBookmark) }
    }

    /// Previous and next bookmark, shown once the playlist has bookmarks.
    var bookmarkJumps: some View {
        HStack(spacing: 18) {
            Button("Previous bookmark", systemImage: "chevron.backward") { jumpToBookmark(next: false) }
                .disabled(BookmarkNavigation.previous(before: currentSpot, in: bookmarkSpots) == nil)
            Image(systemName: "bookmark.fill")
                .font(.caption)
                .foregroundStyle(Theme.accent)
                .accessibilityHidden(true)
            Button("Next bookmark", systemImage: "chevron.forward") { jumpToBookmark(next: true) }
                .disabled(BookmarkNavigation.next(after: currentSpot, in: bookmarkSpots) == nil)
        }
        .labelStyle(.iconOnly)
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(Theme.inkMuted)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Capsule().strokeBorder(Theme.hairline))
    }

    var currentSpot: BookmarkSpot {
        BookmarkSpot(chapterIndex: player.navigator.currentIndex, position: player.currentTime)
    }

    func jumpToBookmark(next: Bool) {
        let target = next
            ? BookmarkNavigation.next(after: currentSpot, in: bookmarkSpots)
            : BookmarkNavigation.previous(before: currentSpot, in: bookmarkSpots)
        guard let target else { return }
        if target.chapterIndex == player.navigator.currentIndex {
            player.seek(to: target.position)
        } else {
            _ = player.jump(toChapterID: player.chapters[target.chapterIndex].id, at: target.position)
        }
    }
}
