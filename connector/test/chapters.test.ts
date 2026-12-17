import { describe, expect, it } from "vitest";
import { fromPodcastingJSON, fromWebVTT, parseTimestamp, validateChapters } from "../src/chapters";
import { chaptersPodcastingJSON, chaptersWebVTT } from "../src/formats";

describe("timestamps", () => {
  it("reads seconds, m:ss and h:mm:ss.mmm", () => {
    expect(parseTimestamp("75")).toBe(75);
    expect(parseTimestamp("1:15")).toBe(75);
    expect(parseTimestamp("01:01:15.500")).toBe(3675.5);
    expect(parseTimestamp("1:xx")).toBeNaN();
    expect(parseTimestamp("1:2:3:4")).toBeNaN();
  });
});

describe("chapter formats", () => {
  const chapters = [
    { start: 0, title: "Intro" },
    { start: 95.5, title: "The loop" },
    { start: 600, title: "Safety" },
  ];

  it("round-trips WebVTT", () => {
    expect(fromWebVTT(chaptersWebVTT(chapters, 900))).toEqual(chapters);
  });

  it("reads WebVTT with cue IDs and short timestamps", () => {
    expect(fromWebVTT("WEBVTT\n\n1\n00:00.000 --> 01:35.500\nIntro\n\nch2\n01:35.500 --> 10:00.000\nThe loop\n")).toEqual([
      { start: 0, title: "Intro" },
      { start: 95.5, title: "The loop" },
    ]);
  });

  it("round-trips Podcasting 2.0 JSON and skips toc:false chapters", () => {
    expect(fromPodcastingJSON(chaptersPodcastingJSON(chapters))).toEqual(chapters);
    expect(
      fromPodcastingJSON({ version: "1.2.0", chapters: [{ startTime: 0, title: "A" }, { startTime: 5, title: "hidden", toc: false }] }),
    ).toEqual([{ start: 0, title: "A" }]);
    expect(fromPodcastingJSON({ nope: true })).toEqual([]);
  });
});

describe("validation", () => {
  it("accepts good chapters and tidies titles", () => {
    expect(validateChapters([{ start: 0, title: "  Intro \n part " }, { start: 30, title: "Next" }], 60)).toEqual({
      ok: true,
      chapters: [{ start: 0, title: "Intro part" }, { start: 30, title: "Next" }],
    });
  });

  it("explains every problem, chapter by chapter", () => {
    const result = validateChapters(
      [
        { start: 5, title: "Late start" },
        { start: 5, title: "" },
        { start: 2000, title: "Past the end" },
        { start: -1, title: "Negative" },
      ],
      1092,
    );
    expect(result.ok).toBe(false);
    if (result.ok) return;
    expect(result.problems).toEqual([
      'Chapter 2: needs a title.',
      'Chapter 2: starts at 5s, not after the chapter before it (5s). List chapters in time order, no two at the same time.',
      'Chapter 3 ("Past the end"): starts at 2000s, but the episode is only 1092s long.',
      'Chapter 4 ("Negative"): start must be a number of seconds, 0 or more.',
      "The first chapter must start at 0 (it starts at 5s).",
    ]);
  });

  it("refuses an empty list and too many chapters", () => {
    expect(validateChapters([], 100).ok).toBe(false);
    const many = Array.from({ length: 201 }, (_, i) => ({ start: i, title: `C${i}` }));
    expect(validateChapters(many, 1000).ok).toBe(false);
  });
});
