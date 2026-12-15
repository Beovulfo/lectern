<p align="center"><img src="Design/logo.svg" width="112" alt="Lectern logo"></p>

<h1 align="center">Lectern</h1>

<p align="center"><strong>An ad-free player for your study podcasts, including the ones you generate with AI.</strong></p>

<p align="center">
  <!-- App Store link: replace with the real badge and URL once Lectern is published. -->
  <em>Coming soon to the App Store</em>
</p>

<p align="center">
  <img src="docs/screenshots/player.png" width="230" alt="The player, with sound waves, the current transcript line and skip controls">
  <img src="docs/screenshots/clip.png" width="230" alt="Sharing a five-second clip with its transcript">
  <img src="docs/screenshots/appearance.png" width="230" alt="Themes and app icons">
</p>

Pick a folder on your iPhone or in iCloud Drive and Lectern turns it into a playlist: each audio file is a chapter. It remembers where you stopped and plays straight on to the next chapter. You can jump back to hear a part again, or pause to record a thought. There are no ads, no accounts and no tracking. Your files stay where they are.

## Features

**Listening**
- Folders become playlists, subfolders become sections, and files play in natural order (2 before 10).
- Skip 15 s or 30 s, change speed from 0.75× to 2×, set a sleep timer, and use AirPlay.
- Lectern picks up where you left off, also after a call or when headphones come out.
- Lock screen, Control Center and headphone controls.
- Chapters stored inside M4B/M4A files show up as jump points.

**Studying**
- Voice notes: tap the microphone, speak, and the note is transcribed on the iPhone and saved next to the episode.
- Bookmarks in one tap, from the app, Siri, Shortcuts or the Action button.
- Transcripts: add a `.vtt` or `.srt` file next to an episode to see the line being spoken.
- Share a clip of a moment with its transcript and a note, or share all your notes as one file, ready for an AI chat.

**Your library**
- Edit any playlist: add files, reorder, rename or hide chapters.
- Search across playlists and episodes.
- Listening stats, themes and alternate app icons.

Lectern is free. Some optional extras can be unlocked once, which is the best way to support its development. Playback, notes and bookmarks always stay open to everyone.

## Adding your audio

1. Tap **+** and choose a folder in Files (On My iPhone or iCloud Drive), or a single audio file.
2. Optionally, add these files to the folder:

| File | What it does |
| --- | --- |
| `Episode.vtt` or `Episode.srt` | Timed transcript, shown in the player and added to shared clips |
| `Episode.notes.md` | Your voice notes and bookmarks, written by Lectern |
| `cover.jpg` or `cover.png` | Artwork for the lock screen, one per folder |

Supported audio: mp3, m4a, m4b, aac, wav, aiff, caf, flac, alac, amr, ac3, and the audio in mp4 and mov files.

## Make your own study podcasts with AI

Any AI tool that can turn sources into audio, such as Gemini Notebook, can make a series for Lectern. Give it your material and a prompt like this one:

> Digest everything at <link or attached files> and turn it into a short podcast series for me to study. Split it into small chapters of 5 to 10 minutes, one topic each, in order. Keep it concise and engaging, as a conversation I can follow while walking or driving. Start each chapter with what it covers and end with a quick recap.

Then save the episodes into one folder, numbered in order (`01 Basics.m4a`, `02 …`), and add the folder in Lectern. If the tool also gives you a transcript, save it next to each episode as a `.vtt` or `.srt` file with the same name.

## Build it yourself

You need a Mac with Xcode 26, an iPhone on iOS 26 and [Homebrew](https://brew.sh).

```sh
git clone https://github.com/Beovulfo/lectern.git
cd lectern
make setup   # installs XcodeGen and SwiftLint
make open    # generates the Xcode project and opens it
```

In Xcode, choose your team under **Signing & Capabilities** and press Run. The Xcode project is generated from [`project.yml`](project.yml) and isn't committed, so run `make project` after adding or removing files.

```sh
make test    # core logic tests
make lint    # SwiftLint
```

CI runs lint, the core tests and an app build on every pull request. The UI tests, which play a generated sample folder in the simulator, run after each merge to `main`.

## How it's built

SwiftUI, AVFoundation and SwiftData, with no third-party dependencies. The playback logic lives in a separate Swift package, `PlayerCore`, so it can be tested on its own.

```
App/                  iOS app (SwiftUI): Features/, Services/, Models/
Packages/PlayerCore/  platform-independent logic and its tests
UITests/              end-to-end tests in the simulator
Design/               logo and design notes
project.yml           XcodeGen project definition
```

More detail is in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md). Changes are listed in [CHANGELOG.md](CHANGELOG.md), with [semantic versioning](https://semver.org/).

Lectern is also an experiment in building a real app with AI. The spec, code, tests and CI here were written together with Claude.

## License

No license yet. All rights reserved.
