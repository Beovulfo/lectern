import { z } from "zod";
import { hashKey, open, seal } from "./crypto";
import {
  VersionConflict,
  applyEpisodeName,
  applyEdit,
  type EditResult,
  type PlaylistEdit,
  type RenameResult,
  type ChapterMarker,
  type ChapterUpdate,
  type Episode,
  type Library,
  type Playlist,
} from "./library";

/**
 * Lesson 4: one account's shared library, as the iPhone uploads it.
 *
 * Each account gets its own Durable Object (see account-object.ts), a tiny database that only that
 * account's requests reach. This class is the logic inside it, written against a small storage
 * interface so the tests can run it in memory.
 *
 * The rules (decided with Toni, 17 Dec 2026):
 * - Only playlists the person shares with "Share with AI" are here. Never audio.
 * - Everything is encrypted (crypto.ts), and storage keys are hashes.
 * - A shared playlist lives 24 hours after the iPhone last uploaded it, then is deleted.
 * - Chapters and names the AI saves wait here only until the iPhone picks them up.
 * - Each account has a size cap (5 MB), so one person can't fill the server.
 */

/** The subset of Durable Object storage we use. Map-backed in tests. */
export interface StorageLike {
  get<T = unknown>(key: string): Promise<T | undefined>;
  put(key: string, value: unknown): Promise<void>;
  delete(key: string): Promise<boolean>;
  list<T = unknown>(options: { prefix: string }): Promise<Map<string, T>>;
  deleteAll(): Promise<void>;
  getAlarm?(): Promise<number | null>;
  setAlarm?(time: number): Promise<void>;
}

export interface StoreLimits {
  /** Bytes one account may have shared at once. */
  quotaBytes: number;
  /** How long a shared playlist or a waiting change lives without a new upload. */
  ttlMs: number;
  /** MCP requests per minute per account. */
  requestsPerMinute: number;
}

export const DEFAULT_LIMITS: StoreLimits = {
  quotaBytes: 5 * 1024 * 1024,
  ttlMs: 24 * 3600 * 1000,
  requestsPerMinute: 60,
};

export const MAX_EPISODES_PER_PLAYLIST = 50;

const cue = z.object({ start: z.number().min(0), end: z.number().min(0), text: z.string().max(5_000) });
const chapter = z.object({ start: z.number().min(0), title: z.string().min(1).max(120) });
const note = z.object({
  at: z.number().min(0),
  kind: z.enum(["note", "answer", "bookmark"]),
  text: z.string().max(5_000),
  prompt: z.string().max(300).optional(),
});

/** What the iPhone sends for one shared playlist (PUT /app/playlists/{id}). */
export const sharedPlaylistSchema = z.object({
  name: z.string().min(1).max(200),
  /** Where it sits in the library, from the top. */
  position: z.number().int().min(0).optional(),
  /** "automatic", "lectern" or a preset ID. */
  artwork: z.string().max(40).optional(),
  episodes: z
    .array(
      z.object({
        id: z.string().min(1).max(600),
        title: z.string().min(1).max(300),
        /** The title from the file name, when the person or the AI gave the episode another name. */
        file_title: z.string().min(1).max(300).optional(),
        section: z.string().max(300).default(""),
        duration: z.number().positive(),
        chapters: z.array(chapter).max(200).default([]),
        chapters_version: z.number().int().min(0).default(0),
        transcript: z.array(cue).default([]),
        transcript_status: z.enum(["ready", "missing"]).default("ready"),
        notes: z.array(note).max(500).default([]),
        recall_session: z.string().max(500_000).optional(),
        notes_session: z.string().max(500_000).optional(),
      }),
    )
    .max(MAX_EPISODES_PER_PLAYLIST),
});
export type SharedPlaylistInput = z.input<typeof sharedPlaylistSchema>;

interface StoredPlaylist {
  playlist: Playlist;
  episodes: Episode[];
  uploadedAt: number;
  bytes: number;
}

/** A change the AI made that the iPhone hasn't applied yet. */
export interface PendingChange {
  episodeId: string;
  playlistId: string;
  /** The version the iPhone had; it applies the change only if its chapters are still at this one. */
  baseVersion: number;
  version: number;
  chapters: ChapterMarker[];
  createdAt: number;
}

