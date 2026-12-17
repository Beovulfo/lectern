import { accountKey } from "../src/crypto";
import { DEFAULT_LIMITS, Store, type StorageLike, type StoreLimits } from "../src/store";
import { sampleLibrary } from "../src/sample-data";

/** Durable Object storage in memory, with the alarm calls Store uses. */
export class MemoryStorage implements StorageLike {
  readonly data = new Map<string, unknown>();
  alarm: number | null = null;
  async get<T>(key: string) {
    return this.data.get(key) as T | undefined;
  }
  async put(key: string, value: unknown) {
    this.data.set(key, structuredClone(value));
  }
  async delete(key: string) {
    return this.data.delete(key);
  }
  async list<T>({ prefix }: { prefix: string }) {
    return new Map([...this.data].filter(([k]) => k.startsWith(prefix))) as Map<string, T>;
  }
  async deleteAll() {
    this.data.clear();
  }
  async getAlarm() {
    return this.alarm;
  }
  async setAlarm(time: number) {
    this.alarm = time;
  }
}

export const TEST_SECRET = btoa(String.fromCharCode(...new Uint8Array(32).fill(7)));

export function memoryStore(limits: Partial<StoreLimits> = {}, now: () => number = Date.now, name = "account-1") {
  const storage = new MemoryStorage();
  const store = new Store(storage, () => accountKey(TEST_SECRET, name), { ...DEFAULT_LIMITS, ...limits }, now);
  return { store, storage };
}

/**
 * Stands in for the ACCOUNTS Durable Object namespace: one Store per name. Results are copied,
 * as Durable Object RPC does, so tests catch code that relies on sharing objects.
 */
export class FakeAccounts {
  readonly stores = new Map<string, { store: Store; storage: MemoryStorage }>();
  idFromName(name: string) {
    return name;
  }
  get(id: string) {
    let entry = this.stores.get(id);
    if (!entry) this.stores.set(id, (entry = memoryStore({}, Date.now, id)));
    const store = entry.store;
    return new Proxy(
      {},
      {
        get: (_t, method: string) => async (...args: unknown[]) =>
          structuredClone(await (store as any)[method](...args.map((a) => structuredClone(a)))),
      },
    );
  }
}

/** The sample playlist "4 – Putting it together the coding agent", as the iPhone uploads it. */
export async function sampleUpload(playlistId = "pl_coding_agent") {
  const library = sampleLibrary();
  const playlist = (await library.playlist(playlistId))!;
  const episodes = await library.episodes(playlistId);
  return {
    name: playlist.name,
    episodes: episodes.map((e) => ({
      id: e.id,
      title: e.title,
      section: e.section,
      duration: e.duration,
      chapters: e.chapters,
      chapters_version: e.chaptersVersion,
      transcript: e.transcript,
      transcript_status: e.transcript.length > 0 ? "ready" : "missing",
      notes: e.notes ?? [],
      recall_session: e.recallSession,
      notes_session: e.notesSession,
    })),
  };
}
