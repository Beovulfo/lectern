import { describe, expect, it, beforeEach } from "vitest";
import { Client } from "@modelcontextprotocol/sdk/client/index.js";
import { InMemoryTransport } from "@modelcontextprotocol/sdk/inMemory.js";
import { createServer, TRANSCRIPT_PAGE_CHARS } from "../src/server";
import { MemoryLibrary } from "../src/library";
import { sampleLibrary } from "../src/sample-data";

/** Connects a real MCP client to the server in memory: the same messages as over HTTP. */
async function connect() {
  const server = createServer(sampleLibrary());
  const client = new Client({ name: "test", version: "1.0.0" });
  const [clientSide, serverSide] = InMemoryTransport.createLinkedPair();
  await Promise.all([server.connect(serverSide), client.connect(clientSide)]);
  return client;
}

type Result = { structuredContent?: any; isError?: boolean; content: { type: string; text: string }[] };
const call = (client: Client, name: string, args: Record<string, unknown> = {}) =>
  client.callTool({ name, arguments: args }) as Promise<Result>;

describe("Lectern MCP tools", () => {
  let client: Client;
  beforeEach(async () => {
    client = await connect();
  });

  it("advertises the tools; only the update tools can write", async () => {
    const { tools } = await client.listTools();
    expect(tools.map((t) => t.name).sort()).toEqual(
      [
        "act_on_lectern_notes", "create_podcast_from_recipe", "evaluate_recall_answers", "get_chapters", "get_notes", "get_transcript", "list_episodes", "list_playlists",
        "search_episodes", "update_chapters", "update_episode_name", "update_episode_order", "update_playlist_artwork",
        "update_playlist_name", "update_playlist_order",
      ],
    );
    for (const tool of tools) expect(tool.annotations?.readOnlyHint).toBe(!tool.name.startsWith("update_"));
  });

  it("offers Create podcast from… as a prompt, and as a tool for apps without prompts", async () => {
    const { prompts } = await client.listPrompts();
    expect(prompts.map((p) => p.name).sort()).toEqual(["create_podcast_from", "evaluate_recall", "key_points", "lectern_notes", "make_chapters", "study_recap"]);
    expect(prompts.find((p) => p.name === "create_podcast_from")!.arguments?.find((a) => a.name === "source")?.required).toBe(true);
    const prompt = await client.getPrompt({ name: "create_podcast_from", arguments: { source: "https://example.com/paper.pdf" } });
    const text = (prompt.messages[0]!.content as { text: string }).text;
    expect(text).toContain("https://example.com/paper.pdf");
    expect(text).toContain(".chapters.vtt");
    expect(text).toContain("cover.png");
    // Toni's rules: one chapter per ~5-minute episode, all three files each, a natural tone.
    expect(text).toContain("One part of the material per episode");
    expect(text).toContain("(4 to 6 minutes");
    expect(text).toContain("every episode needs all three");
    expect(text).toMatch(/natural, warm conversation/);
    expect(text).toContain("`01 Short title.vtt`");
    const recipe = await call(client, "create_podcast_from_recipe", { source: "photosynthesis", language: "Spanish" });
    expect(recipe.content[0]!.text).toContain("Write and speak it in Spanish");
  });

  it("offers a study recap of one episode's notes and bookmarks", async () => {
    const prompt = await client.getPrompt({ name: "study_recap", arguments: { episode: "The agent loop" } });
    const text = (prompt.messages[0]!.content as { text: string }).text;
    expect(text).toContain('"The agent loop"');
    expect(text).toContain("get_notes");
    expect(text).toContain("bookmark");
  });

  it("tells the AI the workflow when it connects", () => {
    expect(client.getInstructions()).toMatch(/search_episodes/);
  });

  it("lists playlists with episode counts", async () => {
    const result = await call(client, "list_playlists");
    expect(result.structuredContent.playlists).toContainEqual({
      id: "pl_coding_agent",
      name: "4 – Putting it together the coding agent",
      episode_count: 3,
    });
  });

  it("finds the acceptance episode however the title is typed", async () => {
    for (const query of [
      "4c – Coding agent the details we skipped",
      "4c - coding agent the details we skipped",
      "details we skipped",
    ]) {
      const result = await call(client, "search_episodes", { query });
      expect(result.structuredContent.results[0].title).toBe("4c – Coding agent the details we skipped");
    }
  });

  it("searches by playlist name too, and inside one playlist", async () => {
    const all = await call(client, "search_episodes", { query: "putting it together" });
    expect(all.structuredContent.results).toHaveLength(3);
    const inSpanish = await call(client, "search_episodes", { query: "coding", playlist_id: "pl_spanish_b2" });
    expect(inSpanish.structuredContent.results).toHaveLength(0);
  });

  it("returns a timestamped transcript, whole or in part, as text only", async () => {
    const id = "pl_coding_agent:4c - Coding agent the details we skipped.mp3";
    const body = (r: Result) => r.content[0]!.text.split("\n\n").slice(1).join("\n\n");
    const whole = await call(client, "get_transcript", { episode_id: id });
    expect(body(whole).split("\n")[0]).toMatch(/^\[0:00\] Welcome back/);
    expect(whole.structuredContent.transcript).toBeUndefined(); // not sent twice
    expect(whole.structuredContent.next_from_seconds).toBeUndefined();
    const part = await call(client, "get_transcript", { episode_id: id, from_seconds: 600, to_seconds: 690 });
    expect(body(part)).toBe(
      "[8:50] Safety next. Anything that writes files or runs commands should be visible to the person and easy to undo.\n" +
        "[10:14] We sandbox the agent in a throwaway workspace, and we review the diff before anything is merged.",
    );
    const vtt = await call(client, "get_transcript", { episode_id: id, format: "vtt", to_seconds: 30 });
    expect(body(vtt)).toMatch(/^WEBVTT\n\n00:00:00.000 --> 00:00:41.000\nWelcome back/);
  });

  it("pages long transcripts and long playlists", async () => {
    const long = Array.from({ length: 400 }, (_, i) => ({ start: i * 10, end: i * 10 + 10, text: "word ".repeat(30) }));
    const episodes = Array.from({ length: 120 }, (_, i) => ({
      id: `p:${i}`, playlistId: "p", title: `Ep ${i}`, section: "", duration: 4000,
      chapters: [], chaptersVersion: 0, transcript: i === 0 ? long : [],
    }));
    const server = createServer(new MemoryLibrary([{ id: "p", name: "Big" }], episodes));
    const big = new Client({ name: "test", version: "1.0.0" });
    const [a, b] = InMemoryTransport.createLinkedPair();
    await Promise.all([server.connect(b), big.connect(a)]);

    const first = await call(big, "get_transcript", { episode_id: "p:0" });
    expect(first.content[0]!.text.length).toBeLessThan(TRANSCRIPT_PAGE_CHARS + 6000);
    const next = first.structuredContent.next_from_seconds;
    expect(next).toBeGreaterThan(0);
    expect(first.content[0]!.text).toContain(`call again with from_seconds ${next}`);
    const second = await call(big, "get_transcript", { episode_id: "p:0", from_seconds: next });
    expect(second.content[0]!.text).toContain(`[${Math.floor(next / 60)}:${String(next % 60).padStart(2, "0")}]`);

    const page1 = await call(big, "list_episodes", { playlist_id: "p" });
    expect(page1.structuredContent.episodes).toHaveLength(50);
    expect(page1.structuredContent).toMatchObject({ total: 120, next_cursor: "50" });
    const page3 = await call(big, "list_episodes", { playlist_id: "p", cursor: "100" });
    expect(page3.structuredContent.episodes).toHaveLength(20);
    expect(page3.structuredContent.next_cursor).toBeUndefined();
  });

  it("returns chapters with a version, as Podcasting 2.0 JSON or WebVTT", async () => {
    const id = "pl_coding_agent:4a - The agent loop.mp3";
    const json = await call(client, "get_chapters", { episode_id: id });
    expect(json.structuredContent.version).toBe(1);
    expect(json.structuredContent.chapters).toEqual({
      version: "1.2.0",
      chapters: [
        { startTime: 0, title: "What an agent is" },
        { startTime: 312, title: "The read, act, observe loop" },
        { startTime: 640, title: "When to stop" },
      ],
    });
    const vtt = await call(client, "get_chapters", { episode_id: id, format: "vtt" });
    expect(vtt.structuredContent.chapters).toContain("00:10:40.000 --> 00:14:05.000\nWhen to stop");
  });

  it("explains unknown IDs and missing transcripts instead of failing silently", async () => {
    const missing = await call(client, "get_transcript", { episode_id: "nope" });
    expect(missing.isError).toBe(true);
    expect(missing.content[0]!.text).toMatch(/search_episodes/);
    const noTranscript = await call(client, "get_transcript", { episode_id: "pl_coding_agent:4b - Giving the agent tools.mp3" });
    expect(noTranscript.isError).toBe(true);
    expect(noTranscript.content[0]!.text).toMatch(/no transcript yet/);
  });
});

