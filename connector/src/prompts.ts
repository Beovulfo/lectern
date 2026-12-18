import type { McpServer } from "@modelcontextprotocol/sdk/server/mcp.js";
import { z } from "zod";

/**
 * Lesson 5: MCP prompts. A prompt is a ready-made request the person picks from a menu in their AI
 * app (in Claude: the + button, then Lectern). Instead of copying a prompt from the README, they
 * pick "Create podcast from…" and give a source.
 *
 * Not every app shows MCP prompts (ChatGPT doesn't), so the same text is also a read-only tool,
 * create_podcast_from_recipe, that the AI can fetch when the person asks for a study podcast.
 */

/** Spoken length of one episode. Toni's rule: short episodes, one part of the material each, about 5 minutes. */
export const EPISODE_MINUTES = { target: 5, min: 4, max: 6 } as const;

export function createPodcastFromPrompt(source: string, language?: string): string {
  const lang = language ? ` Write and speak it in ${language}.` : " Use the language of the source.";
  const { target, min, max } = EPISODE_MINUTES;
  // Grew from the README's study-podcast prompt (proven in Claude). Every rule here is checked by
  // Evals/create-podcast: code checks for files, lengths and timings, a judge for the tone.
  return `Create a study podcast series from ${source}, for me to learn it by listening.${lang}

**Episodes**
- One part of the material per episode, in a good learning order. Each episode about ${target} minutes (${min} to ${max} minutes, about 650 to 850 spoken words). Prefer more short episodes over fewer long ones.
- Make them one at a time: write the episode, make its audio, its transcript and its chapters, check them, then start the next.

**How it sounds**
- A natural, warm conversation that is easy to follow while walking or driving: short sentences, everyday words, one idea at a time. Explain each term the first time it comes up.
- Make it appealing: open with a hook (a question, a surprising fact or a concrete situation), use concrete examples and analogies, and say why each idea matters.
- Start each episode by saying in one or two sentences what it covers. End with a short recap of the key points and, except in the last episode, one line on what comes next.
- It must sound like people talking, not reading: never read out lists, links, headings or references, no "in this section", no filler, no repeating yourself. Stay true to the source and don't invent facts.

**Files: every episode needs all three, named alike**
- \`01 Short title.m4a\` (or .mp3): the audio.
- \`01 Short title.vtt\`: a WebVTT transcript of exactly what is said, one or two sentences per cue, with times that match the audio from start to end.
- \`01 Short title.chapters.vtt\`: the episode's chapters as WebVTT: 3 to 6 chapters, one cue each, the first at 00:00.000, each with a short title (2 to 6 words) and the time the chapter starts in the audio.
- Number the episodes 01, 02, … in order. Add one square cover for the series, \`cover.png\` (1024 × 1024): simple, bold, readable as a small icon, no small text.

**Before you deliver**, check every episode: the audio plays and lasts ${min} to ${max} minutes, the transcript and chapter times fall inside the audio, and none of the three files is missing. Fix anything that fails.

Then give me everything as one zip file to download, with one folder named after the series. I'll unzip it and add the folder in Lectern.`;
}

const source = z.string().min(1).describe("What to learn from: a web link, an attached PDF or file, or a topic.");
const language = z.string().optional().describe('Language for the episodes, such as "Spanish". Default: the source\'s.');

/** Lesson 5b: a second prompt that only uses the read tools. Episode level, like every study request. */
export function studyRecapPrompt(episode?: string): string {
  const which = episode
    ? `the Lectern episode "${episode}" (find it with search_episodes)`
    : "the Lectern episode I listened to most recently that has notes or bookmarks (use list_playlists and list_episodes; ask me if it isn't clear)";
  return `Give me a study recap of ${which}.

1. Call get_notes for it, then get_transcript.
2. For each note, answer and bookmark, in time order: read the transcript around that moment and say in one or two sentences what caught my interest there and the key idea. Use the episode's words, don't invent facts.
3. If a note asks for something (quiz me, explain, more examples, remind me), do it right there.
4. End with the 3 ideas most worth reviewing and one question to test myself on each.

Keep it short and plain, with times as [m:ss] so I can jump back in Lectern.`;
}

/** The in-app exports, from the chat: the prompt is the app's own, fetched with the episode. */
export function sessionPrompt(tool: "evaluate_recall_answers" | "act_on_lectern_notes", episode?: string): string {
  const what = tool === "evaluate_recall_answers" ? "my Recall answers" : "my Lectern notes";
  const flag = tool === "evaluate_recall_answers" ? "has_recall_answers" : "has_lectern_notes";
  const which = episode
    ? `the Lectern episode "${episode}" (find it with search_episodes)`
    : `my most recent Lectern episode with ${what} (list_episodes shows ${flag}; ask me if it isn't clear)`;
  return `Work on ${what} for ${which}. Call ${tool} for it and do exactly what it says, one chapter at a time.`;
}

