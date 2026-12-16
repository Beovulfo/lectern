<p align="center"><img src="Design/logo.svg" width="112" alt="Lectern logo"></p>

<h1 align="center">Lectern</h1>

<p align="center"><strong>A lightweight, ad-free player for your study podcasts. Simple and powerful, and designed for the episodes you generate with AI: ask questions with your own voice and send them straight back to your AI.</strong></p>

<p align="center">
  <img alt="iOS 26+" src="https://img.shields.io/badge/iOS-26%2B-0B4FB8?logo=apple&logoColor=white">
  <a href="https://github.com/Beovulfo/lectern/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/Beovulfo/lectern?label=release&color=FCDD09&labelColor=05070D"></a>
  <img alt="No ads, no tracking" src="https://img.shields.io/badge/privacy-no%20ads%20%C2%B7%20no%20tracking-2EA44F">
</p>

<p align="center">
  <!-- App Store link: replace with the real badge and URL once Lectern is published. -->
  <em>Coming soon to the App Store</em>
</p>

<p align="center"><img src="docs/screenshots/player.gif" width="260" alt="Lectern playing a study episode, with the transcript following the voice in its own card"></p>

<p align="center">
  <img src="docs/screenshots/player.png" width="190" alt="The player: chapter and playlist at the top, sound waves that follow the voice, skip controls and the study dock">
  <img src="docs/screenshots/transcript.png" width="190" alt="The player with the transcript card, the line being spoken marked in yellow">
  <img src="docs/screenshots/clip.png" width="190" alt="Sharing a 30-second clip with its transcript">
  <img src="docs/screenshots/playlist.png" width="190" alt="Editing a playlist, with Keep downloaded turned on">
</p>

<p align="center">
  <img src="docs/screenshots/chapters.png" width="190" alt="Chapters with check marks, progress rings, a flagged chapter and Play what's left">
  <img src="docs/screenshots/share.png" width="190" alt="Recording a voice note, with Save and share">
</p>
<p align="center"><em>Track what you've heard, flag what to revisit, and send a voice note with its context to a friend or an AI assistant.</em></p>

## Why Lectern

I study by listening. I turn articles, papers and course notes into short podcast episodes with my AI provider, and listen to them on my phone while I walk or drive.

What I couldn't find was a simple player for that. I wanted folders that play as a series, a quick way to jump back, notes and bookmarks while listening, and the option to share a clip with a friend. Every app I tried was paid, wanted a subscription, or showed ads. So I built my own and made it free.

Lectern turns a folder on your iPhone or in iCloud Drive into a playlist, with each audio file as a chapter. It remembers where you stopped and keeps going. It has no ads, no accounts and no tracking, and your files stay where they are. The free app covers the whole use case I built it for. A few optional extras can be unlocked once if you'd like to support the project. I hope it helps you study too.