describe("update_chapters", () => {
  const id = "pl_coding_agent:4c - Coding agent the details we skipped.mp3";
  let client: Client;
  beforeEach(async () => {
    client = await connect();
  });

  it("saves chapters, bumps the version, and get_chapters returns them", async () => {
    const saved = await call(client, "update_chapters", {
      episode_id: id,
      expected_version: 0,
      idempotency_key: "key-0001",
      chapters: [
        { start: 0, title: "Why we come back" },
        { start: "1:58", title: "When to stop" },
        { start: 365, title: "Tools and errors" },
      ],
    });
    expect(saved.isError).toBeFalsy();
    expect(saved.structuredContent).toMatchObject({ version: 1, status: "saved", chapter_count: 3 });
    expect(saved.content[0]!.text).toContain("1:58 When to stop");

    const read = await call(client, "get_chapters", { episode_id: id });
    expect(read.structuredContent.version).toBe(1);
    expect(read.structuredContent.chapters.chapters[1]).toEqual({ startTime: 118, title: "When to stop" });
  });

  it("accepts WebVTT and Podcasting 2.0 JSON", async () => {
    const vtt = await call(client, "update_chapters", {
      episode_id: id,
      expected_version: 0,
      idempotency_key: "key-vtt-1",
      webvtt: "WEBVTT\n\n00:00:00.000 --> 00:05:00.000\nPart one\n\n00:05:00.000 --> 00:18:12.000\nPart two\n",
    });
    expect(vtt.structuredContent.version).toBe(1);
    const json = await call(client, "update_chapters", {
      episode_id: id,
      expected_version: 1,
      idempotency_key: "key-json-1",
      podcasting_json: { version: "1.2.0", chapters: [{ startTime: 0, title: "Only one" }] },
    });
    expect(json.structuredContent).toMatchObject({ version: 2, chapter_count: 1 });
  });

  it("refuses a stale version instead of overwriting newer chapters", async () => {
    const stale = await call(client, "update_chapters", {
      episode_id: "pl_coding_agent:4a - The agent loop.mp3",
      expected_version: 0,
      idempotency_key: "key-stale",
      chapters: [{ start: 0, title: "Mine" }],
    });
    expect(stale.isError).toBe(true);
    expect(stale.content[0]!.text).toMatch(/Nothing was saved: Chapters changed since you read them: they are at version 1/);
    const still = await call(client, "get_chapters", { episode_id: "pl_coding_agent:4a - The agent loop.mp3" });
    expect(still.structuredContent.chapters.chapters).toHaveLength(3);
  });

  it("applies a retried call only once", async () => {
    const args = {
      episode_id: id,
      expected_version: 0,
      idempotency_key: "key-retry",
      chapters: [{ start: 0, title: "Once" }],
    };
    const first = await call(client, "update_chapters", args);
    const retry = await call(client, "update_chapters", args);
    expect(retry.structuredContent).toEqual(first.structuredContent);
    expect((await call(client, "get_chapters", { episode_id: id })).structuredContent.version).toBe(1);
  });

  it("saves nothing when chapters are invalid, and says why", async () => {
    const bad = await call(client, "update_chapters", {
      episode_id: id,
      expected_version: 0,
      idempotency_key: "key-invalid",
      chapters: [{ start: 0, title: "Intro" }, { start: 1200, title: "After the end" }],
    });
    expect(bad.isError).toBe(true);
    expect(bad.content[0]!.text).toContain("starts at 1200s, but the episode is only 1092s long");
    expect((await call(client, "get_chapters", { episode_id: id })).structuredContent.version).toBe(0);
  });

  it("needs exactly one chapter format", async () => {
    const both = await call(client, "update_chapters", {
      episode_id: id,
      expected_version: 0,
      idempotency_key: "key-both",
      chapters: [{ start: 0, title: "A" }],
      webvtt: "WEBVTT",
    });
    expect(both.isError).toBe(true);
  });
});

