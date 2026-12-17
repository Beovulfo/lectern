/** Enough of Cloudflare's KV API, in memory, to run the OAuth flow in tests. */
export class MemoryKV {
  private data = new Map<string, { value: string; metadata?: unknown; expiresAt?: number }>();

  private live(key: string) {
    const entry = this.data.get(key);
    if (entry?.expiresAt && entry.expiresAt <= Date.now()) {
      this.data.delete(key);
      return undefined;
    }
    return entry;
  }

  async get(key: string, type?: "text" | "json" | { type: "text" | "json" }) {
    const entry = this.live(key);
    if (!entry) return null;
    const kind = typeof type === "object" ? type.type : type;
    return kind === "json" ? JSON.parse(entry.value) : entry.value;
  }

  async getWithMetadata(key: string, type?: "text" | "json" | { type: "text" | "json" }) {
    const entry = this.live(key);
    return { value: entry ? await this.get(key, type) : null, metadata: entry?.metadata ?? null };
  }

  async put(key: string, value: string, options: { expirationTtl?: number; expiration?: number; metadata?: unknown } = {}) {
    const expiresAt = options.expirationTtl
      ? Date.now() + options.expirationTtl * 1000
      : options.expiration
        ? options.expiration * 1000
        : undefined;
    this.data.set(key, { value, metadata: options.metadata, expiresAt });
  }

  async delete(key: string) {
    this.data.delete(key);
  }

  async list(options: { prefix?: string; limit?: number; cursor?: string } = {}) {
    const names = [...this.data.keys()].filter((k) => this.live(k) && k.startsWith(options.prefix ?? "")).sort();
    const start = Number(options.cursor ?? 0);
    const limit = options.limit ?? 1000;
    const page = names.slice(start, start + limit);
    const done = start + limit >= names.length;
    return {
      keys: page.map((name) => ({ name, metadata: this.data.get(name)?.metadata })),
      list_complete: done,
      cursor: done ? undefined : String(start + limit),
    };
  }

  keys() {
    return [...this.data.keys()];
  }
}