/** A new playlist or episode name the AI gave, waiting for the iPhone. */
export interface PendingRename {
  /** Random; the iPhone sends it back once it saved the name. */
  changeId: string;
  kind: "playlist" | "episode";
  /** The playlist's or the episode's ID. */
  id: string;
  playlistId: string;
  /** For an episode, "" means: show the file's title again. */
  name: string;
  createdAt: number;
}

/** A new library order, episode order or artwork the AI chose, waiting for the iPhone. */
export interface PendingEdit {
  changeId: string;
  edit: PlaylistEdit;
  createdAt: number;
}

export type RenameOutcome = { ok: true; result: RenameResult } | { ok: false; reason: "missing" };

export type UpdateOutcome =
  | { ok: true; result: ChapterUpdate }
  | { ok: false; reason: "conflict"; current: Episode }
  | { ok: false; reason: "missing" };

export type ShareOutcome =
  | { ok: true; bytes: number; usedBytes: number; quotaBytes: number; expiresAt: number }
  | { ok: false; status: number; error: string };

const PLAYLIST = "playlist:";
const PENDING = "pending:";
const DONE = "done:";
const RENAME = "rename:";
const EDIT = "edit:";

/** One waiting edit per thing it changes: the library's order, or one playlist's order or artwork. */
const editSlot = (edit: PlaylistEdit) =>
  edit.kind === "playlist_order" ? "playlist_order" : `${edit.kind}:${edit.playlistId}`;

export class Store {
  private cache?: Map<string, StoredPlaylist>;
  private recent: number[] = [];

  constructor(
    private readonly storage: StorageLike,
    private readonly key: () => Promise<CryptoKey>,
    private readonly limits: StoreLimits = DEFAULT_LIMITS,
    private readonly now: () => number = Date.now,
  ) {}

  // MARK: - Reading (what the MCP tools see)

  /** Every shared playlist that hasn't expired, decrypted once and kept while this object lives. */
  private async all(): Promise<Map<string, StoredPlaylist>> {
    if (!this.cache) {
      const key = await this.key();
      const rows = await this.storage.list<Uint8Array>({ prefix: PLAYLIST });
      const cache = new Map<string, StoredPlaylist>();
      for (const [storageKey, sealed] of rows) {
        const item = await open<StoredPlaylist>(key, sealed);
        cache.set(storageKey, item);
      }
      this.cache = cache;
    }
    const cutoff = this.now() - this.limits.ttlMs;
    return new Map([...this.cache].filter(([, p]) => p.uploadedAt > cutoff));
  }

  /** In the user's library order. */
  async playlists(): Promise<Playlist[]> {
    return [...(await this.all()).values()]
      .map((p) => p.playlist)
      .sort((a, b) => (a.position ?? 0) - (b.position ?? 0));
  }

  async playlist(id: string): Promise<Playlist | undefined> {
    return (await this.all()).get(PLAYLIST + (await hashKey(id)))?.playlist;
  }

  async episodes(playlistId: string): Promise<Episode[]> {
    return (await this.all()).get(PLAYLIST + (await hashKey(playlistId)))?.episodes ?? [];
  }

  async allEpisodes(): Promise<Episode[]> {
    return [...(await this.all()).values()].flatMap((p) => p.episodes);
  }

  async episode(id: string): Promise<Episode | undefined> {
    for (const p of (await this.all()).values()) {
      const found = p.episodes.find((e) => e.id === id);
      if (found) return found;
    }
    return undefined;
  }

  // MARK: - The AI saves chapters

