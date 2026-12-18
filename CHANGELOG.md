# Changelog

All notable changes to Lectern are listed here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow [Semantic Versioning](https://semver.org/): while Lectern is below 1.0, a new feature bumps the minor number (0.2.0 → 0.3.0) and a fix bumps the patch number (0.2.0 → 0.2.1).

## [Unreleased]

## [0.8.6] - 2026-12-19

### Fixed
- Lectern and Recall resume after the completed topic without rewinding into the same automatic recording pause.
- Each topic boundary opens the mic once per playback pass. Repeated time callbacks and end-of-episode notifications cannot reopen it; a deliberate rewind allows a new pass.

## [0.8.5] - 2026-12-18

### Fixed
- Recognize common audio formats consistently even when the system's file-type lookup is unavailable.
- Use the same known formats for folder imports and podcast links, preserving unsupported extensions so they cannot be mistaken for MP3 files.

## [0.8.4] - 2026-12-18

### Fixed
- Keep each hands-free voice note's recognized text together with its audio, even when subsequent file transcription fails.
- Queue note transcriptions, recover interrupted work, and offer Retry transcription for audio-only notes without losing recordings.
- Restore Save and share in Lectern mode and keep the latest hands-free command handling.

## [0.8.3] - 2026-12-18

### Fixed
- Say **retry** or **try again** to restart a take in Lectern or Recall. Say **skip** at the end of a longer answer to discard it.
- Voice hints now reflect recognition readiness. If commands are unavailable, the recording sheet explains how to use the buttons or silence.
- Saving a note preserves trailing numbers. Headset mute now stays muted.

## [0.8.2] - 2026-12-18

### Changed
- **Faster pauses**: once you've spoken, 3 seconds without talking saves (it was 5); say nothing for 5 seconds after the chime and the pause is skipped (it was 10).
- **Recall and Lectern mode are always hands-free.** Pick a mode in the sparkles menu and the mic opens by itself at each pause; the Hands-free switch is gone (you can still tap the mic). A mode kept from before becomes hands-free.

### Added
- **[Hands-free guide](docs/lectern-mode.md)**: every voice command, the timings and the language rules.
- **Voice commands on screen**: while hands-free listens, the recording sheet shows what you can say: *"save"*, *"try again"*, *"skip"* (or stop talking for 3 seconds to save; nothing said for 5 seconds skips). The sparkles menu lists them too.

### Fixed
- **Try again, then the second take wasn't saved**, and the spoken *"try again"* did nothing unless said exactly; *"try it again"*, *"again"*, *"otra vez"*, *"repetir"* now work.
- Voice commands are heard in English as well as your own language (an English *"skip"* could be missed when your phone's first language is Spanish), and the speech models they need are downloaded when a mode is picked, so they work from the first pause. If that first pause comes before the download is done, Lectern says "One moment" (on screen and out loud), waits, then chimes when you can speak.
- A short phrase with "next" or "siguiente" inside, like *"el siguiente paso"*, no longer counts as "skip": the command must be the last word.

## [0.8.1] - 2026-12-18

### Fixed
- **The scrub bar is easy to drag.** A bigger dot and touch area, and the dot lands exactly where you let go (it snapped back to the chapter start before). Near a chapter start it sticks there with a light tick.
- **Hands-free works with the phone locked.** iOS only lets an app turn the mic on while it is on screen, so at a pause on a locked phone the mic was refused and Lectern moved on at once (two pings, no time to speak). With Hands-free on, the mic now turns on when you press Play and stays on while you listen (the orange dot shows), sound thrown away until a pause; it turns off when you switch Hands-free off or stay paused for 10 minutes.
- **Try again and Skip while recording**: the recording sheet has **Try again** (throws the take away and records a new one) and, at a pause, **Skip** (no note, playback goes on) next to **Save**. Hands-free, say *"try again"* (or *"otra vez"*).
- **A press on your AirPods ends a hands-free pause**: it saves what you said, or, if you haven't spoken, moves on like "skip" (it used to save an empty note). Next on your headphones drops the answer and plays on. **"Skip" reacts faster**: it was timed from the mic level, which background noise kept up, and is now timed from your words (under a second after you say it).
- **Say "save" (or "done") to finish a hands-free note**, and it's saved at once; the word is left out of the note. The 5-second wait never ended in a room with background noise, because anything louder than a fixed level counted as talking; talking is now measured against the room's own noise.
- **Hands-free gives you time to talk.** The mic now waits for 5 seconds of quiet before it saves (it was 2 seconds, which cut you off mid-thought), and gives you 10 seconds to start. Words it recognises keep it open even when the mic sounds quiet (AirPods).
- **Saying "skip" or "next" moves on at once**, with no tap: the mic recognises it live on the iPhone. Before, the word was only read after the recording had ended, so playback went on after a long silence and it seemed not to react.

### Changed
- A thicker scrub bar, and bookmarks show as small flags above it, also on the part already played.

## [0.8.0] - 2026-12-18

### Added
- **The AI connector** (optional, off by default): touch and hold a playlist › **Share with AI…** › **Share All Playlists** (or only that one), then add Lectern as a custom connector in Claude with the 6-digit code. Claude can read the shared playlists' transcripts, chapters, notes, answers and bookmarks as text (never audio), and save chapters that come back as `.chapters.vtt` files next to the audio. Ready prompts: **Act on my Lectern notes** and **Evaluate my Recall answers** (the same prompts as the in-app buttons), **Key points and study guide**, **Study recap** and **Create podcast from…**. Up to 5 MB of text per account, encrypted, deleted 24 hours after the last sync. Episodes without a transcript can be transcribed on the iPhone first (**Transcribe Now** or **Not Now**). See the privacy policy's new AI connector section.
- The episode bar under the player's title is thicker and works like the topic map: touch or slide to see each episode with a haptic tick, let go on another episode to play it. VoiceOver can step through episodes.
- **Your AI can tidy your library** through the connector: rename playlists and episodes (names are kept in Lectern; files and folders are never renamed), sort your playlists, put a playlist's episodes in order, and pick its artwork. Changes arrive the next time Lectern syncs, with a short "Your AI tidied up…" note.
- **Number artworks 0–9**, each in its own colour, for numbered courses, in a new **Numbers** row of the artwork picker.
- **Tap the artwork in the player** to change it.
- **Search finds chapters**: type in the library search and a **Chapters** section lists matching chapters; tap one to play from its start.
- **iPad**: Lectern runs full screen on iPad, and on a Mac its window can be resized.
- **Remove from Lectern…** in a playlist's touch-and-hold menu (the swipe still works on iPhone), so playlists can be removed on a Mac too.

### Changed
- The AI prompts (Recall and Lectern mode exports, and Make Chapters with Your AI) say "chapter" where they said "topic", to match the app's names. No other wording change.
- A cleaner player, and one button style across the app: no glass circles or boxes around buttons; Play is the only round shape. The transcript sits right on the background with no card or title: the line being spoken is larger and the rest fade. One row at the bottom holds **Bookmark**, the skips, **Play** and **Record** (a line mic in the accent colour); **Clip** and **Notes** sit as small icons above the scrub bar. The episode bar at the top starts with the **Episodes** button and now stays on screen with topics too; the scrub bar is thicker and names the topic playing. Icons have no labels (names on hover and for VoiceOver). The previous and next buttons are gone: tap the episode bar under the title, use the Episodes list or your headphones.
- **Playlist › Episode › Chapter**: each file in a playlist is now an **episode** ("Episode 2 of 5", the **Episodes** list, "End of episode" sleep timer, "Episodes done" in stats), and what used to be called topics inside an episode are **chapters** ("Chapter 2 · …" under the bar, "Chapters in this episode", **Pause after chapters**, **Make Chapters with Your AI**).
- Skips are now 10 seconds, on the player, the lock screen and headphones. Tap as many times as you like, or hold to keep skipping: the running total shows above the arrow ("−30 s"). The ±30 buttons are gone. **Add topics** moved off the transcript: touch and hold the transcript › **Make Chapters with Your AI**, or let the AI connector add them.
- Turning on Recall or Lectern mode asks for the microphone right away, not at the first pause. With the mic denied, Hands-free plays on instead of stopping, and the alert has an **Open Settings** button.
- The sleep timer's moon is lit only while a timer is set, and the library marks the playing playlist with a waveform that dims when paused.
- Picking a folder with no audio shows "No audio here" instead of "Something went wrong".
- Sharing a clip copies your note and transcript only when you actually share it, so cancelling leaves your clipboard alone.
- Notes that couldn't be turned into text still go to the AI, as a line saying to listen to them in Lectern.

### Fixed
- Episodes that didn't finish transcribing (Low Power Mode, or Lectern closed mid-way) are now listed in **Share with AI…** with a **Transcribe Now** button, every time, not only when sharing was first switched on.
- On a Mac, picking a folder no longer fails with "couldn't be opened", and the app icon choice is hidden there (macOS can't change it).
- In the library and the player, the buttons at the top right (stats and **+**; AirPlay, sleep timer, study menu and speed) are now separate plain icons, so they no longer look like one button.
- **Play** on the end card of Recall or Lectern mode, at the end of a playlist, plays the last episode again. It played the last second and stopped, so it seemed to do nothing.
- The end card no longer follows you into another playlist or a chapter picked from the list, and with nothing said it reads "All done" instead of "0 answers · Your notes are ready".
- Where you are is saved however playback was started: from the library's mini player, the lock screen or CarPlay. With the player screen closed, closing the app lost it, and the playlist reopened on an earlier chapter or moment.
- Adding a folder that holds course folders no longer adds their voice-note recordings ("Lectern Notes") as episodes.

## [0.7.1] - 2026-12-17

### Fixed
- **Lectern mode** now shows **Send My Notes to AI** when listening ends after a **Play what's left** or **Play flagged** run, or with the sleep timer set to the end of the episode. It only showed after the playlist's very last episode.
- Answers and notes from Recall and Lectern mode are kept with no time limit, so the sparkles menu can still send them after iOS closes the app or days later (for example when an episode ends with the phone in your pocket). They were lost on every relaunch.
- In Recall and Lectern mode the next episode no longer starts over the pause at the end of an episode (most often at 1.5x or 2x). The end now waits until the pause is done, and asks the last pause itself if it was missed.
- Skipping the last pause where listening ends still shows the results card, and the card no longer spins forever when a note couldn't be transcribed.

## [0.7.0] - 2026-12-17

### Added
- **Topics**: episodes can be split into the ideas they cover. The scrub bar becomes a map of the topics: touch and slide along it to browse the topics by name, and let go to start one. The lock screen and CarPlay show the topic you're in, and Chapters lists the topics on top.
- **Recall** (the **sparkles** by the speed): playback stops after each topic with a short chime and a haptic, and the dock's mic glows for your answer. **Hands-free** opens the mic by itself and saves when you stop talking, or with a press on the AirPods; Skip (or Play/Next on headphones) moves on. After the last topic, **Evaluate My Answers with AI** shares each answered topic's transcript, the question and your answer with a grading prompt.
- **Lectern mode** (same menu): after each topic the pause asks "Any notes?", with no grading. Say a thought, a question or a request ("quiz me hard on this", "give me more examples", "remind me on Friday"). **Send My Notes to AI** shares the episode's topics and its whole transcript, timed, with your notes in place and a prompt that makes your AI list every request, act on each one, check the list and then practise with you one question at a time. Requests apply to a topic or a whole episode, never the whole playlist. Both modes work hands-free.
- **AI-ready exports**: every line is timed and says who speaks (`[2:10] Episode: …`, `Lectern: …`, `Learner's answer: …`, `Learner's note: …`). Voice notes you recorded on your own while listening go in at their moment too. Recall answers are graded as free recall: key points covered or missed, and Completeness, Accuracy and Understanding from 0 to 5. Answers and notes from one session go out together as **Send Answers and Notes to AI**, and the sparkles menu can send any time.
- An episode without topics pauses once, at its end, as one topic.
- **AI export evals** (`Evals/ai-export`): the export is tested on Claude Opus and ChatGPT across realistic study sessions, 3 runs each, with code checks that the AI took the right action for every request.
- **How to study with Lectern** (`docs/study-guide.md`): the whole loop, from your sources to an AI podcast with topics, listening, pausing and sending to your AI.
- Voice notes now record with AirPods' mic when they're connected.
- Topics can be **flagged for review** in Chapters, like chapters: swipe left on a topic.
- Topics come from an `Episode.chapters.vtt` next to the episode, from a podcast's chapters (saved while downloading), or from chapters inside the audio file.
- **Make topics with your AI**: tap **Add topics** on the transcript to share it with a ready prompt to any AI app, then paste the answer. Lectern saves the topics next to the episode.

## [0.6.0] - 2026-12-16

### Added
- **Add several folders at once**: pick a folder that holds a folder per course (say "Courses") and Lectern offers one playlist per subfolder. It says what will happen ("6 playlists will be created") and lists each folder with its episodes. Tap a folder to leave it out, or switch on **Merge into one** for a single playlist with a section per folder. Several audio files picked together work the same way. Folders already in your library or without audio are skipped, and a name that's taken gets a number ("Biology 2").
- The library shows each playlist's artwork on its card, the same as the player: the artwork chosen in Edit, else the folder's cover, else the Lectern mark. The playlist in the player is marked on its card, and the mini player shows its artwork too.
- **Artwork** in a playlist's Edit screen: keep the folder's own cover, show the Lectern mark, pick a photo, or choose one of 12 built-in designs (Study, Science, Languages, History and more). It shows in the player, on the lock screen and in Control Center, and nothing in the folder is changed.
- **Combine playlists**: drag one playlist onto another in the library, or choose **Combine playlists** in the **+** menu and select two or more. Name the result, and each playlist plays as a section of it, with everything you've listened to, flagged and noted. No files are moved or copied, also for folders in iCloud Drive. **Split** in the Edit screen undoes it.
- **Add from a podcast or link** in a playlist's Edit screen: another show's episodes download into Lectern and join the playlist as one more section; the same show's go into the playlist itself.
- **Check for new episodes** in the Edit screen of a downloaded show: it reads the feed only when you tap, and ticks the episodes out since your last download.
- **Remove listened episodes** in the Edit screen frees space by deleting the audio of listened episodes that Lectern downloaded. Your notes stay, and files you added from Files or iCloud Drive are never deleted.
- Episode lists open on the newest 10, with **Show more** and **Show all**, and the filter searches the whole feed, so shows with thousands of episodes stay quick.
- The download bar shows how much you are about to download, and warns when it won't fit on the iPhone.
- **Add a podcast** (tap **+**, then **Podcast or link**): search by name in Apple's podcast directory, or paste a link from Apple Podcasts, a show's website, its RSS feed or an MP3. Tick the episodes you want and they download into a playlist, on the iPhone or in a folder you choose, with progress for each one. The show's transcript (`.vtt` or `.srt`) and artwork are saved too when the feed has them. Downloading more episodes of the same show later adds them to the same playlist. Spotify, YouTube and Audible links get a short note that those apps don't allow downloads.
- The player's transcript is now the whole text, following the voice like a page: scroll to read back or ahead, tap **Now** to return, and tap any line to play from its start.
- The study actions sit in one dock at the bottom of the player: Chapters, Bookmark, a larger record button for voice notes, **Clip** (share a clip, moved here from the top bar) and Notes.
- A strip under the title shows where the chapter sits in the playlist.
- A podcast link pasted in the library's search opens it in **Add a podcast**, and a search with no matches offers to look for the podcast online.
- **Transcript language** under **Transcripts** in the Appearance screen: English, Automatic (the previous guess among your iPhone's languages), or any language the iPhone can transcribe.
- **Transcribe Again**: touch and hold a transcript in the player to redo it in the current language. The old one stays on screen until the new one is ready.
- **CarPlay**: browse your playlists and their chapters on the car screen and play from there, with skip back 15, ahead 30 and previous/next chapter on Now Playing.

### Changed
- **New player look.** What's playing (chapter, title and playlist, next to a small Lectern tile) now sits at the top, and the transcript has its own card with a **Transcript** label, left-aligned text and a marker on the line being spoken, so the two never blur together. The tile and the card take their colours from the palette chosen in Appearance.
- Episodes are transcribed in English again by default. Guessing the language from the first 20 seconds sometimes picked the wrong one, which made the whole transcript poor. Voice notes still find their language on their own.
- Transcripts made by Lectern say so at the top of the `.vtt` file, with the language used.
- Lectern now goes online, but only while you search for or download a podcast. The Privacy section in the README says what is sent where.

### Fixed
- In a combined playlist, each episode shows its own show's cover, so removing the episodes of the show with a cover no longer leaves its artwork on the others. A changed or removed cover shows the next time the playlist opens.
- A transcription no longer starts over after leaving Lectern and coming back: it keeps running instead of being thrown away. When the episode's folder can't be written, the transcript is kept in Lectern's own storage, so an episode is only transcribed once.

## [0.5.1] - 2026-12-15

### Changed
- Episodes under 20 minutes without a transcript file are transcribed automatically while they play, once, and the transcript replaces the waves. Longer episodes still wait for a tap. Turn it off under **Transcripts** in the Appearance screen.
- Voice notes and episode transcripts detect the spoken language among your iPhone's languages (Settings › General › Language & Region), so a Spanish note is no longer transcribed as English.

### Fixed
- **Save and share** opens the share sheet also when the note's transcript is ready at once or can't be made; before, the sheet sometimes didn't appear (#68).

## [0.5.0] - 2026-12-15

### Added
- Listened chapters: a chapter gets a check mark once it has played to 95%. Tap the circle in **Chapters**, or swipe right, to mark or unmark it by hand; unmarking starts it over from the beginning.
- Started chapters show a small ring with how much has played, and pick up where you left them.
- **Preview** a playlist from the library (swipe right, or touch and hold): the same chapter list, without starting playback.
- Each playlist card shows "5 of 12 listened" with a thin progress bar.
- Flag chapters for review (swipe left) and see them under **Flagged**.
- **Play what's left** plays only the chapters not yet listened, or only the flagged ones, in order.
- **Mark all listened** and **Mark all unlistened** (a fresh pass from the first chapter) in the chapter list's menu.
- **Save and share** when recording a voice note: once it's transcribed, the share sheet opens with the recording and a ready-made message (episode, moment, what was said just before, and your note), so you can ask Claude, ChatGPT or any app about it.

### Fixed
- Tapping the chapter that is playing in **Chapters** carries on instead of restarting it.
- The chapter list no longer redraws itself twice a second while playing, which saves battery.
- Chapters are marked listened also when playback was started from the lock screen or CarPlay, and in the right playlist.
- Chapters removed in Edit no longer count towards a playlist's progress, and CarPlay follows the playlist's own order.

## [0.4.2] - 2026-12-15

### Fixed
- In the transcript view, the old and new lines no longer overlap while they change: the new line fades in on its own (#60).

## [0.4.1] - 2026-12-15

### Changed
- The sound waves now follow the voice volume from the middle outwards, smoothed so they rise and fall calmly instead of shaking (#57).

## [0.4.0] - 2026-12-15

### Added
- Transcribe an episode on the iPhone when it has no transcript. Nothing runs until you tap **Transcribe this episode**; the result is saved once as a `.vtt` next to the audio, and transcribing stops when Lectern goes to the background or Low Power Mode is on (#53).
- With a transcript, the player shows the line being spoken, with the lines before and after, in place of the sound waves (#53).
- **Keep downloaded** in a playlist's Edit screen keeps every episode on the iPhone, so iCloud Drive playlists play without a connection (#54).

### Fixed
- The sound waves use less battery while they play: about 40% less work for the phone, with the same look (#55).

## [0.3.1] - 2026-12-15

### Fixed
- Less battery while listening with the screen locked: the waves, scrub bar and lock screen details no longer update twice a second when nobody can see them (#51).

## [0.3.0] - 2026-12-15

### Added
- Sleep timer: stop after a set time or at the end of the chapter, with the countdown under the scrub bar (#17).
- AirPlay button in the player, for HomePod, Apple TV, AirPlay speakers and Bluetooth (#21).
- Bookmarks: one tap, or from Siri, Shortcuts and the Action button, marks the moment without recording. Bookmarks and notes show as ticks on the scrub bar, the player jumps to the previous or next bookmark, and the notes list can show bookmarks only and remove them (#20, #26).
- Live sound waves and the transcript line replace the static logo in the player (#27).
- Share a clip: trim a moment by moving its start and end over the real sound waves, add its transcript and a note, and send it as audio. Clips can also start from a note (#16, #23, #24).
- Listening stats: minutes over the last 7 days, day streak, chapters done and time per playlist (#14).
- Themes (Midnight, Black, Mediterranean, Forest) and alternate app icons (#18).
- Where each playlist was left off can sync between devices through iCloud; it stays off until the iCloud capability is set up (#19).
- Add a single audio file as a one-episode playlist, and open audio from Files, Mail or the share sheet in Lectern. Formats are detected by type: mp3, m4a, m4b, aac, wav, aiff, caf, flac, alac, amr, ac3 and the audio in mp4 and mov files (#28).
- Lectern reopens on the player where you left off (#13).
- Edit a playlist: add audio files, reorder, remove and rename chapters (#29).
- Search playlists and episodes from the library (#41).
- Chapters stored inside an M4B or M4A file show in the chapter list under "In this episode"; tap one to jump there (#43).

### Changed
- Playback speed is remembered, playback pauses when headphones are unplugged, resumes after a call, and rewinds a few seconds after a long pause (#31).
- Shared clips keep their note and transcript: the text is copied for pasting with the audio. First and last 5 seconds preview buttons replace "listen from the start" (#32).
- Shared clips and notes end with a "Shared with Lectern" line, and clip files carry the name (#44).
- Cleaner player toolbar without the playlist title, the playlist name under the chapter title, and dark labels on accent buttons for contrast.
- The AirPlay button follows the theme colour.
- Removing a playlist asks first, the empty library explains how to start, and the player controls stay readable at the largest text sizes.

### Fixed
- End of chapter now stops at the end of the chapter instead of playing on (#17).
- Playlists could not be opened after Lectern reopened on the player (#25).
- In the clip trimmer, moving one handle no longer shifts the other: each moves on its own, and dragging the waves moves along the episode (#47).
- After sending a clip to WhatsApp, one tap opens WhatsApp with the note and transcript ready to send (#47).
- Adding a folder with no audio is refused with a message, instead of opening an empty player (#50).
- Picking a folder that is already in the library opens its playlist instead of adding it twice (#50).
- The clip sheet and Stats stay readable at the largest text sizes (#50).
- CarPlay shows the Lectern icon in its sidebar, and previous/next episode buttons on Now Playing (#50).
- The stats chart no longer shows labels like 0,05 min after a first short listen (#46).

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

[Unreleased]: https://github.com/Beovulfo/lectern/compare/v0.8.2...HEAD
[0.8.2]: https://github.com/Beovulfo/lectern/compare/v0.8.1...v0.8.2
[0.8.1]: https://github.com/Beovulfo/lectern/compare/v0.8.0...v0.8.1
[0.8.0]: https://github.com/Beovulfo/lectern/compare/v0.7.1...v0.8.0
[0.7.1]: https://github.com/Beovulfo/lectern/compare/v0.7.0...v0.7.1
[0.7.0]: https://github.com/Beovulfo/lectern/compare/v0.6.0...v0.7.0
[0.6.0]: https://github.com/Beovulfo/lectern/compare/v0.5.1...v0.6.0
[0.5.1]: https://github.com/Beovulfo/lectern/compare/v0.5.0...v0.5.1
[0.5.0]: https://github.com/Beovulfo/lectern/compare/v0.4.2...v0.5.0
[0.4.2]: https://github.com/Beovulfo/lectern/compare/v0.4.1...v0.4.2
[0.4.1]: https://github.com/Beovulfo/lectern/compare/v0.4.0...v0.4.1
[0.4.0]: https://github.com/Beovulfo/lectern/compare/v0.3.1...v0.4.0
[0.3.1]: https://github.com/Beovulfo/lectern/compare/v0.3.0...v0.3.1
[0.3.0]: https://github.com/Beovulfo/lectern/compare/v0.2.0...v0.3.0
[0.2.0]: https://github.com/Beovulfo/lectern/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/Beovulfo/lectern/releases/tag/v0.1.0
