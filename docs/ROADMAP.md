# Roadmap

## v1: a player you can use every day

- [x] Core rules: chapter ordering, navigation, skip, transcript parsing (with tests)
- [x] App skeleton: library, player screen, chapter list, background audio, lock screen controls
- [ ] First run on a real iPhone; fix what breaks
- [ ] Handle route changes (pause when headphones are unplugged)
- [x] Subfolders as sections of one playlist, played in order
- [x] Voice notes saved in the folder (`Episode.notes.md` + recordings), transcribed on device, tap to jump back
- [ ] Voice note marks on the progress bar
- [ ] Refresh a playlist when files are added to the folder
- [x] App icon
- [ ] A week of daily use on real study podcasts

## v2: study with transcripts

- [ ] Load a `.srt` or `.vtt` file with the same name as the audio file
- [ ] Topic anchors: list under the player and marks on the progress bar; tap to jump
- [ ] Personal bookmarks at the current moment
- [ ] Read-along transcript that follows playback
- [ ] On-device transcription with Apple's `SpeechAnalyzer` when no transcript exists

## Backlog

- "Ask about this": ask an AI about the passage being played (parked to keep the app simple)
- Google Drive, OneDrive and other cloud providers through the Files picker
- Manual chapter reordering
- Sleep timer
- Widgets and Lock Screen controls
- TestFlight for sharing with friends (needs the paid Apple Developer Program)
