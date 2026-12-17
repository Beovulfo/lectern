import type { Episode, Playlist } from "./library";

/**
 * Makes titles comparable the way a person reads them: case, accents, and the many kinds of
 * dash ("4c – Coding agent" vs "4c - coding agent") don't matter, and punctuation counts as space.
 */
export function normalize(text: string): string {
  return text
    .normalize("NFKD")
    .replace(/\p{Diacritic}/gu, "")
    .toLowerCase()
    .replace(/[^\p{Letter}\p{Number}]+/gu, " ")
    .trim();
}

export interface SearchHit {
  episode: Episode;
  playlist: Playlist | undefined;
  score: number;
}

/**
 * Finds episodes whose title, section or playlist name contains every word of the query.
 * An exact title match ranks first, then title matches, then matches only on the playlist.
 */
export function searchEpisodes(
  query: string,
  episodes: Episode[],
  playlists: Playlist[],
): SearchHit[] {
  const words = normalize(query).split(" ").filter(Boolean);
  if (words.length === 0) return [];
  const byId = new Map(playlists.map((p) => [p.id, p]));
  const wanted = normalize(query);

  const hits: SearchHit[] = [];
  for (const episode of episodes) {
    const playlist = byId.get(episode.playlistId);
    const title = normalize(episode.title);
    const haystack = `${title} ${normalize(episode.section)} ${normalize(playlist?.name ?? "")}`;
    if (!words.every((w) => haystack.includes(w))) continue;
    let score = 1;
    if (words.every((w) => title.includes(w))) score = 2;
    if (title === wanted) score = 3;
    hits.push({ episode, playlist, score });
  }
  return hits.sort((a, b) => b.score - a.score || a.episode.title.localeCompare(b.episode.title));
}
