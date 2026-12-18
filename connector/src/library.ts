/**
 * What the MCP tools can see of someone's Lectern library.
 *
 * Only metadata travels: names, titles, durations, transcripts and chapters of playlists the
 * person chose to share. Audio files never leave the iPhone.
 *
 * Lesson 1 serves a built-in sample library. Lesson 4 swaps in a per-user store that the
 * iPhone keeps up to date, behind this same interface, so the tools don't change.
 */

/** A chapter marker inside an episode. Lectern's code calls these "topics". */
export interface ChapterMarker {
  /** Seconds from the start of the episode. */
  start: number;
  title: string;
}

export interface TranscriptCue {
  start: number;
  end: number;
  text: string;
}

/**
 * One thing the learner said while listening: a voice note (as its transcribed text) or an answer
 * in a Recall or Lectern-mode pause, with the question Lectern asked.
 */
export interface StudyNote {
  /** Seconds into the episode where it was said. */
  at: number;
  kind: "note" | "answer" | "bookmark";
  text: string;
  /** For an answer: what Lectern asked in the pause. */
  prompt?: string;
}

export interface Episode {
  /** Stable ID: the playlist's ID plus the file's path inside the playlist folder. */
  id: string;
  playlistId: string;
  title: string;
  /** The title from the file name, when the episode has been given another name. */
  fileTitle?: string;
  /** Subfolder the file sits in, such as "Week 2"; empty at the top level. */
  section: string;
  /** Length in seconds. Chapters must start before it. */
  duration: number;
  chapters: ChapterMarker[];
  /** Goes up by one each time the chapters change, so a writer can tell it read the latest. */
  chaptersVersion: number;
  /** Empty when the episode has no transcript yet. */
  transcript: TranscriptCue[];
  /** "missing": Lectern hasn't finished transcribing it yet (open the app to finish). */
  transcriptStatus?: "ready" | "missing";
  /** The learner's notes and answers for this episode, oldest first. */
  notes?: StudyNote[];
  /**
   * The app's own export texts for this episode, built on the iPhone with the same eval-tested
   * prompts as its buttons: "Evaluate My Answers with AI" (Recall) and "Send My Notes to AI"
   * (Lectern mode). One source of truth: the server never rewrites them.
   */
  recallSession?: string;
  notesSession?: string;
}

export interface Playlist {
  id: string;
  name: string;
  /** Where it sits in the user's library, from the top (0). */
  position?: number;
  /** "automatic" (the folder's cover), "lectern" (the Lectern mark) or one of ARTWORK_PRESETS. */
  artwork?: string;
}

/** Lectern's built-in artwork designs, by ID: a symbol on a two-colour gradient. */
export const ARTWORK_PRESETS: Record<string, string> = {
  study: "books",
  science: "an atom",
  ideas: "a light bulb",
  mind: "a head with a brain",
  languages: "a speech bubble with letters",
  history: "classical columns",
  maths: "a function sign",
  code: "code brackets",
  world: "a globe",
  health: "a heart",
  business: "a rising chart",
  talks: "a sound wave",
  ...Object.fromEntries(Array.from({ length: 10 }, (_, n) => [`number-${n}`, `the digit ${n}`])),
};
export const ARTWORK_CHOICES = ["automatic", "lectern", ...Object.keys(ARTWORK_PRESETS)] as const;

/** A change to how a playlist is shown or ordered. Files and folders never change. */
export type PlaylistEdit =
  | { kind: "playlist_order"; playlistIds: string[] }
  | { kind: "episode_order"; playlistId: string; episodeIds: string[] }
  | { kind: "artwork"; playlistId: string; artwork: string };

export interface EditResult {
  kind: PlaylistEdit["kind"];
  /** "pending_sync" until the iPhone has applied it; the sample library saves at once. */
  status: "saved" | "pending_sync";
}

/** Puts the given IDs first, in that order, then every other ID in its current order. */
export function reordered(current: string[], wanted: string[]): string[] {
  const known = new Set(current);
  const first = wanted.filter((id, i) => known.has(id) && wanted.indexOf(id) === i);
  const chosen = new Set(first);
  return [...first, ...current.filter((id) => !chosen.has(id))];
}

/** What a successful chapter update returns, and what a retry with the same key gets back. */
export interface ChapterUpdate {
  episodeId: string;
  version: number;
  chapters: ChapterMarker[];
  /** "pending_sync" until the iPhone has applied it; the sample library saves at once. */
  status: "saved" | "pending_sync";
}

/** What renaming a playlist or an episode returns, and what a retry with the same key gets back. */
export interface RenameResult {
  kind: "playlist" | "episode";
  id: string;
  /** The name now shown in Lectern (for an episode reset to its file: the file's title). */
  name: string;
  /** "pending_sync" until the iPhone has applied it; the sample library saves at once. */
  status: "saved" | "pending_sync";
}

export class VersionConflict extends Error {
  constructor(readonly current: Episode) {
    super(`Chapters changed since you read them: they are at version ${current.chaptersVersion}.`);
  }
}

