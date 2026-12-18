import { describe, expect, it } from "vitest";
import { accountKey } from "../src/crypto";
import { libraryFrom, Store } from "../src/store";
import { VersionConflict } from "../src/library";
import { memoryStore, sampleUpload, TEST_SECRET } from "./fake-accounts";

const EP = "pl_coding_agent:4c - Coding agent the details we skipped.mp3";
const HOUR = 3600 * 1000;

function clock(start = Date.UTC(2026, 11, 17, 20)) {
  let t = start;
  return { now: () => t, advance: (ms: number) => (t += ms) };
}

describe("a shared playlist", () => {
  it("is readable by the tools once the phone uploads it", async () => {
    const { store } = memoryStore();
    expect(await store.playlists()).toEqual([]);
    const outcome = await store.sharePlaylist("pl_coding_agent", await sampleUpload());
    expect(outcome.ok).toBe(true);
    expect((await store.playlists()).map((p) => p.name)).toEqual(["4 – Putting it together the coding agent"]);
    const episode = await store.episode(EP);
    expect(episode?.transcript.length).toBe(14);
    expect(episode?.notes?.length).toBe(3);
    expect((await store.episodes("pl_coding_agent")).length).toBe(3);
  });

  it("is stored encrypted: no title, transcript, note or ID is readable", async () => {
    const { store, storage } = memoryStore();
    await store.sharePlaylist("pl_coding_agent", await sampleUpload());
    const everything = [...storage.data].map(([k, v]) => k + new TextDecoder().decode(v as Uint8Array)).join(" ");
    for (const secret of ["Coding agent", "Welcome back", "Stop conditions", "pl_coding_agent"]) {
      expect(everything).not.toContain(secret);
    }
  });

  it("can't be read with another account's key", async () => {
    const { store, storage } = memoryStore();
    await store.sharePlaylist("pl_coding_agent", await sampleUpload());
    const thief = new Store(storage, () => accountKey(TEST_SECRET, "someone-else"));
    await expect(thief.playlists()).rejects.toThrow();
  });

  it("refuses more than the account's cap, and says what to do", async () => {
    const { store } = memoryStore({ quotaBytes: 2_000 });
    const outcome = await store.sharePlaylist("pl_coding_agent", await sampleUpload());
    expect(outcome).toMatchObject({ ok: false, status: 413 });
    expect(outcome.ok ? "" : outcome.error).toContain("Stop sharing another playlist");
    expect(await store.playlists()).toEqual([]);
  });

  it("counts all shared playlists toward the cap, but replacing one doesn't count it twice", async () => {
    const { store } = memoryStore();
    const upload = await sampleUpload();
    const first = await store.sharePlaylist("pl_coding_agent", upload);
    const again = await store.sharePlaylist("pl_coding_agent", upload);
    expect(first.ok && again.ok && again.usedBytes).toBe(first.ok && first.bytes);
  });

  it("only accepts episode IDs that belong to the playlist", async () => {
    const { store } = memoryStore();
    const outcome = await store.sharePlaylist("pl_other", await sampleUpload());
    expect(outcome).toMatchObject({ ok: false, status: 400 });
  });

  it("rejects malformed uploads with the field that's wrong", async () => {
    const { store } = memoryStore();
    const outcome = await store.sharePlaylist("pl_coding_agent", { name: "x", episodes: [{ id: "pl_coding_agent:a" }] });
    expect(outcome.ok ? "" : outcome.error).toContain("episodes.0");
  });

  it("disappears when sharing is turned off", async () => {
    const { store } = memoryStore();
    await store.sharePlaylist("pl_coding_agent", await sampleUpload());
    await store.unsharePlaylist("pl_coding_agent");
    expect(await store.playlists()).toEqual([]);
    expect(await store.episode(EP)).toBeUndefined();
  });

  it("expires 24 hours after the last upload, and the alarm deletes it", async () => {
    const time = clock();
    const { store, storage } = memoryStore({}, time.now);
    await store.sharePlaylist("pl_coding_agent", await sampleUpload());
    expect(storage.alarm).toBeGreaterThan(time.now() + 23 * HOUR);
    time.advance(23 * HOUR);
    expect((await store.playlists()).length).toBe(1);
    time.advance(2 * HOUR);
    expect(await store.playlists()).toEqual([]);
    expect(await store.sweep()).toBeNull();
    expect(storage.data.size).toBe(0);
  });

  it("stays while the phone keeps uploading", async () => {
    const time = clock();
    const { store } = memoryStore({}, time.now);
    await store.sharePlaylist("pl_coding_agent", await sampleUpload());
    time.advance(20 * HOUR);
    await store.sharePlaylist("pl_coding_agent", await sampleUpload());
    time.advance(20 * HOUR);
    expect((await store.playlists()).length).toBe(1);
  });

  it("is all gone after Turn off and delete", async () => {
    const { store, storage } = memoryStore();
    await store.sharePlaylist("pl_coding_agent", await sampleUpload());
    await store.wipe();
    expect(storage.data.size).toBe(0);
    expect(await store.playlists()).toEqual([]);
  });
});

