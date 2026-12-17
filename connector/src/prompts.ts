import type { McpServer } from "@modelcontextprotocol/sdk/server/mcp.js";
import { z } from "zod";

/**
 * Lesson 5: MCP prompts. A prompt is a ready-made request the person picks from a menu in their AI
 * app (in Claude: the + button, then Lectern). Instead of copying a prompt from the README, they
 * pick "Create podcast from…" and give a source.
 *
 * Not every app shows MCP prompts (ChatGPT doesn't), so the same text is also a read-only tool,
 * create_podcast_from_recipe, that the AI can fetch when the person asks for a study podcast.
 */

export function createPodcastFromPrompt(source: string, language?: string): string {
  const lang = language ? ` Write and speak it in ${language}.` : " Use the language of the source.";
  // The README's study-podcast prompt (Toni's, proven in Claude), plus the cover and the download.
  return `Digest everything at ${source} and turn it into a short podcast series for me to study.${lang} Split it into small chapters of 5 to 10 minutes, one topic each, in order. Keep it concise and engaging, as a conversation I can follow while walking or driving. Start each chapter with what it covers and end with a quick recap.

Deliver everything as one zip file for me to download: each chapter as an audio file numbered in order (\`01 Basics.m4a\`, \`02 …\`), with a timed transcript next to it as a \`.vtt\` file with the same name (\`01 Basics.vtt\`). For each chapter, also give a list of its topics with their start times as a WebVTT file named like the audio with \`.chapters.vtt\` (\`01 Basics.chapters.vtt\`): one cue per topic, with a short title. Add a square cover image for the series as \`cover.png\` (1024 × 1024): simple, bold, readable as a small icon, no small text.

I'll unzip it into a folder and add the folder in Lectern.`;
}

const source = z.string().min(1).describe("What to learn from: a web link, an attached PDF or file, or a topic.");
const language = z.string().optional().describe('Language for the episodes, such as "Spanish". Default: the source\'s.');

export function registerPrompts(server: McpServer): void {
  server.registerPrompt(
    "create_podcast_from",
    {
      title: "Create podcast from…",
      description: "Turns a link, a PDF or any source into a study podcast series for Lectern, with transcripts, topics and a cover.",
      argsSchema: { source, language },
    },
    ({ source, language }) => ({
      messages: [{ role: "user", content: { type: "text", text: createPodcastFromPrompt(source, language) } }],
    }),
  );

  server.registerTool(
    "create_podcast_from_recipe",
    {
      title: "How to make a study podcast for Lectern",
      description:
        "Use this when the user asks to make a study podcast, course or episodes for Lectern from a link, PDF or topic. " +
        "Returns the exact instructions and file layout Lectern expects (audio, .vtt transcripts, .chapters.vtt topics, cover.png). Follow them.",
      inputSchema: { source, language },
      annotations: { readOnlyHint: true, destructiveHint: false, openWorldHint: false },
    },
    async ({ source, language }) => ({ content: [{ type: "text", text: createPodcastFromPrompt(source, language) }] }),
  );
}
