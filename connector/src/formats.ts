import type { ChapterMarker, TranscriptCue } from "./library";

/** 75.5 -> "1:15"; 3725 -> "1:02:05". */
export function clock(seconds: number): string {
  const total = Math.floor(seconds);
  const h = Math.floor(total / 3600);
  const m = Math.floor((total % 3600) / 60);
  const s = String(total % 60).padStart(2, "0");
  return h > 0 ? `${h}:${String(m).padStart(2, "0")}:${s}` : `${m}:${s}`;
}

/** 75.5 -> "00:01:15.500", the timestamp WebVTT uses. */
export function vttTime(seconds: number): string {
  const ms = Math.round(seconds * 1000);
  const h = Math.floor(ms / 3_600_000);
  const m = Math.floor((ms % 3_600_000) / 60_000);
  const s = Math.floor((ms % 60_000) / 1000);
  const rest = ms % 1000;
  const two = (n: number) => String(n).padStart(2, "0");
  return `${two(h)}:${two(m)}:${two(s)}.${String(rest).padStart(3, "0")}`;
}

/** One line per cue: "[1:15] text". Compact, and easy for a model to quote times from. */
export function transcriptText(cues: TranscriptCue[]): string {
  return cues.map((c) => `[${clock(c.start)}] ${c.text}`).join("\n");
}

export function transcriptWebVTT(cues: TranscriptCue[]): string {
  const body = cues.map((c) => `${vttTime(c.start)} --> ${vttTime(c.end)}\n${c.text}`).join("\n\n");
  return `WEBVTT\n\n${body}\n`;
}

/** Chapters as WebVTT, the format Lectern saves next to the audio as "Episode.chapters.vtt". */
export function chaptersWebVTT(chapters: ChapterMarker[], duration: number): string {
  const body = chapters
    .map((c, i) => {
      const end = chapters[i + 1]?.start ?? duration;
      return `${vttTime(c.start)} --> ${vttTime(end)}\n${c.title}`;
    })
    .join("\n\n");
  return `WEBVTT\n\n${body}\n`;
}

/** Chapters in the Podcasting 2.0 JSON chapters format (version 1.2.0). */
export function chaptersPodcastingJSON(chapters: ChapterMarker[]) {
  return {
    version: "1.2.0",
    chapters: chapters.map((c) => ({ startTime: c.start, title: c.title })),
  };
}
