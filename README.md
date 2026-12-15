<p align="center"><img src="Design/logo.svg" width="128" alt="Lectern logo"></p>

<h1 align="center">Lectern</h1>

<p align="center"><strong>An ad-free player for your study podcasts, including the ones you generate with AI.</strong></p>

Pick a folder on your iPhone or in iCloud Drive, and every audio file in it becomes a chapter of one playlist. Lectern remembers where you stopped, moves to the next chapter on its own, and makes it easy to jump back and hear a part again.

Lectern is also an experiment in building a real app with AI: the spec, code, tests and CI in this repository were written together with Claude.

## Features

**v1 (in progress)**

- Add a folder from your iPhone or iCloud Drive as a playlist; files play as chapters in natural order (2 before 10)
- Subfolders become sections of the same playlist, and playback runs straight through them
- Next and previous chapter, auto-advance to the next chapter
- Skip back 15 s and 30 s, forward 15 s and 30 s
- Resume where you left off, per playlist
- Background playback, lock screen, Control Center and headphone controls
- Playback speed 0.75x to 2x
- Voice notes: tap the microphone, playback pauses, speak; the note is transcribed on the iPhone and saved in the folder next to its episode

**Planned:** transcript anchors to jump between topics, bookmarks, Google Drive and other cloud providers. See [docs/ROADMAP.md](docs/ROADMAP.md).

No ads, no accounts, no tracking. Files are read in place and never leave your phone or your iCloud Drive.

## Requirements

- Mac with Xcode 26 or later
- iPhone on iOS 26 or later
- [Homebrew](https://brew.sh) for XcodeGen

## Getting started

```sh
git clone https://github.com/Beovulfo/lectern.git
cd lectern
make setup   # installs XcodeGen and SwiftLint
make open    # generates the Xcode project and opens it
```

In Xcode, select the **Lectern** target, open **Signing & Capabilities**, choose your team, connect your iPhone and press Run. With a free Apple account the app must be reinstalled every 7 days.

The `.xcodeproj` is generated from [`project.yml`](project.yml) and not committed, so the project file never causes merge conflicts. Run `make project` after adding or removing files.

## Project layout

```
App/                      iOS app target (SwiftUI)
  Features/Library/       playlist list, folder picker
  Features/Player/        player screen, chapter list
  Models/                 SwiftData models
  Services/               playback, lock screen, folder access
Packages/PlayerCore/      platform-independent logic + unit tests
docs/                     architecture and roadmap
Design/                   logo source and colours
project.yml               XcodeGen project definition
```

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for how the parts fit together.

## Tests

```sh
make test
```

CI on GitHub Actions runs on every push and pull request: SwiftLint, the core logic tests, and the UI tests, which launch the app in an iPhone simulator with a generated sample folder and play through it.

To run the UI tests locally, press Cmd-U in Xcode.

## Versioning

Lectern uses [semantic versioning](https://semver.org/); every change is listed in [CHANGELOG.md](CHANGELOG.md).

To release:
1. Move the entries under **Unreleased** in the changelog into a new version section.
2. In `project.yml`, set `MARKETING_VERSION` to that version and increase `CURRENT_PROJECT_VERSION` (the build number) by one.
3. Merge, then tag the merge commit `vX.Y.Z` and publish a GitHub release with the changelog section.

The library screen shows the running version, for example "Lectern 0.2.0 (2)".

## License

Not chosen yet. Until a license is added, all rights are reserved.