describe("update_playlist_name and update_episode_name", () => {
  const id = "pl_coding_agent:4c - Coding agent the details we skipped.mp3";
  let client: Client;
  beforeEach(async () => {
    client = await connect();
  });

  it("renames a playlist, and says its folder keeps its name", async () => {
    const saved = await call(client, "update_playlist_name", {
      playlist_id: "pl_coding_agent",
      name: "  Coding agents,   in depth ",
      idempotency_key: "rename-playlist-1",
    });
    expect(saved.structuredContent).toMatchObject({ name: "Coding agents, in depth", status: "saved" });
    const lists = await call(client, "list_playlists");
    expect(JSON.stringify(lists.structuredContent)).toContain("Coding agents, in depth");
  });

  it("renames an episode, and an empty name goes back to the file's title", async () => {
    const saved = await call(client, "update_episode_name", { episode_id: id, name: "Sandboxes and budgets", idempotency_key: "rename-ep-1" });
    expect(saved.structuredContent).toMatchObject({ name: "Sandboxes and budgets" });
    const listed = await call(client, "list_episodes", { playlist_id: "pl_coding_agent" });
    const episode = listed.structuredContent.episodes.find((e: any) => e.id === id);
    expect(episode).toMatchObject({ title: "Sandboxes and budgets", file_title: "4c – Coding agent the details we skipped" });

    const reset = await call(client, "update_episode_name", { episode_id: id, name: "", idempotency_key: "rename-ep-2" });
    expect(reset.structuredContent.name).toBe("4c – Coding agent the details we skipped");
    const again = await call(client, "list_episodes", { playlist_id: "pl_coding_agent" });
    expect(again.structuredContent.episodes.find((e: any) => e.id === id).file_title).toBeUndefined();
  });

  it("says when the episode or playlist doesn't exist", async () => {
    const ep = await call(client, "update_episode_name", { episode_id: "nope", name: "X", idempotency_key: "rename-x-1" });
    expect(ep.isError).toBe(true);
    const pl = await call(client, "update_playlist_name", { playlist_id: "nope", name: "X", idempotency_key: "rename-x-2" });
    expect(pl.isError).toBe(true);
  });
});

