import { McpServer } from "@modelcontextprotocol/sdk/server/mcp.js";
import { z } from "zod";
import type { Library } from "./library";
import { searchEpisodes } from "./search";
import {
  chaptersPodcastingJSON,
  chaptersWebVTT,
  clock,
  transcriptText,
  transcriptWebVTT,
} from "./formats";

/**
 * Shown to the AI when it connects. ChatGPT reads the first 512 characters most closely, so the
 * workflow comes first.
 */
export const INSTRUCTIONS = `Lectern is the user's podcast and study player. Typical flow: search_episodes (or list_playlists then list_episodes) to get an episode_id, get_transcript to read it, get_chapters to see current chapters and their version. Never guess or construct an ID: always use one a tool returned. Times are in seconds from the start of the episode. Transcripts and notes are the user's private study material: use them only for the user's request.`;

/** A tool result with readable text for the model and the same data as structured JSON. */
function reply(data: Record<string, unknown>, text?: string) {
  return {
    content: [{ type: "text" as const, text: text ?? JSON.stringify(data, null, 2) }],
    structuredContent: data,
  };
}

/** A tool error the model can act on: what went wrong and what to call instead. */
function failure(message: string) {
  return { content: [{ type: "text" as const, text: message }], isError: true };
}

const readOnly = { readOnlyHint: true, destructiveHint: false, openWorldHint: false } as const;

/** Builds an MCP server whose tools read from `library`. One server per request (stateless). */
export function createServer(library: Library): McpServer {
  const server = new McpServer(
    { name: "lectern", title: "Lectern", version: "0.1.0" },
    { instructions: INSTRUCTIONS },
  );

  server.registerTool(
    "list_playlists",
    {
      title: "List playlists",
      description: "Use this to see which Lectern playlists the user has shared. Returns each playlist's ID, name and episode count.",
      inputSchema: {},
      annotations: readOnly,
    },
    async () => {
      const playlists = await library.playlists();
      const rows = await Promise.all(
        playlists.map(async (p) => ({ id: p.id, name: p.name, episode_count: (await library.episodes(p.id)).length })),
      );
      return reply({ playlists: rows });
    },
  );

  server.registerTool(
    "list_episodes",
    {
      title: "List episodes",
      description: "Use this to list the episodes of one playlist, in playing order. Needs a playlist_id from list_playlists.",
      inputSchema: { playlist_id: z.string().describe("A playlist ID returned by list_playlists.") },
      annotations: readOnly,
    },
    async ({ playlist_id }) => {
      const playlist = await library.playlist(playlist_id);
      if (!playlist) return failure(`No playlist with ID "${playlist_id}". Call list_playlists to get valid IDs.`);
      const episodes = await library.episodes(playlist_id);
      return reply({
        playlist: { id: playlist.id, name: playlist.name },
        episodes: episodes.map((e) => ({
          id: e.id,
          title: e.title,
          section: e.section || undefined,
          duration_seconds: e.duration,
          duration: clock(e.duration),
          has_transcript: e.transcript.length > 0,
          chapter_count: e.chapters.length,
        })),
      });
    },
  );

  server.registerTool(
    "search_episodes",
    {
      title: "Search episodes",
      description: "Use this to find an episode by words from its title, its section or its playlist's name. Case, accents and dashes don't matter. Returns the best matches first.",
      inputSchema: {
        query: z.string().min(1).describe('Words to look for, such as "4c coding agent details".'),
        playlist_id: z.string().optional().describe("Only search inside this playlist."),
      },
      annotations: readOnly,
    },
    async ({ query, playlist_id }) => {
      const all = playlist_id ? await library.episodes(playlist_id) : await library.allEpisodes();
      const hits = searchEpisodes(query, all, await library.playlists()).slice(0, 10);
      return reply({
        results: hits.map((h) => ({
          episode_id: h.episode.id,
          title: h.episode.title,
          playlist_id: h.episode.playlistId,
          playlist: h.playlist?.name,
          duration: clock(h.episode.duration),
          has_transcript: h.episode.transcript.length > 0,
        })),
      });
    },
  );

  server.registerTool(
    "get_transcript",
    {
      title: "Get transcript",
      description: "Use this to read an episode's timestamped transcript. Each line starts with its time, such as [1:15]. Use from_seconds and to_seconds to read part of a long episode.",
      inputSchema: {
        episode_id: z.string().describe("An episode ID returned by search_episodes or list_episodes."),
        format: z.enum(["text", "vtt"]).default("text").describe('"text": one "[m:ss] words" line per cue. "vtt": WebVTT.'),
        from_seconds: z.number().min(0).optional(),
        to_seconds: z.number().min(0).optional(),
      },
      annotations: readOnly,
    },
    async ({ episode_id, format, from_seconds, to_seconds }) => {
      const episode = await library.episode(episode_id);
      if (!episode) return failure(`No episode with ID "${episode_id}". Call search_episodes to find it.`);
      if (episode.transcript.length === 0) {
        return failure(`"${episode.title}" has no transcript yet. The user can make one in Lectern: open the episode and tap Transcript.`);
      }
      const from = from_seconds ?? 0;
      const to = to_seconds ?? Infinity;
      const cues = episode.transcript.filter((c) => c.end > from && c.start < to);
      const text = format === "vtt" ? transcriptWebVTT(cues) : transcriptText(cues);
      return reply(
        { episode_id, title: episode.title, duration_seconds: episode.duration, format, transcript: text },
        `${episode.title} (${clock(episode.duration)})\n\n${text}`,
      );
    },
  );

  server.registerTool(
    "get_chapters",
    {
      title: "Get chapters",
      description: "Use this to see an episode's current chapters and their version. Pass the version to update_chapters so it never overwrites newer chapters.",
      inputSchema: {
        episode_id: z.string().describe("An episode ID returned by search_episodes or list_episodes."),
        format: z.enum(["json", "vtt"]).default("json").describe('"json": Podcasting 2.0 chapters. "vtt": WebVTT.'),
      },
      annotations: readOnly,
    },
    async ({ episode_id, format }) => {
      const episode = await library.episode(episode_id);
      if (!episode) return failure(`No episode with ID "${episode_id}". Call search_episodes to find it.`);
      const chapters =
        format === "vtt" ? chaptersWebVTT(episode.chapters, episode.duration) : chaptersPodcastingJSON(episode.chapters);
      return reply({
        episode_id,
        title: episode.title,
        duration_seconds: episode.duration,
        version: episode.chaptersVersion,
        format,
        chapters,
      });
    },
  );

  return server;
}