  async updateChapters(
    episodeId: string,
    chapters: ChapterMarker[],
    expectedVersion: number,
    idempotencyKey: string,
  ): Promise<UpdateOutcome> {
    const key = await this.key();
    const doneKey = DONE + (await hashKey(idempotencyKey));
    const earlier = await this.storage.get<Uint8Array>(doneKey);
    if (earlier) {
      const done = await open<{ result: ChapterUpdate; createdAt: number }>(key, earlier);
      if (done.createdAt > this.now() - this.limits.ttlMs) return { ok: true, result: done.result };
    }

    const stored = [...(await this.all())].find(([, p]) => p.episodes.some((e) => e.id === episodeId));
    if (!stored) return { ok: false, reason: "missing" };
    const [storageKey, playlist] = stored;
    const episode = playlist.episodes.find((e) => e.id === episodeId)!;
    if (episode.chaptersVersion !== expectedVersion) return { ok: false, reason: "conflict", current: episode };

    const pendingKey = PENDING + (await hashKey(episodeId));
    const already = await this.storage.get<Uint8Array>(pendingKey);
    // If an earlier AI change is still waiting, the iPhone's base is that one's base.
    const baseVersion = already ? (await open<PendingChange>(key, already)).baseVersion : episode.chaptersVersion;

    episode.chapters = chapters;
    episode.chaptersVersion += 1;
    const change: PendingChange = {
      episodeId,
      playlistId: playlist.playlist.id,
      baseVersion,
      version: episode.chaptersVersion,
      chapters,
      createdAt: this.now(),
    };
    const result: ChapterUpdate = { episodeId, version: episode.chaptersVersion, chapters, status: "pending_sync" };

    await this.storage.put(storageKey, await seal(key, playlist));
    await this.storage.put(pendingKey, await seal(key, change));
    await this.storage.put(doneKey, await seal(key, { result, createdAt: this.now() }));
    await this.scheduleSweep();
    return { ok: true, result };
  }

  // MARK: - The AI renames a playlist or an episode

  /** Gives a playlist or an episode a new name. The last name given wins; no version to check. */
  async rename(kind: "playlist" | "episode", id: string, name: string, idempotencyKey: string): Promise<RenameOutcome> {
    const key = await this.key();
    const doneKey = DONE + (await hashKey(`rename:${idempotencyKey}`));
    const earlier = await this.storage.get<Uint8Array>(doneKey);
    if (earlier) {
      const done = await open<{ result: RenameResult; createdAt: number }>(key, earlier);
      if (done.createdAt > this.now() - this.limits.ttlMs) return { ok: true, result: done.result };
    }

    const stored = [...(await this.all())].find(([, p]) =>
      kind === "playlist" ? p.playlist.id === id : p.episodes.some((e) => e.id === id),
    );
    if (!stored) return { ok: false, reason: "missing" };
    const [storageKey, playlist] = stored;
    let shown = name;
    if (kind === "playlist") playlist.playlist.name = name;
    else {
      const episode = playlist.episodes.find((e) => e.id === id)!;
      applyEpisodeName(episode, name);
      shown = episode.title;
    }

    const change: PendingRename = {
      changeId: crypto.randomUUID(),
      kind,
      id,
      playlistId: playlist.playlist.id,
      name,
      createdAt: this.now(),
    };
    const result: RenameResult = { kind, id, name: shown, status: "pending_sync" };
    await this.storage.put(storageKey, await seal(key, playlist));
    await this.storage.put(RENAME + (await hashKey(`${kind}:${id}`)), await seal(key, change));
    await this.storage.put(doneKey, await seal(key, { result, createdAt: this.now() }));
    await this.scheduleSweep();
    return { ok: true, result };
  }

  // MARK: - The AI reorders or sets artwork

  async editPlaylist(edit: PlaylistEdit, idempotencyKey: string): Promise<EditResult> {
    const key = await this.key();
    const doneKey = DONE + (await hashKey(`edit:${idempotencyKey}`));
    const earlier = await this.storage.get<Uint8Array>(doneKey);
    if (earlier) {
      const done = await open<{ result: EditResult; createdAt: number }>(key, earlier);
      if (done.createdAt > this.now() - this.limits.ttlMs) return done.result;
    }
    const all = [...(await this.all())];
    const playlists = all.map(([, p]) => p.playlist);
    for (const [, stored] of all) {
      const touched = edit.kind === "playlist_order" || edit.playlistId === stored.playlist.id;
      if (!touched) continue;
      applyEdit(edit, playlists, stored.episodes);
    }
    for (const [storageKey, stored] of all) await this.storage.put(storageKey, await seal(key, stored));

    const change: PendingEdit = { changeId: crypto.randomUUID(), edit, createdAt: this.now() };
    const result: EditResult = { kind: edit.kind, status: "pending_sync" };
    await this.storage.put(EDIT + (await hashKey(editSlot(edit))), await seal(key, change));
    await this.storage.put(doneKey, await seal(key, { result, createdAt: this.now() }));
    await this.scheduleSweep();
    return result;
  }