describe("order and artwork", () => {
  let client: Client;
  beforeEach(async () => {
    client = await connect();
  });

  it("reorders a playlist's episodes; the ones left out follow in their order", async () => {
    const before = (await call(client, "list_episodes", { playlist_id: "pl_coding_agent" })).structuredContent.episodes.map((e: any) => e.id);
    const last = before[before.length - 1];
    const saved = await call(client, "update_episode_order", { playlist_id: "pl_coding_agent", episode_ids: [last], idempotency_key: "order-ep-1" });
    expect(saved.isError).toBeFalsy();
    const after = (await call(client, "list_episodes", { playlist_id: "pl_coding_agent" })).structuredContent.episodes.map((e: any) => e.id);
    expect(after).toEqual([last, ...before.slice(0, -1)]);
  });

  it("refuses episodes from another playlist and repeated IDs", async () => {
    const wrong = await call(client, "update_episode_order", { playlist_id: "pl_coding_agent", episode_ids: ["nope"], idempotency_key: "order-ep-2" });
    expect(wrong.isError).toBe(true);
    const ids = (await call(client, "list_episodes", { playlist_id: "pl_coding_agent" })).structuredContent.episodes.map((e: any) => e.id);
    const twice = await call(client, "update_episode_order", { playlist_id: "pl_coding_agent", episode_ids: [ids[0], ids[0]], idempotency_key: "order-ep-3" });
    expect(twice.isError).toBe(true);
  });

  it("sorts the library", async () => {
    const ids = (await call(client, "list_playlists")).structuredContent.playlists.map((p: any) => p.id);
    const wanted = [...ids].reverse();
    const saved = await call(client, "update_playlist_order", { playlist_ids: wanted, idempotency_key: "order-pl-1" });
    expect(saved.isError).toBeFalsy();
    expect((await call(client, "list_playlists")).structuredContent.playlists.map((p: any) => p.id)).toEqual(wanted);
  });

  it("sets a built-in artwork, and only a known one", async () => {
    const saved = await call(client, "update_playlist_artwork", { playlist_id: "pl_coding_agent", artwork: "code", idempotency_key: "artwork-1" });
    expect(saved.structuredContent).toMatchObject({ artwork: "code" });
    const listed = (await call(client, "list_playlists")).structuredContent.playlists.find((p: any) => p.id === "pl_coding_agent");
    expect(listed.artwork).toBe("code");
    const bad = await call(client, "update_playlist_artwork", { playlist_id: "pl_coding_agent", artwork: "my photo", idempotency_key: "artwork-2" });
    expect(bad.isError).toBe(true);
  });
});