describe("chapters the AI saves", () => {
  async function shared() {
    const time = clock();
    const { store, storage } = memoryStore({}, time.now);
    await store.sharePlaylist("pl_coding_agent", await sampleUpload());
    return { store, storage, time, library: libraryFrom(store) };
  }

  it("show at once to the AI and wait for the phone", async () => {
    const { store, library } = await shared();
    const result = await library.updateChapters(EP, [{ start: 0, title: "Intro" }], 0, "key-0001");
    expect(result).toMatchObject({ version: 1, status: "pending_sync" });
    expect((await store.episode(EP))?.chapters).toEqual([{ start: 0, title: "Intro" }]);
    expect(await store.pendingChanges()).toMatchObject([{ episodeId: EP, baseVersion: 0, version: 1 }]);
  });

  it("refuse a stale version", async () => {
    const { library } = await shared();
    await library.updateChapters(EP, [{ start: 0, title: "A" }], 0, "key-0001");
    await expect(library.updateChapters(EP, [{ start: 0, title: "B" }], 0, "key-0002")).rejects.toBeInstanceOf(VersionConflict);
  });

  it("are saved once, however often the AI retries", async () => {
    const { store, library } = await shared();
    const first = await library.updateChapters(EP, [{ start: 0, title: "A" }], 0, "key-0001");
    const retry = await library.updateChapters(EP, [{ start: 0, title: "A" }], 0, "key-0001");
    expect(retry).toEqual(first);
    expect((await store.episode(EP))?.chaptersVersion).toBe(1);
  });

  it("keep the phone's base version across two AI edits", async () => {
    const { store, library } = await shared();
    await library.updateChapters(EP, [{ start: 0, title: "A" }], 0, "key-0001");
    await library.updateChapters(EP, [{ start: 0, title: "B" }], 1, "key-0002");
    expect(await store.pendingChanges()).toMatchObject([{ baseVersion: 0, version: 2, chapters: [{ title: "B" }] }]);
  });

  it("are deleted once the phone applies them, but a newer edit still waits", async () => {
    const { store, library } = await shared();
    await library.updateChapters(EP, [{ start: 0, title: "A" }], 0, "key-0001");
    const fetched = await store.pendingChanges();
    await library.updateChapters(EP, [{ start: 0, title: "B" }], 1, "key-0002");
    expect(await store.acknowledge([{ episodeId: EP, version: fetched[0]!.version }])).toBe(0);
    expect(await store.acknowledge([{ episodeId: EP, version: 2 }])).toBe(1);
    expect(await store.pendingChanges()).toEqual([]);
  });

  it("survive an upload from a phone that hasn't picked them up yet", async () => {
    const { store, library } = await shared();
    await library.updateChapters(EP, [{ start: 0, title: "From AI" }], 0, "key-0001");
    await store.sharePlaylist("pl_coding_agent", await sampleUpload());
    const episode = await store.episode(EP);
    expect(episode?.chapters).toEqual([{ start: 0, title: "From AI" }]);
    expect(episode?.chaptersVersion).toBe(1);
  });

  it("are deleted after 24 hours if the phone never comes back", async () => {
    const { store, storage, time, library } = await shared();
    await library.updateChapters(EP, [{ start: 0, title: "A" }], 0, "key-0001");
    time.advance(25 * HOUR);
    expect(await store.pendingChanges()).toEqual([]);
    await store.sweep();
    expect(storage.data.size).toBe(0);
  });
});

