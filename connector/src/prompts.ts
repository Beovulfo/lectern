import type { McpServer } from "@modelcontextprotocol/sdk/server/mcp.js";
import { z } from "zod";

/**
 * Lesson 5: MCP prompts. A prompt is a ready-made request the person picks from a menu in their AI
 * app (in Claude: the + button, then Lectern). Instead of copying a prompt from the README, they
 * pick "Create from…" and give a source.
 *
 * Not every app shows MCP prompts (ChatGPT doesn't), so the same text is also a read-only tool,
 * create_from_recipe, that the AI can fetch when the person asks for a study podcast.
 */

export function createFromPrompt(source: string, language?: string): string {
  const lang = language ? ` Write it in ${language}.` : " Write it in the language of the source.";
  return `Turn this into a short podcast series for me to study in Lectern: ${source}

Read all of it first.${lang} Split it into small chapters of 5 to 10 minutes, one topic each, in order. Keep it concise and engaging, as a conversation I can follow while walking or driving. Start each chapter with what it covers and end with a quick recap.

Deliver everything as one zip file I can unzip into a folder and add to Lectern:
- Each chapter as an audio file numbered in order: "01 Basics.m4a", "02 ...".
- Next to each, its timed transcript as WebVTT with the same name: "01 Basics.vtt".
- Next to each, its topics as WebVTT named like the audio with ".chapters.vtt" ("01 Basics.chapters.vtt"): one cue per topic, each starting where the topic starts, with a short title (2 to 6 words).
- A square cover image for the series, "cover.png", about 1024 x 1024: simple, bold, readable as a small icon, no small text.

If you can't make audio yourself, say so first, then give me everything else in the zip (transcripts written as the script of each chapter, topics and cover), so I can make the audio with a voice tool and keep the same file names.`;
}

const source = z.string().min(1).describe("What to learn from: a web link, an attached PDF or file, or a topic.");
const language = z.string().optional().describe('Language for the episodes, such as "Spanish". Default: the source\'s.');

export function registerPrompts(server: McpServer): void {
  server.registerPrompt(
    "create_from",
    {
      title: "Create a study podcast from…",
      description: "Turns a link, a PDF or any source into a study podcast series for Lectern, with transcripts, topics and a cover.",
      argsSchema: { source, language },
    },
    ({ source, language }) => ({
      messages: [{ role: "user", content: { type: "text", text: createFromPrompt(source, language) } }],
    }),
  );

  server.registerTool(
    "create_from_recipe",
    {
      title: "How to make a study podcast for Lectern",
      description:
        "Use this when the user asks to make a study podcast, course or episodes for Lectern from a link, PDF or topic. " +
        "Returns the exact instructions and file layout Lectern expects (audio, .vtt transcripts, .chapters.vtt topics, cover.png). Follow them.",
      inputSchema: { source, language },
      annotations: { readOnlyHint: true, destructiveHint: false, openWorldHint: false },
    },
    async ({ source, language }) => ({ content: [{ type: "text", text: createFromPrompt(source, language) }] }),
  );
}
