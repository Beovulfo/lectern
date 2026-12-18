# Quick start

From install to your first lesson in five minutes.

**Lectern isn't a player. It's how you learn with your AI, by voice.** You listen to an episode. You speak through the mic. Your AI quizzes you, rehearses with you, explains again, or just keeps your notes. No typing and no prompt to write.

Most of it explains itself. One thing doesn't, and it's the whole point:

> **The one thing to know: every note is a message to your AI.**
> When you speak a note, talk as if your AI were already listening: *"quiz me on this"*, *"I don't get it, explain it with an example"*, *"rehearse this with me for Friday's interview"*. It isn't listening yet. It gets your notes when you send them, and then everything you asked for happens.

Steps 4 and 5 show how.

## 1. Install the beta

You need an iPhone on iOS 26 or later.

1. Install **[TestFlight](https://apps.apple.com/app/testflight/id899247664)** from the App Store.
2. On your iPhone, open **[testflight.apple.com/join/MbDAnbtj](https://testflight.apple.com/join/MbDAnbtj)**, tap **Accept**, then **Install**.

## 2. Add something to listen to

Tap **+** in the library.

<table>
<tr>
<td width="210" align="center"><img src="screenshots/add-folders.png" width="190" alt="Adding a Courses folder: one playlist per subfolder"></td>
<td>

### Folders or files

Pick a folder in Files or iCloud Drive. It becomes a playlist, every file an episode, in order. Got a Gemini Notebook (NotebookLM) Audio Overview? Download it (**⋮** › **Download**) into a folder first.

</td>
</tr>
<tr>
<td width="210" align="center"><img src="screenshots/podcast-search.png" width="190" alt="Searching podcasts by name"></td>
<td>

### Podcast or link

Type a show's name or paste its link, and tick a few episodes.

</td>
</tr>
</table>

No episodes yet? **[Make your own with one prompt →](study-guide.md#2-ask-your-ai-for-a-podcast)**

## 3. Press play

<table>
<tr>
<td width="210" align="center"><img src="screenshots/transcript.png" width="190" alt="The player with the transcript following the voice"></td>
<td>

### Just listen.

Lectern remembers where you stopped. Skip back 15, ahead 30, from the lock screen, your AirPods or the car. The transcript follows the voice: tap a line to play from it.

</td>
</tr>
</table>

## 4. Talk to your AI

<table>
<tr>
<td width="210" align="center"><img src="screenshots/share.png" width="190" alt="Recording a voice note, with Save and share"></td>
<td>

### The mic

The big one. Talk to your AI: a question, a doubt, a request. Tap **Save and share** to send it now, with what was being said, or just save it for later.

</td>
</tr>
<tr>
<td width="210" align="center"><img src="screenshots/clip.png" width="190" alt="Sharing a 30-second clip with its transcript"></td>
<td>

### Bookmark and clip

One tap marks the moment. **Clip** shares 30 seconds, with its transcript, to a friend or your AI.

</td>
</tr>
</table>

## 5. Let it pause. Then send.

This is where listening turns into learning.

<table>
<tr>
<td width="210" align="center"><img src="screenshots/pause-menu.png" width="190" alt="The sparkles menu by the speed: Off, Recall or Lectern mode, and Hands-free"></td>
<td>

### Tap the sparkles

Next to the speed, when an episode has topics. Pick a mode, and turn on **Hands-free** to keep your phone in your pocket: a chime, you speak, it moves on.

</td>
</tr>
<tr>
<td width="210" align="center"><img src="screenshots/lectern-mode.png" width="190" alt="Lectern mode: after a topic, Any notes?"></td>
<td>

### Lectern mode

After each topic: *"Any notes?"* Talk to your AI: *"quiz me hard on this"*, *"rehearse this for my interview"*, *"give me more examples"*.

</td>
</tr>
<tr>
<td width="210" align="center"><img src="screenshots/recall-turn.png" width="190" alt="Recall: the pause after a topic asks what you just learned"></td>
<td>

### Recall

After each topic: *"What did you just learn?"* Say it in your own words.

</td>
</tr>
<tr>
<td width="210" align="center"><img src="screenshots/send-to-ai.png" width="190" alt="After the last topic: Evaluate My Answers with AI"></td>
<td>

### Send

At the end, tap **Send My Notes to AI** or **Evaluate My Answers with AI** and pick ChatGPT, Claude, Gemini or any app. You write no prompt.

</td>
</tr>
</table>

<!-- shot (issue 100): the AI's reply after Send My Notes (quiz or rehearsal). -->
Your notes become your AI's to-do list:

- **Quiz me.** You get a quiz on that topic.
- **Rehearse.** You get a rehearsal, one question at a time.
- **Explain again.** You get new examples, a new angle.
- **Remind me.** You get a review list with real dates.
- **Your answers.** You get them graded against what you heard.

No topics yet? Touch and hold the transcript › **Make Chapters with Your AI**, and your AI makes them in a minute (or let the AI connector add them).

## 6. Or connect your AI

Skip the sending. With the **AI connector**, Claude or Codex can open the playlists you share whenever you ask: transcripts, notes, bookmarks, answers.

1. In the library, touch and hold a playlist, tap **Share with AI…**, then **Share All Playlists**. Note the 6-digit code.
2. In **Connect your AI**, select your app.
   - **Claude** — Open [Connectors](https://claude.ai/customize/connectors) › **+ Add › Add custom connector**. Name it Lectern, paste the address from the app and click **Connect**.
   - **Codex** — Run `codex mcp add lectern --url https://lectern-connector.lectern-connector.workers.dev/mcp` in your computer's terminal and open the sign-in link.
   - **ChatGPT web** — Follow the [custom MCP server steps](../README.md#the-ai-connector).
3. On the Lectern page, choose whether to allow edits, enter the code and click **Connect**. Use a new code for each app.
4. Start a new chat or Codex session and ask:
   - *"Make chapters for every episode in my playlist that doesn't have them."*
   - *"What did I bookmark in episode 3, and why does it matter?"*
   - *"Key points of every episode in my podcast playlist."* Learn a whole show without listening.
   - In Claude, you can also pick **Make chapters**, **Act on my Lectern notes**, **Evaluate my Recall answers**, **Key points and study guide**, **Study recap** or **Create podcast from…** from the **+** menu › Lectern.

With the connector you don't need to send anything after Lectern mode: your notes and answers are already there. **Act on my Lectern notes** and **Evaluate my Recall answers** do exactly what the Send and Evaluate buttons do, from the chat.

Later, touch and hold a playlist to switch **Share with AI** on or off for it alone. New chapters appear the next time you open Lectern. Audio never leaves your iPhone. [More about the connector](../README.md#the-ai-connector).

## Words in Lectern

A **playlist** holds **episodes**, and each episode is split into **chapters**: the sections on its scrub bar. Lectern often calls chapters **topics** (an episode's chapters are its topic map). They're saved next to the audio as `Episode.chapters.vtt`, the standard WebVTT chapters format.

## Go further

- **[What you can do with Lectern](use-cases/README.md):** each use case, step by step.
- **[How to study with Lectern](study-guide.md):** the full loop, from your sources to knowing it cold.
- **[Everything Lectern does](../README.md)**
- **Feedback:** in TestFlight, open Lectern and tap **Send Beta Feedback**, or take a screenshot in the app and share it.
