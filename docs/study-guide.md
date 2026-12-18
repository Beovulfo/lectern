# How to study with Lectern

From a pile of sources to knowing it cold. Seven steps, most of them while you walk.

Lectern isn't a player, and it doesn't try to be your AI. It's the loop around it. **The one habit that makes it work: every note you speak is a message to your AI.** Talk to it as if it were already listening; when you send your notes, it does what you asked.


```
your sources ──▶ your AI makes the podcast ──▶ Lectern: listen, pause, speak
      ▲                                                     │
      └──── your AI teaches what you missed ◀── ready prompt with your words
```

Your AI already knows everything. What it doesn't know is what *you* understood, what you got wrong, and where you're stuck. Lectern captures exactly that, while you listen, and hands it back ready to use. Every round, the AI works on your gaps, not on the whole subject again.

```
Playlist        one subject: a folder
└─ Episode      one audio file, 5 to 10 minutes
   └─ Topic     one idea in the episode
```

## 1. Gather your sources

Whatever you'd study from: links, PDFs, book chapters, papers, slides, your own notes. Public sources are fine. More isn't better: pick what you actually need to learn.

## 2. Ask your AI for a podcast

Give your sources to an AI that can make audio, such as NotebookLM's Audio Overviews. ChatGPT or Claude can help you shape the material and the prompt. Use this prompt:

> Digest everything at [your link, or the attached files] and turn it into a short podcast series for me to study. Make one episode per part of the material, about 5 minutes each, in order. Make it a natural, engaging conversation I can follow while walking or driving. Start each episode with what it covers and end with a quick recap. Deliver everything as one zip file: each episode as an audio file numbered in order (`01 Basics.m4a`, `02 …`), with a timed transcript next to it as a `.vtt` file with the same name (`01 Basics.vtt`). For each episode, also give its 3 to 6 chapters with their start times as a WebVTT file named like the audio with `.chapters.vtt` (`01 Basics.chapters.vtt`): one cue per chapter, with a short title.

One prompt, three things per episode: the **audio**, its **transcript**, and its **chapters**. You bring all three into Lectern together.

No transcript or chapters from your tool? Lectern transcribes on your iPhone. Then touch and hold the transcript › **Make Chapters with Your AI** gets them from your AI in a minute.

## 3. Make it a playlist

Unzip it into a folder in Files or iCloud Drive, and add the folder in Lectern. That's your playlist: one subject, its episodes in order.

## 4. Listen

<p align="center"><img src="screenshots/topic-map.png" width="190" alt="The scrub bar as a map of chapters, naming the chapter under your finger"></p>

The scrub bar is a map of the episode's chapters. Slide along it to see them, and let go on one to jump there. Listen anywhere: on a walk, in the car, at the gym.

## 5. Pause after each chapter

<p align="center">
  <img src="screenshots/pause-menu.png" width="190" alt="The sparkles menu by the speed: Off, Recall or Lectern mode, and Hands-free">
  <img src="screenshots/recall-turn.png" width="190" alt="Recall: the pause after a chapter asks what you just learned">
  <img src="screenshots/lectern-mode.png" width="190" alt="Lectern mode: the pause after a chapter asks for any notes">
</p>

Tap the **sparkles** next to the speed and choose:

Use it every time, or only when you want to check yourself.

- **Recall.** After each chapter, Lectern asks *"What did you just learn?"* and you explain it from memory, in your own words. That effort is what makes it stick.
- **Lectern mode.** After each chapter, Lectern asks *"Any notes?"*. Say a thought, a question, or a request for your AI: *"quiz me hard on this"*, *"add this to my rehearsal"*, *"I don't get it, give me more examples"*, *"remind me to review this on Friday"*, *"quiz me on this whole episode"*.

**Talk to your AI, not to a notepad.** It isn't listening yet, but it will read every word when you send your notes. So speak to it directly, as in a chat: ask, request, admit what you don't get. Whatever you ask for will happen.

Both modes are hands-free: keep your phone in your pocket (every voice command: [lectern-mode.md](lectern-mode.md)). After a short chime, the mic opens by itself. Stop talking for 3 seconds and it saves; say nothing for 5 seconds and it skips. Say *"save"* or *"done"* when you finish to save at once, *"try again"* to start your note over, *"skip"* or *"next"* to move on without a note, or just stay quiet. It works with the phone locked: press Play with the phone in your hand, and the mic stays on while you listen (iOS shows the orange dot). A press on your AirPods saves what you said.

## 6. Send it to your AI, or let it come to you

<p align="center"><img src="screenshots/send-to-ai.png" width="190" alt="After the last chapter: Evaluate My Answers with AI"></p>

**With the AI connector, skip this step.** Your notes and answers are already shared. Open Claude, pick **Act on my Lectern notes** or **Evaluate my Recall answers** from the **+** menu › Lectern, and it gets the same prompt and the same material as the buttons below. Set it up once: [The AI connector](../README.md#the-ai-connector).

**Without it,** at the end of the episode, or any time from the **sparkles** menu, tap **Evaluate My Answers with AI** or **Send My Notes to AI**, and choose ChatGPT, Claude, Gemini or any app.

Lectern sends your AI everything it needs, with clear instructions:

- **Your answers** are graded on what you covered, what you got right, and whether you explained why. Each key point from the episode is marked covered or missed.
- **Your notes** are acted on one by one: quizzes, rehearsals, more examples, and a "To review" list with real dates.
- **The episode itself** comes along: its chapters and transcript, so the AI works from what you heard and doesn't invent.

Each request stays within its chapter, or its episode when you say so. Never the whole playlist: each episode stands on its own.

You write no prompt: Lectern prepares it after your notes. Then ask your AI for anything else on top: a rehearsal, a harder quiz, a deeper explanation, a diagram or a visual of the topic you're stuck on. Answer its questions one at a time, typing or by voice.

## 7. Review and repeat

Put the "To review" dates in your calendar. When one comes up, open the playlist and replay the chapters you missed. **Flag** a chapter in **Episodes** to find it again. Then pause, explain, send again, and compare your scores with last time. Spaced out over days, that's how it stays.

Need more on a chapter? Ask your AI for a new episode about it, add it to the same folder, and go round the loop again.

---

Back to the [README](../README.md).