  /** Orders and artwork the AI chose, waiting for the iPhone. */
  async pendingEdits(): Promise<PendingEdit[]> {
    const key = await this.key();
    const cutoff = this.now() - this.limits.ttlMs;
    const edits: PendingEdit[] = [];
    for (const sealed of (await this.storage.list<Uint8Array>({ prefix: EDIT })).values()) {
      const edit = await open<PendingEdit>(key, sealed);
      if (edit.createdAt > cutoff) edits.push(edit);
    }
    return edits;
  }

  /** The iPhone applied these edits: delete them. A newer edit made in the meantime still waits. */
  async acknowledgeEdits(changeIds: string[]): Promise<number> {
    let removed = 0;
    for (const pending of await this.pendingEdits()) {
      if (changeIds.includes(pending.changeId)) {
        await this.storage.delete(EDIT + (await hashKey(editSlot(pending.edit))));
        removed += 1;
      }
    }
    return removed;
  }

  // MARK: - The iPhone

  /** "Share with AI" turned on, or the app opened: replace this playlist with what the phone has. */
  async sharePlaylist(playlistId: string, input: unknown): Promise<ShareOutcome> {
    const parsed = sharedPlaylistSchema.safeParse(input);
    if (!parsed.success) {
      const first = parsed.error.issues[0];
      return { ok: false, status: 400, error: `Invalid playlist: ${first?.path.join(".")} ${first?.message}`.trim() };
    }
    const prefix = `${playlistId}:`;
    const wrong = parsed.data.episodes.find((e) => !e.id.startsWith(prefix));
    if (wrong) return { ok: false, status: 400, error: `Episode IDs must start with "${prefix}": "${wrong.id}".` };

    const key = await this.key();
    const pending = await this.pendingChanges();
    const renames = (await this.pendingRenames()).filter((r) => r.playlistId === playlistId);
    const episodes: Episode[] = parsed.data.episodes.map((e) => {
      const waiting = pending.find((c) => c.episodeId === e.id);
      const episode: Episode = {
        id: e.id,
        playlistId,
        title: e.title,
        ...(e.file_title && e.file_title !== e.title ? { fileTitle: e.file_title } : {}),
        section: e.section,
        duration: e.duration,
        // An AI change the phone hasn't applied yet wins over the phone's older copy.
        chapters: waiting && waiting.version > e.chapters_version ? waiting.chapters : e.chapters,
        chaptersVersion: waiting ? Math.max(waiting.version, e.chapters_version) : e.chapters_version,
        transcript: e.transcript,
        transcriptStatus: e.transcript.length > 0 ? "ready" : e.transcript_status,
        notes: e.notes,
        recallSession: e.recall_session,
        notesSession: e.notes_session,
      };
      // A name the AI gave that the phone hasn't saved yet wins over the phone's older one.
      const renamed = renames.find((r) => r.kind === "episode" && r.id === e.id);
      if (renamed) applyEpisodeName(episode, renamed.name);
      return episode;
    });
    const playlistRename = renames.find((r) => r.kind === "playlist");
    const item: StoredPlaylist = {
      playlist: {
        id: playlistId,
        name: playlistRename?.name ?? parsed.data.name,
        ...(parsed.data.position !== undefined ? { position: parsed.data.position } : {}),
        ...(parsed.data.artwork ? { artwork: parsed.data.artwork } : {}),
      },
      episodes,
      uploadedAt: this.now(),
      bytes: 0,
    };
    // Orders and artwork the AI chose that the phone hasn't applied yet win over the phone's older copy.
    for (const pending of await this.pendingEdits()) {
      const { edit } = pending;
      if (edit.kind === "playlist_order") {
        // Copies of the others, so only this playlist's position is taken from the edit here.
        const others = (await this.playlists()).filter((p) => p.id !== playlistId).map((p) => ({ ...p }));
        applyEdit(edit, [...others, item.playlist], item.episodes);
      } else if (edit.playlistId === playlistId) {
        applyEdit(edit, [item.playlist], item.episodes);
      }
    }
    item.bytes = new TextEncoder().encode(JSON.stringify(item)).length;

    const storageKey = PLAYLIST + (await hashKey(playlistId));
    const others = [...(await this.all())].filter(([k]) => k !== storageKey).reduce((sum, [, p]) => sum + p.bytes, 0);
    const used = others + item.bytes;
    if (used > this.limits.quotaBytes) {
      const mb = (n: number) => (n / 1024 / 1024).toFixed(2);
      return {
        ok: false,
        status: 413,
        error: `Too big to share: this would use ${mb(used)} MB and the limit is ${mb(this.limits.quotaBytes)} MB. Stop sharing another playlist or share fewer episodes.`,
      };
    }

    await this.storage.put(storageKey, await seal(key, item));
    (await this.loaded()).set(storageKey, item);
    await this.scheduleSweep();
    return {
      ok: true,
      bytes: item.bytes,
      usedBytes: used,
      quotaBytes: this.limits.quotaBytes,
      expiresAt: item.uploadedAt + this.limits.ttlMs,
    };
  }