describe("names the AI gives", () => {
  async function shared() {
    const time = clock();
    const { store, storage } = memoryStore({}, time.now);
    await store.sharePlaylist("pl_coding_agent", await sampleUpload());
    return { store, storage, time, library: libraryFrom(store) };
  }

  it("show at once to the AI and wait for the phone", async () => {
    const { store, library } = await shared();
    expect(await library.renamePlaylist("pl_coding_agent", "Agents", "name-0001")).toMatchObject({ status: "pending_sync" });
    await library.renameEpisode(EP, "Sandboxes", "name-0002");
    expect((await store.playlist("pl_coding_agent"))?.name).toBe("Agents");
    expect(await store.episode(EP)).toMatchObject({ title: "Sandboxes", fileTitle: "4c – Coding agent the details we skipped" });
    const waiting = await store.pendingRenames();
    expect(waiting.map((r) => [r.kind, r.name]).sort()).toEqual([["episode", "Sandboxes"], ["playlist", "Agents"]]);
  });

  it("keep only the latest name per episode, saved once however often the AI retries", async () => {
    const { store, library } = await shared();
    await library.renameEpisode(EP, "A", "name-0001");
    await library.renameEpisode(EP, "A", "name-0001");
    await library.renameEpisode(EP, "B", "name-0002");
    expect((await store.pendingRenames()).map((r) => r.name)).toEqual(["B"]);
  });

  it("survive an upload from a phone that hasn't picked them up yet", async () => {
    const { store, library } = await shared();
    await library.renamePlaylist("pl_coding_agent", "Agents", "name-0001");
    await library.renameEpisode(EP, "Sandboxes", "name-0002");
    await store.sharePlaylist("pl_coding_agent", await sampleUpload());
    expect((await store.playlist("pl_coding_agent"))?.name).toBe("Agents");
    expect((await store.episode(EP))?.title).toBe("Sandboxes");
  });

  it("are deleted once the phone saves them, but a newer name still waits", async () => {
    const { store, library } = await shared();
    await library.renameEpisode(EP, "A", "name-0001");
    const fetched = await store.pendingRenames();
    await library.renameEpisode(EP, "B", "name-0002");
    expect(await store.acknowledgeRenames([fetched[0]!.changeId])).toBe(0);
    const latest = await store.pendingRenames();
    expect(await store.acknowledgeRenames([latest[0]!.changeId])).toBe(1);
    expect(await store.pendingRenames()).toEqual([]);
  });

  it("go when sharing is turned off, and after 24 hours", async () => {
    const { store, storage, time, library } = await shared();
    await library.renameEpisode(EP, "A", "name-0001");
    await store.unsharePlaylist("pl_coding_agent");
    expect(await store.pendingRenames()).toEqual([]);
    await store.sharePlaylist("pl_coding_agent", await sampleUpload());
    await library.renameEpisode(EP, "B", "name-0002");
    time.advance(25 * HOUR);
    expect(await store.pendingRenames()).toEqual([]);
    await store.sweep();
    expect(storage.data.size).toBe(0);
  });
});

describe("orders and artwork the AI chooses", () => {
  async function shared() {
    const time = clock();
    const { store, storage } = memoryStore({}, time.now);
    await store.sharePlaylist("pl_coding_agent", await sampleUpload());
    return { store, storage, time, library: libraryFrom(store) };
  }

  it("show at once, wait for the phone, and survive an older upload", async () => {
    const { store, library } = await shared();
    const ids = (await store.episodes("pl_coding_agent")).map((e) => e.id);
    await library.editPlaylist({ kind: "episode_order", playlistId: "pl_coding_agent", episodeIds: [ids[2]!] }, "edit-0001");
    await library.editPlaylist({ kind: "artwork", playlistId: "pl_coding_agent", artwork: "code" }, "edit-0002");
    expect((await store.episodes("pl_coding_agent")).map((e) => e.id)).toEqual([ids[2], ids[0], ids[1]]);
    expect((await store.pendingEdits()).length).toBe(2);
    await store.sharePlaylist("pl_coding_agent", await sampleUpload());
    expect((await store.episodes("pl_coding_agent")).map((e) => e.id)).toEqual([ids[2], ids[0], ids[1]]);
    expect((await store.playlist("pl_coding_agent"))?.artwork).toBe("code");
  });

  it("keep one waiting edit per thing, saved once however often the AI retries", async () => {
    const { store, library } = await shared();
    await library.editPlaylist({ kind: "artwork", playlistId: "pl_coding_agent", artwork: "code" }, "edit-0001");
    await library.editPlaylist({ kind: "artwork", playlistId: "pl_coding_agent", artwork: "code" }, "edit-0001");
    await library.editPlaylist({ kind: "artwork", playlistId: "pl_coding_agent", artwork: "maths" }, "edit-0002");
    const waiting = await store.pendingEdits();
    expect(waiting.map((e) => e.edit)).toEqual([{ kind: "artwork", playlistId: "pl_coding_agent", artwork: "maths" }]);
    expect(await store.acknowledgeEdits([waiting[0]!.changeId])).toBe(1);
    expect(await store.pendingEdits()).toEqual([]);
  });

  it("sort the library by position", async () => {
    const { store, library } = await shared();
    await store.sharePlaylist("pl_second", { ...(await sampleUpload()), episodes: [] });
    expect((await store.playlists()).length).toBe(2);
    await library.editPlaylist({ kind: "playlist_order", playlistIds: ["pl_second"] }, "edit-0003");
    expect((await store.playlists()).map((p) => p.id)).toEqual(["pl_second", "pl_coding_agent"]);
  });
});

describe("rate limit", () => {
  it("lets 60 requests a minute through per account", async () => {
    const time = clock();
    const { store } = memoryStore({}, time.now);
    for (let i = 0; i < 60; i++) expect(store.allowRequest()).toBe(true);
    expect(store.allowRequest()).toBe(false);
    time.advance(61_000);
    expect(store.allowRequest()).toBe(true);
  });
});
