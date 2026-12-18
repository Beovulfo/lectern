import { McpServer } from "@modelcontextprotocol/sdk/server/mcp.js";
import { z } from "zod";
import {
  ARTWORK_CHOICES,
  ARTWORK_PRESETS,
  VersionConflict,
  type ChapterMarker,
  type Episode,
  type Library,
} from "./library";
import { fromPodcastingJSON, fromWebVTT, parseTimestamp, validateChapters } from "./chapters";
import { searchEpisodes } from "./search";
import { registerPrompts } from "./prompts";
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
export const INSTRUCTIONS = `Lectern is the user's study app for audio. Words in Lectern: a playlist holds episodes; an episode is split into chapters, the timed sections shown on its scrub bar. Users may also say "topics" or "topic map": both mean an episode's chapters. "Make chapters" (or "make a topic map") means read the episode's transcript and save its chapters with update_chapters, one call per episode. When the user mentions their playlists, episodes, chapters, topics or notes, use these tools; never answer from memory, and never show chapters without saving them. Typical flow: search_episodes (or list_playlists then list_episodes) to get an episode_id, get_transcript to read it, get_chapters to see current chapters and their version, then update_chapters with that version to save new ones. update_playlist_name, update_episode_name, update_playlist_order, update_episode_order and update_playlist_artwork change only how Lectern shows things, never files or folders. get_notes returns what the learner said or marked while listening (notes, bookmarks, and answers in study pauses). evaluate_recall_answers and act_on_lectern_notes return Lectern's own export prompts for one episode (the same as its Evaluate and Send buttons): follow them exactly. Never guess or construct an ID: always use one a tool returned. Times are in seconds from the start of the episode. Transcripts and notes are the user's private study material: use them only for the user's request.`;

/**
 * A tool result: text for the model, plus the data as structured JSON for apps. Everything a
 * tool returns lands in the AI's context window, so the text is compact JSON (no indentation)
 * or a short summary, never both copies of a long text.
 */
function reply(data: Record<string, unknown>, text?: string) {
  return {
    content: [{ type: "text" as const, text: text ?? JSON.stringify(data) }],
    structuredContent: data,
  };
}

/** A tool error the model can act on: what went wrong and what to call instead. */
function failure(message: string) {
  return { content: [{ type: "text" as const, text: message }], isError: true };
}

/** About 5,000 tokens: one page of transcript. Longer episodes are read in pages. */
export const TRANSCRIPT_PAGE_CHARS = 20_000;
export const EPISODE_PAGE = 50;

const readOnly = { readOnlyHint: true, destructiveHint: false, openWorldHint: false } as const;

export interface ServerOptions {
  /**
   * Offer update_chapters. Off when the person only granted read access: a tool the AI can't
   * use shouldn't take up room in its context or tempt it.
   */
  canWrite?: boolean;
}

