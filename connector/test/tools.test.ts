import { describe, expect, it, beforeEach } from "vitest";
import { Client } from "@modelcontextprotocol/sdk/client/index.js";
import { InMemoryTransport } from "@modelcontextprotocol/sdk/inMemory.js";
import { createServer } from "../src/server";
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

  it("advertises the tools; only update_chapters can write", async () => {
    const { tools } = await client.listTools();
    expect(tools.map((t) => t.name).sort()).toEqual(
      ["get_chapters", "get_transcript", "list_episodes", "list_playlists", "search_episodes", "update_chapters"],
    );
    for (const tool of tools) expect(tool.annotations?.readOnlyHint).toBe(tool.name !== "update_chapters");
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

  it("returns a timestamped transcript, whole or in part", async () => {
    const id = "pl_coding_agent:4c - Coding agent the details we skipped.mp3";
    const whole = await call(client, "get_transcript", { episode_id: id });
    expect(whole.structuredContent.transcript.split("\n")[0]).toMatch(/^\[0:00\] Welcome back/);
    const part = await call(client, "get_transcript", { episode_id: id, from_seconds: 600, to_seconds: 690 });
    expect(part.structuredContent.transcript).toBe(
      "[8:50] Safety next. Anything that writes files or runs commands should be visible to the person and easy to undo.\n" +
        "[10:14] We sandbox the agent in a throwaway workspace, and we review the diff before anything is merged.",
    );
    const vtt = await call(client, "get_transcript", { episode_id: id, format: "vtt", to_seconds: 30 });
    expect(vtt.structuredContent.transcript).toMatch(/^WEBVTT\n\n00:00:00.000 --> 00:00:41.000\nWelcome back/);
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
