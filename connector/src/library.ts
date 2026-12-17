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
}

/** What a successful chapter update returns, and what a retry with the same key gets back. */
export interface ChapterUpdate {
  episodeId: string;
  version: number;
  chapters: ChapterMarker[];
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
}

/** A library held in memory: the sample data now, and the shape the real store returns later. */
export class MemoryLibrary implements Library {
  private readonly done = new Map<string, ChapterUpdate>();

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
}
