import type { ChapterMarker } from "./library";

/**
 * Lectern's one internal chapter shape is `{ start, title }` (see library.ts). Everything an AI
 * sends is converted to it here, then checked, before anything is saved.
 */

export const MAX_CHAPTERS = 200;
export const MAX_TITLE = 120;

/** "01:02:03.500", "02:03.5", "2:03" or "75" (seconds) -> seconds. NaN when unreadable. */
export function parseTimestamp(text: string): number {
  const parts = text.trim().split(":");
  if (parts.length > 3 || parts.some((p) => !/^\d+(\.\d+)?$/.test(p))) return NaN;
  return parts.reduce((total, part) => total * 60 + Number(part), 0);
}

/** Reads WebVTT chapters: each cue's start time and its first text line become a chapter. */
export function fromWebVTT(text: string): ChapterMarker[] {
  const chapters: ChapterMarker[] = [];
  const lines = text.replace(/\r/g, "").split("\n");
  for (let i = 0; i < lines.length; i++) {
    const match = lines[i]!.match(/^\s*([\d:.]+)\s*-->\s*([\d:.]+)/);
    if (!match) continue;
    const title = (lines[i + 1] ?? "").trim();
    chapters.push({ start: parseTimestamp(match[1]!), title });
  }
  return chapters;
}

/** Reads Podcasting 2.0 JSON chapters (`{ version, chapters: [{ startTime, title }] }`). */
export function fromPodcastingJSON(value: unknown): ChapterMarker[] {
  const list = (value as { chapters?: unknown })?.chapters;
  if (!Array.isArray(list)) return [];
  return list
    .filter((c) => (c as { toc?: unknown }).toc !== false) // toc:false marks a silent chapter
    .map((c) => ({ start: Number((c as any).startTime), title: String((c as any).title ?? "") }));
}

/**
 * Checks chapters against the episode, and returns them tidied (titles trimmed) or a list of
 * problems written for the AI to fix: one line each, naming the chapter.
 */
export function validateChapters(
  chapters: ChapterMarker[],
  duration: number,
): { ok: true; chapters: ChapterMarker[] } | { ok: false; problems: string[] } {
  const problems: string[] = [];
  if (chapters.length === 0) problems.push("Send at least one chapter.");
  if (chapters.length > MAX_CHAPTERS) problems.push(`Send at most ${MAX_CHAPTERS} chapters.`);

  const tidy = chapters.map((c) => ({ start: c.start, title: c.title.replace(/\s+/g, " ").trim() }));
  tidy.forEach((c, i) => {
    const label = `Chapter ${i + 1}${c.title ? ` ("${c.title}")` : ""}`;
    const validStart = Number.isFinite(c.start) && c.start >= 0;
    if (!validStart) problems.push(`${label}: start must be a number of seconds, 0 or more.`);
    else if (c.start >= duration) problems.push(`${label}: starts at ${c.start}s, but the episode is only ${duration}s long.`);
    if (!c.title) problems.push(`${label}: needs a title.`);
    else if (c.title.length > MAX_TITLE) problems.push(`${label}: title is longer than ${MAX_TITLE} characters.`);
    const previous = tidy[i - 1];
    // Only compare starts that are themselves valid, so one bad time gives one message.
    if (previous && validStart && Number.isFinite(previous.start) && c.start <= previous.start) {
      problems.push(`${label}: starts at ${c.start}s, not after the chapter before it (${previous.start}s). List chapters in time order, no two at the same time.`);
    }
  });
  if (tidy[0] && tidy[0].start !== 0) problems.push(`The first chapter must start at 0 (it starts at ${tidy[0].start}s).`);

  return problems.length ? { ok: false, problems } : { ok: true, chapters: tidy };
}
