<p align="center"><img src="Design/logo.svg" width="112" alt="Lectern logo"></p>

<h1 align="center">Lectern</h1>

<h3 align="center">Your walk is now a lecture hall.</h3>

<p align="center">A lightweight, ad-free iPhone player for study podcasts,<br>including the ones you make with AI.</p>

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

---

## Think about your day.

The walk to work. The drive home. The queue at the shop. The run on Sunday morning.

That's hours every week. Hours your eyes are busy, but your mind is free.

**Lectern turns that time into learning.**

Take the paper you never got to. The course you keep postponing. The book everyone talks about. Turn it into a short podcast series with AI. Put it on your phone. Press play.

By the time you get home, you've learned something.

## It starts with a folder.

Drop your episodes into a folder on your iPhone or in iCloud Drive. Lectern turns it into a playlist. Every file is a chapter. Subfolders become sections. Everything plays in the right order, 2 before 10.

It remembers where you stopped. It keeps going when a chapter ends. It picks up again after a call, or when your headphones come out.

You don't manage it. You just listen.

## Missed that? Go back.

Skip back **15 seconds**. Skip ahead **30**. From the lock screen, your headphones or the car.

Change the speed from 0.75× to 2×. Set a sleep timer. Send it to a speaker with AirPlay.

The controls you reach for, exactly where your thumb expects them.

<p align="center">
  <img src="docs/screenshots/player.png" width="220" alt="The player: chapter and playlist at the top, sound waves that follow the voice, skip controls and the study dock">
  <img src="docs/screenshots/transcript.png" width="220" alt="The player with the transcript card, the line being spoken marked in yellow">
</p>

## Words that follow the voice.

Every episode can have a transcript. And it moves with the voice, line by line, like a page that reads along with you.

Scroll back to reread a sentence. Tap **Now** to catch up. Tap any line, and Lectern plays from there.

No transcript? Your iPhone writes one. Privately. Offline. Short episodes are transcribed on their own while they play.

## Learning is not just listening.

You hear something that matters. You want to keep it. So Lectern gives you a dock with everything you need, one tap away.

- **Voice notes.** Tap the big microphone and say what you're thinking. It's transcribed on your iPhone and saved right next to the episode.
- **Bookmarks.** One tap. Or ask Siri. Or press the Action button.
- **Clips.** Share 30 seconds of a moment, with its transcript and your note, to a friend or a study group.
- **Ask your AI.** **Save and share** sends your question, with the episode and what was being said, straight to ChatGPT, Claude or any app. Listen, wonder, ask, and keep walking.

<p align="center">
  <img src="docs/screenshots/share.png" width="190" alt="Recording a voice note, with Save and share">
  <img src="docs/screenshots/clip.png" width="190" alt="Sharing a 30-second clip with its transcript">
  <img src="docs/screenshots/chapters.png" width="190" alt="Chapters with check marks, progress rings, a flagged chapter and Play what's left">
</p>

## Know what you know.

Finished a chapter? It gets a check mark. Halfway through? A progress ring shows how far.

Flag the parts you want to hear again. Then, the night before the exam or the interview, tap **Play what's left**. Lectern plays only what you haven't heard. Or only what you flagged.

Preview any playlist from the library and see at a glance what's done and what's missing.

## Any podcast. Your classroom.

Lectern doesn't stop at your own files. Search any public podcast by name, or paste a link. Pick the episodes. They download into a playlist, with transcripts and cover art when the show publishes them.

Lecture series. Language courses. Free audiobooks. All of it, ready for notes, bookmarks and **Play what's left**.

Want a few shows together? **Combine playlists.** Drag one onto another, and they play as one, each in its own section. Change your mind? **Split.**

<p align="center">
  <img src="docs/screenshots/podcast-search.png" width="190" alt="Searching podcasts by name in Add a podcast">
  <img src="docs/screenshots/podcast-episodes.png" width="190" alt="Picking episodes to download into a playlist">
  <img src="docs/screenshots/combine.png" width="190" alt="Combining two playlists, each kept as a section">
  <img src="docs/screenshots/playlist.png" width="190" alt="Editing a playlist, with Keep downloaded turned on">
</p>

## Light. Quiet. Yours.

**No ads.** Not one. Not ever.

**No account.** Open it and listen.

**No tracking.** Your audio, notes and transcripts stay in your own folders, on your iPhone or in your iCloud Drive. Lectern goes online only when you add a podcast. Nothing runs in the background. Nothing leaves your phone unless you share it.

**Tiny.** A few megabytes, with no third-party code inside.

**Offline.** **Keep downloaded** keeps a whole playlist on your iPhone, so it plays on the plane, in the metro, anywhere.

## Why Lectern exists.

I study by listening. I turn articles, papers and course notes into short podcast episodes with AI, and I listen while I walk or drive.

I couldn't find a simple player for that. One that plays a folder as a series. That lets me jump back, take notes and share a moment. Every app I tried wanted a subscription or showed me ads.

So I built my own. I hope it changes the way you learn, the way it changed mine.

[Meet the creator →](https://lessdatamorestories.com/about)

---

# The details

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

1. **Find the show.** Tap **+**, choose **Podcast or link**, and type its name or paste its Apple Podcasts link, website or RSS feed. You don't need to know what a feed is: Lectern finds it. A link pasted in the library's search opens it too.
2. **Pick episodes.** The newest 10 come first, with **Show more** and a search across every episode, so even shows with thousands of episodes stay quick. The download bar shows the size before you start.
3. **Listen and study.** The episodes download into a playlist, on the iPhone or in a folder you choose.

To add a show to an existing playlist, use **Add from a podcast or link** in its Edit screen, or choose **Combine playlists** in the **+** menu. Your progress comes along and no files are moved. **Check for new episodes** fetches what came out since your last download, only when you tap it. **Remove listened episodes** frees the space again, and only touches files Lectern downloaded.

<p align="center"><img src="docs/screenshots/podcast-show-more.png" width="190" alt="The newest episodes first, with Show more and Show all"></p>

## Everything else

- Lock screen, Control Center, headphone and CarPlay controls, with previous and next chapter in the car.
- Chapters stored inside M4B/M4A files show up as jump points.
- Edit any playlist: add files, reorder, rename or hide chapters.
- Search across playlists and episodes.
- Episodes are transcribed in English unless you pick another language under **Transcripts** in Appearance. Touch and hold the transcript for **Transcribe Again**.
- Share all your notes for an episode as one file, ready for an AI chat.
- Listening stats, themes that colour the whole player, and alternate app icons.
- The sound waves stop drawing when the screen is locked, to save battery.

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
