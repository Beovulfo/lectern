# Architecture

The app is a single SwiftUI target over a small, framework-free core package. Only Apple frameworks are used.

```
SwiftUI views  ──>  AudioPlayer (@Observable, @MainActor)  ──>  AVPlayer
     │                    │      ▲
     │                    │      └── NowPlayingController ──> MPRemoteCommandCenter / MPNowPlayingInfoCenter
     │                    └── PlayerCore (navigation, skip rules, chapter ordering, transcripts)
     └── SwiftData (PlaylistRecord)       FolderAccess ──> security-scoped bookmarks, iCloud prefetch
```

## Layers

| Layer | Where | Responsibility |
| --- | --- | --- |
| Core logic | `Packages/PlayerCore` | Pure Swift rules with unit tests: chapter ordering, next/previous/auto-advance, skip clamping, SRT/WebVTT parsing. No UIKit or AVFoundation, so it builds and tests fast. |
| Services | `App/Services` | `AudioPlayer` owns playback state; `NowPlayingController` mirrors it to the lock screen and routes remote commands back; `FolderAccess` reads folders in place. |
| Models | `App/Models` | `PlaylistRecord` (SwiftData): folder bookmark, current chapter, position, finished chapters. |
| Features | `App/Features` | SwiftUI screens. Views read `AudioPlayer` from the environment and save progress to the model. |

## Key decisions

- **One `AudioPlayer` for the whole app.** The UI, the lock screen and headphone buttons all talk to the same object, so state never diverges.
- **Folders are read in place** through security-scoped bookmarks rather than copied, so edits in iCloud Drive show up and storage is not doubled. The next chapter is pre-downloaded from iCloud while the current one plays.
- **`AVPlayer` with one item at a time** rather than `AVQueuePlayer`: simpler to keep in sync with the chapter navigator. Gapless playback between chapters is not needed for spoken audio.
- **Audio session `.playback` / `.spokenAudio` / `.longFormAudio`**, so playback continues in the background and the system treats the app like a podcast player.
- **Voice notes live in the playlist folder**, not in the app: each episode gets an `Episode.notes.md` (readable Markdown, one section per note, details in an HTML comment) and recordings go to `Lectern Notes/`. Notes are only appended, so earlier sessions are never overwritten, and they sync with the folder through iCloud Drive. Transcription uses Apple's on-device `SpeechAnalyzer`.
- **XcodeGen** generates the Xcode project from `project.yml`, keeping the repository free of project-file churn.
- **Swift 6 language mode** with strict concurrency; UI-facing types are `@MainActor`.