/** Learn from any episode without listening: key points and a short study guide, one episode at a time. */
export function keyPointsPrompt(what: string): string {
  return `Make me key points and a short study guide for ${what} in Lectern, so I can learn it without listening.

1. Find it with search_episodes (or list_playlists and list_episodes for a whole playlist). Work one episode at a time, in playing order; never merge episodes into one summary.
2. For each episode, read the whole transcript with get_transcript, following next_from_seconds until the end. If it isn't transcribed yet, tell me to open Lectern and tap Transcribe Now, and go on with the others.
3. For each episode give: its title; the 5 to 8 key points, each one sentence, with its time as [m:ss] so I can jump there in Lectern; the terms it uses, each explained in one line; and 3 questions to test myself, with short answers below a "Answers" line.

Stay true to the transcript and don't invent facts. If the episode has no chapters yet, offer to save them with update_chapters.`;
}

/** Chapters (a "topic map") for an episode or each episode of a playlist, saved in Lectern (Episode.chapters.vtt). */
export function chaptersPrompt(what: string): string {
  return `Make chapters in Lectern for ${what}, and save them.

Chapters are the sections of an episode, each with its start time (some people call them topics or a topic map): Lectern shows them on the scrub bar, so I can jump to each one.

1. Find it with search_episodes (or list_playlists and list_episodes for a whole playlist). Work one episode at a time, in playing order.
2. For each episode, read the whole transcript with get_transcript, following next_from_seconds until the end. If it isn't transcribed yet, tell me to open Lectern and tap Transcribe Now, and go on with the others.
3. Split it into 4 to 12 chapters, each starting where the speaker moves on to something new. The first starts at 0. Titles are 2 to 6 words, in the transcript's language.
4. Call get_chapters for its version, then save the chapters with update_chapters. Never only show chapters without saving them.
5. At the end, list what you saved: each episode with its chapters and times. Tell me they appear in Lectern the next time I open it or pull down on the library.`;
}

export function registerPrompts(server: McpServer): void {
  server.registerPrompt(
    "make_chapters",
    {
      title: "Make chapters",
      description: "Reads an episode's transcript and saves its chapters (a topic map) in Lectern, so you can jump to each one on the scrub bar. One episode or each episode of a playlist.",
      argsSchema: { what: z.string().min(1).describe('An episode or a playlist, such as "episode 3" or "my Codex playlist".') },
    },
    ({ what }) => ({ messages: [{ role: "user", content: { type: "text", text: chaptersPrompt(what) } }] }),
  );

  server.registerPrompt(
    "key_points",
    {
      title: "Key points and study guide",
      description: "Learn any episode without listening: its key points with times, the terms it uses and test questions. One episode or each episode of a playlist, including podcasts you added.",
      argsSchema: { what: z.string().min(1).describe('An episode or a playlist, such as "episode 3" or "my History podcast".') },
    },
    ({ what }) => ({ messages: [{ role: "user", content: { type: "text", text: keyPointsPrompt(what) } }] }),
  );

  server.registerPrompt(
    "evaluate_recall",
    {
      title: "Evaluate my Recall answers",
      description: "The same as Evaluate My Answers with AI in Lectern: grades what you said after each chapter against the episode.",
      argsSchema: { episode: z.string().optional().describe("Episode title or words from it. Default: your latest one.") },
    },
    ({ episode }) => ({
      messages: [{ role: "user", content: { type: "text", text: sessionPrompt("evaluate_recall_answers", episode) } }],
    }),
  );

  server.registerPrompt(
    "lectern_notes",
    {
      title: "Act on my Lectern notes",
      description: "The same as Send My Notes to AI in Lectern: does what you asked in your notes (quiz, rehearse, explain, remind), chapter by chapter.",
      argsSchema: { episode: z.string().optional().describe("Episode title or words from it. Default: your latest one.") },
    },
    ({ episode }) => ({
      messages: [{ role: "user", content: { type: "text", text: sessionPrompt("act_on_lectern_notes", episode) } }],
    }),
  );

  server.registerPrompt(
    "study_recap",
    {
      title: "Study recap",
      description: "Sums up what caught your interest in an episode: your notes, answers and bookmarks, each with the transcript around it.",
      argsSchema: { episode: z.string().optional().describe("Episode title or words from it. Default: your latest episode with notes.") },
    },
    ({ episode }) => ({ messages: [{ role: "user", content: { type: "text", text: studyRecapPrompt(episode) } }] }),
  );

  server.registerPrompt(
    "create_podcast_from",
    {
      title: "Create podcast from…",
      description: "Turns a link, a PDF or any source into a study podcast series for Lectern, with transcripts, chapters and a cover.",
      argsSchema: { source, language },
    },
    ({ source, language }) => ({
      messages: [{ role: "user", content: { type: "text", text: createPodcastFromPrompt(source, language) } }],
    }),
  );

  server.registerTool(
    "create_podcast_from_recipe",
    {
      title: "How to make a study podcast for Lectern",
      description:
        "Use this when the user asks to make a study podcast, course or episodes for Lectern from a link, PDF or topic. " +
        "Returns the exact instructions and file layout Lectern expects (audio, .vtt transcripts, .chapters.vtt chapters, cover.png). Follow them.",
      inputSchema: { source, language },
      annotations: { readOnlyHint: true, destructiveHint: false, openWorldHint: false },
    },
    async ({ source, language }) => ({ content: [{ type: "text", text: createPodcastFromPrompt(source, language) }] }),
  );
}
