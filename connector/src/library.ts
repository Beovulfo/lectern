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
}

export interface Playlist {
  id: string;
  name: string;
}

export interface Library {
  playlists(): Promise<Playlist[]>;
  playlist(id: string): Promise<Playlist | undefined>;
  episodes(playlistId: string): Promise<Episode[]>;
  episode(id: string): Promise<Episode | undefined>;
  allEpisodes(): Promise<Episode[]>;
}

/** A library held in memory: the sample data now, and the shape the real store returns later. */
export class MemoryLibrary implements Library {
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
}
