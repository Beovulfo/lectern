import { DurableObject } from "cloudflare:workers";
import { accountKey } from "./crypto";
import { DEFAULT_LIMITS, Store, type StoreLimits } from "./store";
import type { PlaylistEdit } from "./library";

export interface AccountEnv {
  /** 32 random bytes, base64. Set with `npx wrangler secret put ENCRYPTION_KEY`. */
  ENCRYPTION_KEY?: string;
  /** Size cap per account in bytes (default 5 MB). */
  SHARE_QUOTA_BYTES?: string;
  /** How long a shared playlist lives after the last upload (default 24). */
  SHARE_TTL_HOURS?: string;
}

export function limitsFrom(env: AccountEnv): StoreLimits {
  const quota = Number(env.SHARE_QUOTA_BYTES);
  const hours = Number(env.SHARE_TTL_HOURS);
  return {
    ...DEFAULT_LIMITS,
    quotaBytes: quota > 0 ? quota : DEFAULT_LIMITS.quotaBytes,
    ttlMs: hours > 0 ? hours * 3600 * 1000 : DEFAULT_LIMITS.ttlMs,
  };
}

/**
 * One per account: a small, private SQLite-backed store that only that account's requests reach.
 * The Worker calls its methods directly (Durable Object RPC); the logic lives in Store.
 * Free plan: Durable Objects with SQLite storage are included.
 */
export class AccountObject extends DurableObject<AccountEnv> {
  private readonly store: Store;

  constructor(ctx: DurableObjectState, env: AccountEnv) {
    super(ctx, env);
    let key: Promise<CryptoKey> | undefined;
    this.store = new Store(
      ctx.storage as never,
      () => (key ??= accountKey(env.ENCRYPTION_KEY, ctx.id.toString())),
      limitsFrom(env),
    );
  }

  // What the MCP tools read and write.
  playlists() { return this.store.playlists(); }
  playlist(id: string) { return this.store.playlist(id); }
  episodes(playlistId: string) { return this.store.episodes(playlistId); }
  episode(id: string) { return this.store.episode(id); }
  allEpisodes() { return this.store.allEpisodes(); }
  updateChapters(episodeId: string, chapters: { start: number; title: string }[], expectedVersion: number, idempotencyKey: string) {
    return this.store.updateChapters(episodeId, chapters, expectedVersion, idempotencyKey);
  }
  rename(kind: "playlist" | "episode", id: string, name: string, idempotencyKey: string) {
    return this.store.rename(kind, id, name, idempotencyKey);
  }
  editPlaylist(edit: PlaylistEdit, idempotencyKey: string) { return this.store.editPlaylist(edit, idempotencyKey); }
  allowRequest() { return this.store.allowRequest(); }

  // What the iPhone calls.
  sharePlaylist(playlistId: string, input: unknown) { return this.store.sharePlaylist(playlistId, input); }
  unsharePlaylist(playlistId: string) { return this.store.unsharePlaylist(playlistId); }
  pendingChanges() { return this.store.pendingChanges(); }
  acknowledge(applied: { episodeId: string; version: number }[]) { return this.store.acknowledge(applied); }
  pendingRenames() { return this.store.pendingRenames(); }
  pendingEdits() { return this.store.pendingEdits(); }
  acknowledgeEdits(changeIds: string[]) { return this.store.acknowledgeEdits(changeIds); }
  acknowledgeRenames(changeIds: string[]) { return this.store.acknowledgeRenames(changeIds); }
  status() { return this.store.status(); }
  wipe() { return this.store.wipe(); }

  /** Cloudflare wakes the object when its alarm is due: delete what expired. */
  async alarm() {
    const next = await this.store.sweep();
    if (next !== null) await this.ctx.storage.setAlarm(next + 1000);
  }
}

/** The methods above, which is what the Worker sees through a stub. */
export type AccountApi = Pick<
  AccountObject,
  | "playlists" | "playlist" | "episodes" | "episode" | "allEpisodes" | "updateChapters" | "rename" | "editPlaylist" | "allowRequest"
  | "sharePlaylist" | "unsharePlaylist" | "pendingChanges" | "acknowledge" | "pendingRenames" | "acknowledgeRenames" | "pendingEdits" | "acknowledgeEdits"
  | "status" | "wipe"
>;