export interface Library {
  playlists(): Promise<Playlist[]>;
  playlist(id: string): Promise<Playlist | undefined>;
  episodes(playlistId: string): Promise<Episode[]>;
  episode(id: string): Promise<Episode | undefined>;
  allEpisodes(): Promise<Episode[]>;
  /**
   * Replaces an episode's chapters if they are still at `expectedVersion` (else throws
   * VersionConflict). The same `idempotencyKey` always returns the first result, so a retried
   * call never applies twice.
   */
  updateChapters(
    episodeId: string,
    chapters: ChapterMarker[],
    expectedVersion: number,
    idempotencyKey: string,
  ): Promise<ChapterUpdate>;
  /** Gives a playlist a new name in Lectern. Its folder is never renamed. */
  renamePlaylist(playlistId: string, name: string, idempotencyKey: string): Promise<RenameResult>;
  /** Gives an episode a new title in Lectern; an empty name goes back to the file's title. Files are never renamed. */
  renameEpisode(episodeId: string, name: string, idempotencyKey: string): Promise<RenameResult>;
  /** Reorders the library or a playlist, or sets a playlist's artwork. Already checked by the tool. */
  editPlaylist(edit: PlaylistEdit, idempotencyKey: string): Promise<EditResult>;
}

/** A library held in memory: the sample data now, and the shape the real store returns later. */
export class MemoryLibrary implements Library {
  private readonly done = new Map<string, ChapterUpdate>();
  private readonly renames = new Map<string, RenameResult>();
  private readonly edits = new Map<string, EditResult>();

  constructor(
    private readonly lists: Playlist[],
    private readonly items: Episode[],
  ) {}

  async playlists() {
    return this.lists;
  }

  async playlist(id: string) {
    return this.lists.find((p) => p.id === id);
  }

  async episodes(playlistId: string) {
    return this.items.filter((e) => e.playlistId === playlistId);
  }

  async episode(id: string) {
    return this.items.find((e) => e.id === id);
  }

  async allEpisodes() {
    return this.items;
  }

  async updateChapters(episodeId: string, chapters: ChapterMarker[], expectedVersion: number, idempotencyKey: string) {
    const earlier = this.done.get(idempotencyKey);
    if (earlier) return earlier;
    const episode = this.items.find((e) => e.id === episodeId);
    if (!episode) throw new Error(`No episode with ID "${episodeId}".`);
    if (episode.chaptersVersion !== expectedVersion) throw new VersionConflict(episode);
    episode.chapters = chapters;
    episode.chaptersVersion += 1;
    const result: ChapterUpdate = { episodeId, version: episode.chaptersVersion, chapters, status: "saved" };
    this.done.set(idempotencyKey, result);
    return result;
  }

  async renamePlaylist(playlistId: string, name: string, idempotencyKey: string) {
    const earlier = this.renames.get(idempotencyKey);
    if (earlier) return earlier;
    const playlist = this.lists.find((p) => p.id === playlistId);
    if (!playlist) throw new Error(`No playlist with ID "${playlistId}".`);
    playlist.name = name;
    const result: RenameResult = { kind: "playlist", id: playlistId, name, status: "saved" };
    this.renames.set(idempotencyKey, result);
    return result;
  }

  async renameEpisode(episodeId: string, name: string, idempotencyKey: string) {
    const earlier = this.renames.get(idempotencyKey);
    if (earlier) return earlier;
    const episode = this.items.find((e) => e.id === episodeId);
    if (!episode) throw new Error(`No episode with ID "${episodeId}".`);
    applyEpisodeName(episode, name);
    const result: RenameResult = { kind: "episode", id: episodeId, name: episode.title, status: "saved" };
    this.renames.set(idempotencyKey, result);
    return result;
  }

  async editPlaylist(edit: PlaylistEdit, idempotencyKey: string) {
    const earlier = this.edits.get(idempotencyKey);
    if (earlier) return earlier;
    applyEdit(edit, this.lists, this.items);
    const result: EditResult = { kind: edit.kind, status: "saved" };
    this.edits.set(idempotencyKey, result);
    return result;
  }
}

/** Applies an edit to playlists and episodes held in memory (sorting them in place). */
export function applyEdit(edit: PlaylistEdit, playlists: Playlist[], episodes: Episode[]): void {
  switch (edit.kind) {
    case "playlist_order": {
      const sorted = [...playlists].sort((a, b) => (a.position ?? 0) - (b.position ?? 0));
      reordered(sorted.map((p) => p.id), edit.playlistIds).forEach((id, index) => {
        const playlist = playlists.find((p) => p.id === id);
        if (playlist) playlist.position = index;
      });
      playlists.sort((a, b) => (a.position ?? 0) - (b.position ?? 0));
      break;
    }
    case "episode_order": {
      const mine = episodes.filter((e) => e.playlistId === edit.playlistId);
      const order = reordered(mine.map((e) => e.id), edit.episodeIds);
      const others = episodes.filter((e) => e.playlistId !== edit.playlistId);
      const sorted = order.map((id) => mine.find((e) => e.id === id)!);
      episodes.splice(0, episodes.length, ...others, ...sorted);
      break;
    }
    case "artwork": {
      const playlist = playlists.find((p) => p.id === edit.playlistId);
      if (playlist) playlist.artwork = edit.artwork;
      break;
    }
  }
}

/** Sets an episode's shown title; an empty name goes back to the title from its file. */
export function applyEpisodeName(episode: Episode, name: string): void {
  const original = episode.fileTitle ?? episode.title;
  if (name === "" || name === original) {
    episode.title = original;
    delete episode.fileTitle;
  } else {
    episode.fileTitle = original;
    episode.title = name;
  }
}