  /** "Share with AI" turned off: the AI can't see it any more, and our copy is gone. */
  async unsharePlaylist(playlistId: string): Promise<void> {
    const storageKey = PLAYLIST + (await hashKey(playlistId));
    await this.storage.delete(storageKey);
    (await this.loaded()).delete(storageKey);
    for (const change of await this.pendingChanges()) {
      if (change.playlistId === playlistId) await this.storage.delete(PENDING + (await hashKey(change.episodeId)));
    }
    for (const rename of await this.pendingRenames()) {
      if (rename.playlistId === playlistId) await this.storage.delete(RENAME + (await hashKey(`${rename.kind}:${rename.id}`)));
    }
    for (const pending of await this.pendingEdits()) {
      const { edit } = pending;
      if (edit.kind !== "playlist_order" && edit.playlistId === playlistId) {
        await this.storage.delete(EDIT + (await hashKey(editSlot(edit))));
      }
    }
  }

  /** Names the AI gave, waiting for the iPhone. */
  async pendingRenames(): Promise<PendingRename[]> {
    const key = await this.key();
    const cutoff = this.now() - this.limits.ttlMs;
    const renames: PendingRename[] = [];
    for (const sealed of (await this.storage.list<Uint8Array>({ prefix: RENAME })).values()) {
      const rename = await open<PendingRename>(key, sealed);
      if (rename.createdAt > cutoff) renames.push(rename);
    }
    return renames;
  }

  /** The iPhone saved these names: delete them. A newer name given in the meantime still waits. */
  async acknowledgeRenames(changeIds: string[]): Promise<number> {
    let removed = 0;
    for (const rename of await this.pendingRenames()) {
      if (changeIds.includes(rename.changeId)) {
        await this.storage.delete(RENAME + (await hashKey(`${rename.kind}:${rename.id}`)));
        removed += 1;
      }
    }
    return removed;
  }

  /** Chapter changes waiting for the iPhone. */
  async pendingChanges(): Promise<PendingChange[]> {
    const key = await this.key();
    const cutoff = this.now() - this.limits.ttlMs;
    const changes: PendingChange[] = [];
    for (const sealed of (await this.storage.list<Uint8Array>({ prefix: PENDING })).values()) {
      const change = await open<PendingChange>(key, sealed);
      if (change.createdAt > cutoff) changes.push(change);
    }
    return changes;
  }

  /**
   * The iPhone saved these changes: delete them. Only the exact version it applied is removed,
   * so a newer AI change made in the meantime still waits.
   */
  async acknowledge(applied: { episodeId: string; version: number }[]): Promise<number> {
    let removed = 0;
    for (const change of await this.pendingChanges()) {
      if (applied.some((a) => a.episodeId === change.episodeId && a.version === change.version)) {
        await this.storage.delete(PENDING + (await hashKey(change.episodeId)));
        removed += 1;
      }
    }
    return removed;
  }

