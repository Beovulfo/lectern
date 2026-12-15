# Changelog

All notable changes to Lectern are listed here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow [Semantic Versioning](https://semver.org/): while Lectern is below 1.0, a new feature bumps the minor number (0.2.0 → 0.3.0) and a fix bumps the patch number (0.2.0 → 0.2.1).

## [Unreleased]

## [0.2.0] - 2026-12-15

### Added
- Subfolders become sections of one playlist; playback runs straight through them, and the chapter list groups chapters under folder headers (#2).
- Voice notes: the microphone button pauses playback and records a note, transcribed on the iPhone and saved in the playlist folder as `Episode.notes.md`, with recordings in `Lectern Notes/`. Notes accumulate across sessions; tap one to jump back to that moment (#3).
- Share a playlist's notes as one Markdown file, ready to paste into an AI chat (#6).
- Mini player in the playlist library, a progress line on each playlist card, and chapter lengths in the chapter list (#5).
- Lock screen artwork from the folder's cover image, "Playlist · Section" as the subtitle, and a "Record a voice note" shortcut for Siri, Shortcuts and the Action button (#7).
- The version and build number at the bottom of the playlist library.
- CI runs SwiftLint and UI tests that play a generated sample folder in the iPhone simulator (#4). Pull requests run lint and core tests; the UI tests run after merging to main (#9).

### Changed
- Midnight design: navy-black canvas, hairline panels and a single yellow accent (#1).
- Cleaner chapter titles ("01 Welcome" shows as "Welcome"), a slimmer scrub bar, and a balanced bottom bar with Chapters, record and Notes (#5).
- Polished Wave L logo and app icon in deep blue, red and yellow.

### Fixed
- The player controls no longer jump when the chapter title changes between one and two lines (#8).

## [0.1.0] - 2026-12-15

### Added
- First version: add a folder from the iPhone or iCloud Drive as a playlist of chapters in natural order, with next and previous chapter, auto-advance, 15 s and 30 s skips, playback speed and resume position.
- Background playback with lock screen, Control Center and headphone controls.
- Core logic package with unit tests, and CI that builds the app.

[Unreleased]: https://github.com/Beovulfo/lectern/compare/v0.2.0...HEAD
[0.2.0]: https://github.com/Beovulfo/lectern/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/Beovulfo/lectern/releases/tag/v0.1.0
