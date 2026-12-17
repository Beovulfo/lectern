import { MemoryLibrary, type Episode, type Playlist, type TranscriptCue } from "./library";

/**
 * A made-up library for learning and tests. It mirrors the acceptance test: find
 * "4c – Coding agent the details we skipped" in "4 – Putting it together the coding agent",
 * read its transcript, and write chapters for it.
 */

const coding: Playlist = { id: "pl_coding_agent", name: "4 – Putting it together the coding agent" };
const spanish: Playlist = { id: "pl_spanish_b2", name: "Spanish B2 – Listening" };

/** Builds cues from [minute:second, text] pairs; each cue ends where the next begins. */
function cues(lines: [string, string][], duration: number): TranscriptCue[] {
  const toSeconds = (clock: string) => {
    const [m, s] = clock.split(":").map(Number);
    return (m ?? 0) * 60 + (s ?? 0);
  };
  return lines.map(([clock, text], i) => ({
    start: toSeconds(clock),
    end: i + 1 < lines.length ? toSeconds(lines[i + 1]![0]) : duration,
    text,
  }));
}

const detailsWeSkipped: Episode = {
  id: `${coding.id}:4c - Coding agent the details we skipped.mp3`,
  playlistId: coding.id,
  title: "4c – Coding agent the details we skipped",
  section: "",
  duration: 1092, // 18:12
  chapters: [],
  chaptersVersion: 0,
  transcript: cues(
    [
      ["0:00", "Welcome back. In the last two episodes we built a coding agent end to end, and we skipped a few details on purpose. Today we go back for them."],
      ["0:41", "First, the loop itself. The agent reads the task, picks a tool, looks at the result, and decides again. Nothing more magical than that."],
      ["1:58", "The part we glossed over is when to stop. A good agent stops when the tests pass, when it has asked a question, or when it runs out of budget."],
      ["3:20", "Let's talk about context. Every file the agent reads costs tokens, so it should search first and open only what it needs."],
      ["4:47", "A trick that helps a lot: keep a short scratchpad of what you learned, so the agent doesn't re-read the same file five times."],
      ["6:05", "Now tools. Each tool needs a clear name, a one-line purpose and strict inputs. Vague tools make the model guess."],
      ["7:32", "Errors are part of the design. When a tool fails, return a message the model can act on, not a stack trace."],
      ["8:50", "Safety next. Anything that writes files or runs commands should be visible to the person and easy to undo."],
      ["10:14", "We sandbox the agent in a throwaway workspace, and we review the diff before anything is merged."],
      ["11:39", "Testing the agent is different from testing normal code. You keep a set of real tasks and check how often it gets them right."],
      ["13:02", "Track three numbers: did it finish, did the tests pass, and how much did it cost."],
      ["14:25", "Finally, the human in the loop. The best results come when the agent proposes and the person decides."],
      ["15:51", "To recap: a simple loop, careful context, honest tools, safety rails, real evaluations and a person in charge."],
      ["17:20", "Next time we turn all of this into a small project you can run yourself. Thanks for listening."],
    ],
    1092,
  ),
  notes: [
    { at: 130, kind: "note", text: "Stop conditions: tests pass, asked a question, out of budget. Quiz me on this later." },
    { at: 1045, kind: "bookmark", text: "" },
    { at: 600, kind: "answer", prompt: "Anything to note, ask or review later?", text: "Why a throwaway workspace and not just git? Give me an example." },
  ],
  // Shortened: the app builds this with the same prompt as its "Send to AI" (QuizReport.swift).
  notesSession:
    "You are helping me study. Below is the transcript of an episode I listened to, with my notes in place. " +
    "Act on every request in my notes, topic by topic.\n\n## My study session\n\n### Episode: 4c – Coding agent the details we skipped\n\n" +
    "[2:10] Learner's note: Stop conditions: tests pass, asked a question, out of budget. Quiz me on this later.\n",
};

const episodes: Episode[] = [
  {
    id: `${coding.id}:4a - The agent loop.mp3`,
    playlistId: coding.id,
    title: "4a – The agent loop",
    section: "",
    duration: 845,
    chapters: [
      { start: 0, title: "What an agent is" },
      { start: 312, title: "The read, act, observe loop" },
      { start: 640, title: "When to stop" },
    ],
    chaptersVersion: 1,
    transcript: [],
  },
  {
    id: `${coding.id}:4b - Giving the agent tools.mp3`,
    playlistId: coding.id,
    title: "4b – Giving the agent tools",
    section: "",
    duration: 977,
    chapters: [],
    chaptersVersion: 0,
    transcript: [],
  },
  detailsWeSkipped,
  {
    id: `${spanish.id}:Semana 1/01 En el mercado.m4a`,
    playlistId: spanish.id,
    title: "01 En el mercado",
    section: "Semana 1",
    duration: 402,
    chapters: [],
    chaptersVersion: 0,
    transcript: [],
  },
];

/** A fresh copy each time, so one test's changes never leak into another. */
export function sampleLibrary(): MemoryLibrary {
  return new MemoryLibrary(
    [coding, spanish],
    structuredClone(episodes),
  );
}