  /** What Settings › AI connectors shows. */
  async status() {
    const playlists = [...(await this.all()).values()];
    return {
      playlists: playlists.map((p) => ({
        id: p.playlist.id,
        name: p.playlist.name,
        episodes: p.episodes.length,
        bytes: p.bytes,
        expires_at: new Date(p.uploadedAt + this.limits.ttlMs).toISOString(),
      })),
      used_bytes: playlists.reduce((sum, p) => sum + p.bytes, 0),
      quota_bytes: this.limits.quotaBytes,
      pending_changes:
        (await this.pendingChanges()).length + (await this.pendingRenames()).length + (await this.pendingEdits()).length,
    };
  }

  /** "Turn off and delete": everything this account stored, gone. */
  async wipe(): Promise<void> {
    await this.storage.deleteAll();
    this.cache = new Map();
  }

  // MARK: - Housekeeping

  /** Deletes what expired. Runs from the Durable Object's alarm. Returns when to run next. */
  async sweep(): Promise<number | null> {
    const key = await this.key();
    const cutoff = this.now() - this.limits.ttlMs;
    let next: number | null = null;
    const keep = (createdAt: number) => {
      const due = createdAt + this.limits.ttlMs;
      next = next === null ? due : Math.min(next, due);
    };
    for (const [k, sealed] of await this.storage.list<Uint8Array>({ prefix: PLAYLIST })) {
      const p = await open<StoredPlaylist>(key, sealed);
      if (p.uploadedAt <= cutoff) await this.storage.delete(k);
      else keep(p.uploadedAt);
    }
    for (const prefix of [PENDING, RENAME, EDIT, DONE]) {
      for (const [k, sealed] of await this.storage.list<Uint8Array>({ prefix })) {
        const { createdAt } = await open<{ createdAt: number }>(key, sealed);
        if (createdAt <= cutoff) await this.storage.delete(k);
        else keep(createdAt);
      }
    }
    this.cache = undefined;
    return next;
  }

  /** Lets an MCP request through unless this account made too many in the last minute. */
  allowRequest(): boolean {
    const now = this.now();
    this.recent = this.recent.filter((t) => t > now - 60_000);
    if (this.recent.length >= this.limits.requestsPerMinute) return false;
    this.recent.push(now);
    return true;
  }

  private async loaded(): Promise<Map<string, StoredPlaylist>> {
    await this.all();
    return this.cache!;
  }

  private async scheduleSweep(): Promise<void> {
    if (!this.storage.getAlarm || !this.storage.setAlarm) return;
    const due = this.now() + this.limits.ttlMs + 1000;
    const current = await this.storage.getAlarm();
    if (current === null || current > due) await this.storage.setAlarm(due);
  }
}

/** The parts of Store the MCP tools use, as Store has them or as a Durable Object stub offers them. */
export type StoreReader = Pick<
  Store,
  "playlists" | "playlist" | "episodes" | "episode" | "allEpisodes" | "updateChapters" | "rename" | "editPlaylist"
>;

/** Adapts a store to the Library the tools expect: turns an "outcome" back into an exception. */
export function libraryFrom(store: StoreReader): Library {
  return {
    playlists: () => store.playlists(),
    playlist: (id) => store.playlist(id),
    episodes: (id) => store.episodes(id),
    episode: (id) => store.episode(id),
    allEpisodes: () => store.allEpisodes(),
    async updateChapters(episodeId, chapters, expectedVersion, idempotencyKey) {
      const outcome = await store.updateChapters(episodeId, chapters, expectedVersion, idempotencyKey);
      if (outcome.ok) return outcome.result;
      if (outcome.reason === "conflict") throw new VersionConflict(outcome.current);
      throw new Error(`No episode with ID "${episodeId}".`);
    },
    async renamePlaylist(playlistId, name, idempotencyKey) {
      const outcome = await store.rename("playlist", playlistId, name, idempotencyKey);
      if (outcome.ok) return outcome.result;
      throw new Error(`No playlist with ID "${playlistId}".`);
    },
    editPlaylist: (edit, idempotencyKey) => store.editPlaylist(edit, idempotencyKey),
    async renameEpisode(episodeId, name, idempotencyKey) {
      const outcome = await store.rename("episode", episodeId, name, idempotencyKey);
      if (outcome.ok) return outcome.result;
      throw new Error(`No episode with ID "${episodeId}".`);
    },
  };
}