[Meet the creator →](https://lessdatamorestories.com/about)

## Make your own study podcasts with AI

This is how I make my episodes. Any AI tool that can turn sources into audio works, such as NotebookLM's Audio Overviews. ChatGPT or Claude can help you shape the material and the prompt, and answer the voice questions you send back from Lectern. Give it your material and a prompt like this one:

> Digest everything at [your link, or the attached files] and turn it into a short podcast series for me to study. Split it into small chapters of 5 to 10 minutes, one topic each, in order. Keep it concise and engaging, as a conversation I can follow while walking or driving. Start each chapter with what it covers and end with a quick recap. Deliver everything as one zip file: each chapter as an audio file numbered in order (`01 Basics.m4a`, `02 …`), with a timed transcript next to it as a `.vtt` file with the same name (`01 Basics.vtt`).

Then unzip it into a folder in Files or iCloud Drive and add the folder in Lectern. Lectern shows those transcripts in the player and uses them instead of transcribing the episodes itself. If your tool can't make a zip, save the episodes and transcripts into one folder with the same names.

### Audio Overviews from Gemini Notebook (NotebookLM)

A notebook link can't be added in Lectern: notebooks are private and need your Google sign-in, so there is no feed to download from. Download the audio instead, and it's just another file:

1. In the notebook, open the Audio Overview and choose **⋮** › **Download**.
2. Save it into a folder in Files or iCloud Drive, numbered in order (`01 Basics.m4a`, `02 …`), and add that folder in Lectern. For a single episode, use **Open in Lectern** from the share sheet.

Each new overview you save into the same folder shows up as the next chapter.

## Learn from existing podcasts

Lectern also works with the podcasts already out there, so you can import your favourite shows and study them like your own episodes.

1. **Find the show.** Tap **+**, choose **Podcast or link**, and type its name or paste its Apple Podcasts link, website or RSS feed. You don't need to know what a feed is: Lectern finds it. A link pasted in the library's search opens it too.
2. **Pick episodes.** The newest 10 come first, with **Show more** and a search across every episode, so even shows with thousands of episodes stay quick. The download bar shows the size before you start.
3. **Listen and study.** The episodes download into a playlist, with the show's transcripts and cover when it publishes them, ready for notes, bookmarks and **Play what's left**.

To keep a few shows together, add one to an existing playlist with **Add from a podcast or link** in its Edit screen, or combine playlists: drag one onto another in the library, or choose **Combine playlists** in the **+** menu and tick them. Each show plays as its own section, and your progress comes along. No files are moved, and **Split** undoes it. Later, **Check for new episodes** fetches what came out since your last download, only when you tap it. **Remove listened episodes** frees the space again, and only touches files Lectern downloaded.

Lecture series, language courses and free LibriVox audiobooks work well this way.

<p align="center">
  <img src="docs/screenshots/podcast-search.png" width="190" alt="Searching podcasts by name in Add a podcast">
  <img src="docs/screenshots/podcast-episodes.png" width="190" alt="Picking episodes to download into a playlist">
  <img src="docs/screenshots/podcast-show-more.png" width="190" alt="The newest episodes first, with Show more and Show all">
  <img src="docs/screenshots/combine.png" width="190" alt="Combining two playlists, each kept as a section">
</p>

## Features

**Listening**
- Folders become playlists, subfolders become sections, and files play in natural order (2 before 10).
- Skip 15 s or 30 s, change speed from 0.75× to 2×, set a sleep timer, and use AirPlay.
- Lectern picks up where you left off, also after a call or when headphones come out.
- Lock screen, Control Center, headphone and CarPlay controls, with previous and next chapter in the car.
- **Keep downloaded** keeps a whole playlist on the iPhone, so iCloud Drive episodes play without a connection.
- A clear player: what's playing at the top, with a strip showing where the chapter sits in the playlist, then the transcript (or sound waves that follow the voice) in its own card, then the controls. Its colours follow the theme you pick. The waves stop drawing when the screen is locked to save battery.
- The study actions sit in one dock at the bottom: Chapters, Bookmark, a large record button for voice notes, Clip and Notes.
- Chapters stored inside M4B/M4A files show up as jump points.

**Studying**
- Chapters you have listened to get a check mark, started ones a progress ring. Mark or unmark them by hand, flag the ones to hear again, and **Play what's left** before an exam or interview.
- Preview a playlist's chapters from the library to see what is done and what is missing.
- Voice notes: tap the microphone, speak, and the note is transcribed on the iPhone and saved next to the episode. **Save and share** sends the recording with the moment's context to Claude, ChatGPT or any app.
- Bookmarks in one tap, from the app, Siri, Shortcuts or the Action button.
- Transcripts: add a `.vtt` or `.srt` file next to an episode, or let the iPhone make one, privately and offline after a one-time download of Apple's speech model: episodes under 20 minutes are transcribed on their own while they play, longer ones with **Transcribe this episode**. Episodes are transcribed in English unless you pick another language under **Transcripts** in Appearance, and **Transcribe Again** (touch and hold the transcript) redoes one. The player then shows the whole transcript following the voice, like a page: scroll back to reread, tap **Now** to return, or tap any line to play from it.
- Share a clip of a moment with its transcript and a note, or share all your notes as one file, ready for an AI chat.

**Your library**
- **Add a podcast**: search by name, or paste a link from Apple Podcasts, the show's website, its RSS feed or an MP3. Pick the episodes you want and they download into a playlist, on the iPhone or in a folder you choose, with the show's transcripts when it publishes them. Pasting a podcast link in the library's search opens it straight away. Lectern doesn't check for new episodes in the background, so it stays light: come back and pick more whenever you like.
- **Combine playlists**: drag one onto another, or select a few, and they play as one playlist with a section each. Your files stay where they are, and **Split** undoes it.
- Edit any playlist: add files, reorder, rename or hide chapters, and keep it downloaded.
- Search across playlists and episodes.
- Listening stats, themes and alternate app icons.

Playback, notes and bookmarks are free for everyone, always.

## Privacy

- No account and no sign-in.
- No ads, no analytics and no tracking.
- Your audio, notes and transcripts stay in your own folders, on the iPhone or in your iCloud Drive. Transcription runs on the iPhone.
- Lectern goes online only when you add a podcast: your search goes to Apple's public podcast directory, and the episodes come from the podcast's own servers, like in any podcast app. Nothing runs in the background, and there is no account or tracking.
- Nothing else leaves the phone unless you share it yourself.

## FAQ

**Is there a free podcast player for AI-generated study podcasts?**
Yes, Lectern. Playback, notes, bookmarks and transcripts are free, with no ads and no subscription.

**How do I play Gemini Notebook (NotebookLM) Audio Overviews on my iPhone?**
Download each overview from the notebook (**⋮** › **Download**), save them into one folder in Files or iCloud Drive, numbered in order, and add that folder in Lectern. It plays them as a series and remembers where you stopped. Pasting the notebook's link doesn't work, because notebooks are private to your Google account.

**Can I add a podcast without knowing its RSS feed?**
Yes. Tap **+** and **Podcast or link**, then type the show's name, or paste its Apple Podcasts link or website. Lectern finds the feed, lists the episodes, and downloads the ones you tick. Spotify, YouTube and Audible keep their episodes inside their own apps, so those links can't be added; most shows there also have a public feed you can find by name.

**Does it work offline?**
Yes. Files on the iPhone always play offline, and **Keep downloaded** keeps an iCloud Drive playlist on the phone too.

**Can I see a transcript while I listen?**
Yes. Put a `.vtt` or `.srt` file next to an episode, or let Lectern transcribe it on the iPhone. Short episodes are transcribed on their own while they play. The transcript follows the voice in the player, and tapping a line plays from it.

**Can I ask an AI about what I just heard?**
Yes. Record a voice note and tap **Save and share**: the recording goes to ChatGPT, Claude or any app, with the episode, the moment and what was being said.

## Adding your audio

1. Tap **+** and choose a folder in Files (On My iPhone or iCloud Drive), or a single audio file. To download a podcast instead, choose **Podcast or link**.
2. Optionally, add these files to the folder:

| File | What it does |
| --- | --- |
| `Episode.vtt` or `Episode.srt` | Timed transcript, shown in the player and added to shared clips |
| `Episode.notes.md` | Your voice notes and bookmarks, written by Lectern |
| `cover.jpg` or `cover.png` | Artwork for the lock screen, one per folder |

Supported audio: mp3, m4a, m4b, aac, wav, aiff, caf, flac, alac, amr, ac3, and the audio in mp4 and mov files.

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