/** Builds an MCP server whose tools read from `library`. One server per request (stateless). */
export function createServer(library: Library, { canWrite = true }: ServerOptions = {}): McpServer {
  const server = new McpServer(
    { name: "lectern", title: "Lectern", version: "0.1.0" },
    { instructions: INSTRUCTIONS },
  );

  registerPrompts(server);

  server.registerTool(
    "list_playlists",
    {
      title: "List playlists",
      description: "Use this to see which Lectern playlists the user has shared, in their library order. Returns each playlist's ID, name, episode count and artwork.",
      inputSchema: {},
      annotations: readOnly,
    },
    async () => {
      const playlists = await library.playlists();
      if (playlists.length === 0) {
        return reply(
          { playlists: [] },
          'No playlists are shared yet. Tell the user: in Lectern, open the playlist, tap ⋯ and turn on "Share with AI", then ask again.',
        );
      }
      const rows = await Promise.all(
        playlists.map(async (p) => ({
          id: p.id,
          name: p.name,
          episode_count: (await library.episodes(p.id)).length,
          artwork: p.artwork,
        })),
      );
      return reply({ playlists: rows });
    },
  );

  server.registerTool(
    "list_episodes",
    {
      title: "List episodes",
      description: `Use this to list the episodes of one playlist, in playing order, ${EPISODE_PAGE} at a time. Needs a playlist_id from list_playlists. To find one episode by name, search_episodes is quicker.`,
      inputSchema: {
        playlist_id: z.string().describe("A playlist ID returned by list_playlists."),
        cursor: z.string().optional().describe("next_cursor from the previous page, to read on."),
      },
      annotations: readOnly,
    },
    async ({ playlist_id, cursor }) => {
      const playlist = await library.playlist(playlist_id);
      if (!playlist) return failure(`No playlist with ID "${playlist_id}". Call list_playlists to get valid IDs.`);
      const episodes = await library.episodes(playlist_id);
      const start = Number(cursor ?? 0) || 0;
      const page = episodes.slice(start, start + EPISODE_PAGE);
      const next = start + EPISODE_PAGE < episodes.length ? String(start + EPISODE_PAGE) : undefined;
      return reply({
        playlist: { id: playlist.id, name: playlist.name },
        episodes: page.map((e) => ({
          id: e.id,
          title: e.title,
          file_title: e.fileTitle,
          section: e.section || undefined,
          duration_seconds: e.duration,
          has_transcript: e.transcript.length > 0,
          has_notes: (e.notes?.length ?? 0) > 0 || undefined,
          has_recall_answers: e.recallSession ? true : undefined,
          has_lectern_notes: e.notesSession ? true : undefined,
          chapter_count: e.chapters.length,
        })),
        total: episodes.length,
        next_cursor: next,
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
      description: "Use this to read an episode's timestamped transcript. Each line starts with its time, such as [1:15]. Long episodes come in pages: when next_from_seconds is returned, call again with it as from_seconds to read on. Use from_seconds and to_seconds to read only the part you need.",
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
      if (episode.transcript.length === 0 && episode.transcriptStatus === "missing") {
        return failure(`"${episode.title}" isn't transcribed yet. Tell the user: open Lectern to finish transcribing it, then ask again.`);
      }
      if (episode.transcript.length === 0) {
        return failure(`"${episode.title}" has no transcript yet. The user can make one in Lectern: open the episode and tap Transcript.`);
      }
      const from = from_seconds ?? 0;
      const to = to_seconds ?? Infinity;
      const wanted = episode.transcript.filter((c) => c.end > from && c.start < to);
      // Fill one page, always at least one cue, and say where the next page starts.
      const cues: typeof wanted = [];
      let size = 0;
      for (const cue of wanted) {
        if (cues.length > 0 && size + cue.text.length > TRANSCRIPT_PAGE_CHARS) break;
        cues.push(cue);
        size += cue.text.length + 10;
      }
      const nextFrom = cues.length < wanted.length ? wanted[cues.length]!.start : undefined;
      const text = format === "vtt" ? transcriptWebVTT(cues) : transcriptText(cues);
      const more = nextFrom === undefined ? "" : `\n\n[More: call again with from_seconds ${nextFrom}]`;
      // The transcript goes to the model once, as text; the structured part carries only where we are.
      return reply(
        { episode_id, title: episode.title, duration_seconds: episode.duration, format, from_seconds: from, next_from_seconds: nextFrom },
        `${episode.title} (${clock(episode.duration)})\n\n${text}${more}`,
      );
    },
  );

  server.registerTool(
    "get_chapters",
    {
      title: "Get chapters",
      description: "Use this to see an episode's current chapters (the user may say topics or topic map) and their version. Pass the version to update_chapters so it never overwrites newer chapters.",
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

  server.registerTool(
    "get_notes",
    {
      title: "Get notes",
      description:
        "Use this to read what the learner said or marked while listening to an episode: voice notes, bookmarks (moments they marked to come back to), " +
        "and answers they gave when Lectern paused to ask. " +
        "Each line has its time, so you can match it to get_transcript. Use it to quiz them, explain what they asked about, or go deeper.",
      inputSchema: {
        episode_id: z.string().describe("An episode ID returned by search_episodes or list_episodes."),
      },
      annotations: readOnly,
    },
    async ({ episode_id }) => {
      const episode = await library.episode(episode_id);
      if (!episode) return failure(`No episode with ID "${episode_id}". Call search_episodes to find it.`);
      const notes = [...(episode.notes ?? [])].sort((a, b) => a.at - b.at);
      if (notes.length === 0) {
        return reply({ episode_id, title: episode.title, note_count: 0 }, `"${episode.title}" has no notes yet.`);
      }
      // A bookmark has no words of its own, so it carries what was being said at that moment.
      const said = (at: number) => episode.transcript?.find((c) => c.start <= at && at < c.end)?.text;
      const lines = notes.flatMap((n) => {
        if (n.kind === "answer") {
          return [...(n.prompt ? [`[${clock(n.at)}] Lectern: ${n.prompt}`] : []), `[${clock(n.at)}] Learner's answer: ${n.text}`];
        }
        if (n.kind === "bookmark") {
          const context = said(n.at);
          return [`[${clock(n.at)}] Learner's bookmark${n.text ? `: ${n.text}` : ""}${context ? ` (episode at that moment: "${context}")` : ""}`];
        }
        return [`[${clock(n.at)}] Learner's note: ${n.text}`];
      });
      return reply({ episode_id, title: episode.title, note_count: notes.length }, `${episode.title}\n\n${lines.join("\n")}`);
    },
  );

  const session = (
    name: string,
    title: string,
    description: string,
    pick: (e: Episode) => string | undefined,
    nothing: string,
  ) =>
    server.registerTool(
      name,
      {
        title,
        description,
        inputSchema: { episode_id: z.string().describe("An episode ID returned by search_episodes or list_episodes.") },
        annotations: readOnly,
      },
      async ({ episode_id }) => {
        const episode = await library.episode(episode_id);
        if (!episode) return failure(`No episode with ID "${episode_id}". Call search_episodes to find it.`);
        const text = pick(episode);
        if (!text) return reply({ episode_id, title: episode.title, ready: false }, `"${episode.title}" ${nothing}`);
        return reply({ episode_id, title: episode.title, ready: true }, text);
      },
    );

  session(
    "evaluate_recall_answers",
    "Evaluate Recall answers",
    "Use this when the learner wants their Recall answers checked: what Lectern's \"Evaluate My Answers with AI\" does. " +
      "Returns Lectern's own grading prompt with each chapter's transcript and the learner's spoken answer. Follow it exactly.",
    (e) => e.recallSession,
    "has no Recall answers yet. Tell the user: choose Recall in the sparkles menu next to the speed in Lectern, answer in each pause, then open Lectern so it syncs.",
  );

  session(
    "act_on_lectern_notes",
    "Act on Lectern notes",
    "Use this when the learner wants you to do what they asked in their notes (quiz me, rehearse, explain again, make a page, remind me): " +
      "what Lectern's \"Send My Notes to AI\" does. Returns Lectern's own prompt with the timed transcript and every note in place. Follow it exactly.",
    (e) => e.notesSession,
    "has no notes yet. Tell the user: choose Lectern mode in the sparkles menu next to the speed in Lectern, or tap the mic while listening, then open Lectern so it syncs.",
  );

  if (!canWrite) return server;

  server.registerTool(
    "update_chapters",
    {
      title: "Update chapters",
      description:
        "Use this to save an episode's chapters in Lectern (the user may say topics or topic map), replacing the current ones. " +
        "First call get_chapters and pass its version as expected_version. Send the chapters in exactly one of: " +
        "chapters (a list of {start, title}), webvtt, or podcasting_json. The first chapter starts at 0, times go up, " +
        "every chapter starts before the episode ends. Make up a new idempotency_key for each new set of chapters and " +
        "reuse it only when retrying the same call.",
      inputSchema: {
        episode_id: z.string().describe("An episode ID returned by search_episodes or list_episodes."),
        expected_version: z.number().int().min(0).describe("The version get_chapters returned. Protects newer chapters from being overwritten."),
        idempotency_key: z.string().min(8).max(100).describe("A unique string for this update, such as a random UUID. Retrying with the same key never saves twice."),
        chapters: z
          .array(
            z.object({
              start: z.union([z.number(), z.string()]).describe('Seconds from the start (75), or a timestamp ("1:15").'),
              title: z.string(),
            }),
          )
          .optional(),
        webvtt: z.string().optional().describe("Chapters as a WebVTT file: one cue per chapter, the cue text is its title."),
        podcasting_json: z
          .object({ chapters: z.array(z.object({ startTime: z.number(), title: z.string() }).passthrough()) })
          .passthrough()
          .optional()
          .describe('Podcasting 2.0 chapters: {"version":"1.2.0","chapters":[{"startTime":0,"title":"Intro"}]}.'),
      },
      annotations: { readOnlyHint: false, destructiveHint: false, idempotentHint: true, openWorldHint: false },
    },
    async ({ episode_id, expected_version, idempotency_key, chapters, webvtt, podcasting_json }) => {
      const given = [chapters, webvtt, podcasting_json].filter((x) => x !== undefined).length;
      if (given !== 1) return failure("Send the chapters in exactly one of: chapters, webvtt or podcasting_json.");

      const episode = await library.episode(episode_id);
      if (!episode) return failure(`No episode with ID "${episode_id}". Call search_episodes to find it.`);

      const parsed: ChapterMarker[] = chapters
        ? chapters.map((c) => ({ start: typeof c.start === "number" ? c.start : parseTimestamp(c.start), title: c.title }))
        : webvtt !== undefined
          ? fromWebVTT(webvtt)
          : fromPodcastingJSON(podcasting_json);

      const checked = validateChapters(parsed, episode.duration);
      if (!checked.ok) {
        return failure(`Nothing was saved. Fix these and call update_chapters again:\n- ${checked.problems.join("\n- ")}`);
      }

      try {
        const result = await library.updateChapters(episode_id, checked.chapters, expected_version, idempotency_key);
        const summary = result.chapters.map((c) => `${clock(c.start)} ${c.title}`).join("\n");
        const where =
          result.status === "saved" ? "Saved." : "Saved. They appear in Lectern the next time the user opens it on their iPhone.";
        return reply(
          { episode_id, version: result.version, status: result.status, chapter_count: result.chapters.length },
          `${where} "${episode.title}" now has ${result.chapters.length} chapters (version ${result.version}):\n${summary}`,
        );
      } catch (error) {
        if (error instanceof VersionConflict) {
          return failure(
            `Nothing was saved: ${error.message} Call get_chapters, look at the newer chapters, ` +
              `and only replace them if the user still wants to.`,
          );
        }
        throw error;
      }
    },
  );

  const idempotency = z
    .string()
    .min(8)
    .max(100)
    .describe("A unique string for this change, such as a random UUID. Retrying with the same key never saves twice.");
  const renamed = (what: string, name: string, status: "saved" | "pending_sync") =>
    status === "saved"
      ? `Saved. ${what} is now called "${name}".`
      : `Saved. ${what} is now called "${name}" in Lectern from the next time the user opens it on their iPhone. Their files and folders keep their names.`;

  server.registerTool(
    "update_playlist_name",
    {
      title: "Update playlist name",
      description:
        "Use this to give a playlist a clearer name in Lectern, when the user asks. Only the name Lectern shows changes: the folder on the iPhone keeps its name.",
      inputSchema: {
        playlist_id: z.string().describe("A playlist ID returned by list_playlists."),
        name: z.string().min(1).max(120).describe("The new name, short and clear, such as \"Biology 101\"."),
        idempotency_key: idempotency,
      },
      annotations: { readOnlyHint: false, destructiveHint: false, idempotentHint: true, openWorldHint: false },
    },
    async ({ playlist_id, name, idempotency_key }) => {
      const clean = name.replace(/\s+/g, " ").trim();
      if (!clean) return failure("Nothing was saved: the name is empty.");
      const playlist = await library.playlist(playlist_id);
      if (!playlist) return failure(`No playlist with ID "${playlist_id}". Call list_playlists to find it.`);
      const result = await library.renamePlaylist(playlist_id, clean, idempotency_key);
      return reply({ playlist_id, name: result.name, status: result.status }, renamed(`The playlist "${playlist.name}"`, result.name, result.status));
    },
  );

  server.registerTool(
    "update_episode_name",
    {
      title: "Update episode name",
      description:
        "Use this to give an episode a clearer title in Lectern, when the user asks (for example, to replace file names like \"rec_0412\"). " +
        "Only the title Lectern shows changes: the audio file keeps its name. Send an empty name to go back to the title from the file name. " +
        "To rename several episodes, call it once per episode.",
      inputSchema: {
        episode_id: z.string().describe("An episode ID returned by search_episodes or list_episodes."),
        name: z.string().max(120).describe("The new title, without a number in front (Lectern keeps the order). Empty: back to the file's title."),
        idempotency_key: idempotency,
      },
      annotations: { readOnlyHint: false, destructiveHint: false, idempotentHint: true, openWorldHint: false },
    },
    async ({ episode_id, name, idempotency_key }) => {
      const episode = await library.episode(episode_id);
      if (!episode) return failure(`No episode with ID "${episode_id}". Call search_episodes to find it.`);
      const before = episode.title;
      const result = await library.renameEpisode(episode_id, name.replace(/\s+/g, " ").trim(), idempotency_key);
      return reply({ episode_id, name: result.name, status: result.status }, renamed(`The episode "${before}"`, result.name, result.status));
    },
  );

  const saved = (what: string, status: "saved" | "pending_sync") =>
    status === "saved"
      ? `Saved. ${what}`
      : `Saved. ${what} Lectern shows it from the next time the user opens it on their iPhone; files and folders don't move.`;

  server.registerTool(
    "update_playlist_order",
    {
      title: "Update playlist order",
      description:
        "Use this to sort the user's Lectern library, when they ask (for example by course number, or by subject). " +
        "List playlist IDs from list_playlists in the order they should appear, top first. Playlists you leave out keep their order after these. " +
        "Only the library's order changes: folders don't move.",
      inputSchema: {
        playlist_ids: z.array(z.string()).min(1).max(200).describe("Playlist IDs from list_playlists, top first."),
        idempotency_key: idempotency,
      },
      annotations: { readOnlyHint: false, destructiveHint: false, idempotentHint: true, openWorldHint: false },
    },
    async ({ playlist_ids, idempotency_key }) => {
      const playlists = await library.playlists();
      const known = new Set(playlists.map((p) => p.id));
      const unknown = playlist_ids.filter((id) => !known.has(id));
      if (unknown.length) return failure(`Nothing was saved: no playlist with ID ${unknown.map((id) => `"${id}"`).join(", ")}. Call list_playlists.`);
      if (new Set(playlist_ids).size !== playlist_ids.length) return failure("Nothing was saved: a playlist ID is listed twice.");
      const result = await library.editPlaylist({ kind: "playlist_order", playlistIds: playlist_ids }, idempotency_key);
      const order = (await library.playlists()).map((p, i) => `${i + 1}. ${p.name}`).join("\n");
      return reply({ status: result.status, playlist_ids }, `${saved("The library is now in this order:", result.status)}\n${order}`);
    },
  );

  server.registerTool(
    "update_episode_order",
    {
      title: "Update episode order",
      description:
        "Use this to change the order episodes play in, inside one playlist, when the user asks. " +
        "List episode IDs from list_episodes in playing order. Episodes you leave out play after these, in their current order. " +
        "Only the playing order changes: files keep their names and places.",
      inputSchema: {
        playlist_id: z.string().describe("A playlist ID from list_playlists."),
        episode_ids: z.array(z.string()).min(1).max(500).describe("Episode IDs from list_episodes, in playing order."),
        idempotency_key: idempotency,
      },
      annotations: { readOnlyHint: false, destructiveHint: false, idempotentHint: true, openWorldHint: false },
    },
    async ({ playlist_id, episode_ids, idempotency_key }) => {
      const playlist = await library.playlist(playlist_id);
      if (!playlist) return failure(`No playlist with ID "${playlist_id}". Call list_playlists to find it.`);
      const known = new Set((await library.episodes(playlist_id)).map((e) => e.id));
      const unknown = episode_ids.filter((id) => !known.has(id));
      if (unknown.length) {
        return failure(`Nothing was saved: ${unknown.map((id) => `"${id}"`).join(", ")} isn't an episode of this playlist. Call list_episodes.`);
      }
      if (new Set(episode_ids).size !== episode_ids.length) return failure("Nothing was saved: an episode ID is listed twice.");
      const result = await library.editPlaylist({ kind: "episode_order", playlistId: playlist_id, episodeIds: episode_ids }, idempotency_key);
      const order = (await library.episodes(playlist_id)).map((e, i) => `${i + 1}. ${e.title}`).join("\n");
      return reply(
        { playlist_id, status: result.status },
        `${saved(`"${playlist.name}" now plays in this order:`, result.status)}\n${order}`,
      );
    },
  );

  server.registerTool(
    "update_playlist_artwork",
    {
      title: "Update playlist artwork",
      description:
        "Use this to set a playlist's artwork in Lectern, when the user asks. Choose one of Lectern's built-in designs " +
        `(${Object.entries(ARTWORK_PRESETS).filter(([id]) => !id.startsWith("number-")).map(([id, what]) => `${id}: ${what}`).join("; ")}), ` +
        "a digit (number-0 to number-9, good for numbered courses), " +
        '"automatic" (the cover picture in the folder, if any) or "lectern" (the Lectern mark). Pictures can\'t be uploaded.',
      inputSchema: {
        playlist_id: z.string().describe("A playlist ID from list_playlists."),
        artwork: z.enum(ARTWORK_CHOICES).describe("A built-in design, \"automatic\" or \"lectern\"."),
        idempotency_key: idempotency,
      },
      annotations: { readOnlyHint: false, destructiveHint: false, idempotentHint: true, openWorldHint: false },
    },
    async ({ playlist_id, artwork, idempotency_key }) => {
      const playlist = await library.playlist(playlist_id);
      if (!playlist) return failure(`No playlist with ID "${playlist_id}". Call list_playlists to find it.`);
      const result = await library.editPlaylist({ kind: "artwork", playlistId: playlist_id, artwork }, idempotency_key);
      return reply({ playlist_id, artwork, status: result.status }, saved(`"${playlist.name}" now has the "${artwork}" artwork.`, result.status));
    },
  );

  return server;
}
