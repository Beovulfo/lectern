# Roadmap

Lectern's plan, kept in sync with the product spec. Shipped changes are listed in [CHANGELOG.md](../CHANGELOG.md).

Principles: lightweight and simple, no ads, no accounts, no tracking. Polish the listening experience before adding features.

## Done (0.2.0)

- [x] A folder from the iPhone or iCloud Drive becomes a playlist of chapters, in natural order
- [x] Subfolders become sections of the same playlist, played straight through
- [x] Next and previous chapter, auto-advance, skip 15 s and 30 s, playback speed, resume position
- [x] Background playback, lock screen with folder artwork, Control Center and headphone controls
- [x] Voice notes: pause and record, transcribed on the iPhone, saved next to the episode as `Episode.notes.md` (recordings in `Lectern Notes/`), notes accumulate, tap to jump back
- [x] Share all of a playlist's notes as one Markdown file for an AI chat
- [x] "Record a voice note" shortcut for Siri, Shortcuts and the Action button
- [x] Midnight design, mini player, Wave L icon
- [x] Runs on a real iPhone
- [x] CI: SwiftLint, core tests, UI tests on a simulator; semantic versioning and changelog

## Next

- [ ] A week of daily use on real study podcasts, then fix what comes up
- [ ] Pause when headphones are unplugged
- [ ] Refresh a playlist when files are added to its folder
- [ ] Voice note marks on the progress bar

## Later: study with transcripts (v2)

Transcripts travel with the episode as files with the same name:

| File next to `03 Memory.mp3` | Use |
| --- | --- |
| `03 Memory.vtt` (preferred) or `.srt` | Timed transcript: read along, tap a sentence to jump |
| `03 Memory.chapters.vtt` (optional) | Topic anchors: one cue per topic with its start time |
| `03 Memory.txt` | Plain text, for reading only |
| none | On-device transcription with `SpeechAnalyzer`, then automatic topics |

- [ ] Load `.vtt` / `.srt` transcripts and show a read-along view
- [ ] Topic anchors: a list under the player and marks on the progress bar
- [ ] Personal bookmarks at the current moment
- [ ] On-device transcription when no transcript file exists

## Backlog

- "Ask about this": ask an AI about the passage being played (parked to keep the app simple)
- Google Drive, OneDrive and other cloud providers through the Files picker
- Manual chapter reordering
- Sleep timer
- Lock screen widget button for voice notes

## Monetisation (plan, nothing built yet)

Lectern launches **free**. Later, a one-off **Support Lectern** unlock of about €3.99: it is presented honestly as supporting an independent developer, the extras are a thank-you, and the code stays public.

| | Free | Support Lectern (one-off) |
| --- | --- | --- |
| Player, subfolders, skips, speed, lock screen | Yes | Yes |
| Voice notes: record, transcript, jump back | Yes | Yes |
| Export and share notes and bookmarks | No | Yes |
| iCloud sync of notes and progress across devices | No | Yes |
| Listening stats | No | Yes |
| Themes and alternate app icons (optional) | No | Yes |

- Share notes is free today and moves to the unlock when it ships.
- Before charging: check with a gestor whether selling it requires registering as autónomo.

## App Store release checklist

| # | Step | Who |
| --- | --- | --- |
| 1 | Join the Apple Developer Program (US$99 a year, as an individual) | Toni |
| 2 | Enrol in the App Store Small Business Program (15% commission) | Toni |
| 3 | Agreements, tax and banking in App Store Connect (needed once the unlock is sold) | Toni |
| 4 | Declare EU trader status under the Digital Services Act; a trader's contact details are shown on EU product pages | Toni |
| 5 | Check the name "Lectern" is free and create the app record (fallback: "Lectern: Study Podcasts") | Toni, Claude guides |
| 6 | Signing and Xcode Cloud: every merge to main builds and uploads to TestFlight | Toni sets up, Claude configures |
| 7 | Export compliance: `ITSAppUsesNonExemptEncryption = NO` | Claude |
| 8 | Privacy policy page (no data collected), hosted on GitHub Pages | Claude writes, Toni approves |
| 9 | Privacy nutrition label: "Data not collected" | Toni answers, Claude drafts |
| 10 | Age rating questionnaire (expected 4+) | Toni |
| 11 | Listing texts in English and Spanish: name, subtitle, description, keywords | Claude drafts, Toni edits |
| 12 | Screenshots (1320 x 2868 or 1206 x 2622) from the simulator; icon is ready | Claude |
| 13 | Price: free at launch; the unlock later as an in-app purchase | Toni |
| 14 | TestFlight beta for a week of real use | Toni invites, Claude fixes |
| 15 | Submit for review, with notes on how to test (add a folder of MP3s, record a note) | Toni submits, Claude prepares |

Review risks: an empty first launch can be rejected as minimum functionality, so the reviewer needs clear test notes or a built-in sample.
