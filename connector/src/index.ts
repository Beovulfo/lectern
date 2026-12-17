import { WebStandardStreamableHTTPServerTransport } from "@modelcontextprotocol/sdk/server/webStandardStreamableHttp.js";
import { createServer } from "./server";
import { sampleLibrary } from "./sample-data";

/**
 * The Worker's front door. Cloudflare calls `fetch` for every HTTP request.
 *
 * - POST /mcp  is the MCP endpoint (Streamable HTTP). ChatGPT, Claude and Gemini all speak it.
 * - GET  /     is a plain health check.
 *
 * Stateless: each request builds a fresh server and transport, so any Cloudflare machine can
 * answer any request and nothing is kept in memory between calls.
 *
 * Lesson 1 has no sign-in and serves sample data only. Never point it at real data before
 * lesson 3 adds OAuth.
 */
export default {
  async fetch(request: Request): Promise<Response> {
    const url = new URL(request.url);

    if (url.pathname === "/mcp") {
      const server = createServer(sampleLibrary());
      const transport = new WebStandardStreamableHTTPServerTransport({
        sessionIdGenerator: undefined, // stateless mode: no sessions to remember
        enableJsonResponse: true, // answer with plain JSON instead of an event stream
      });
      await server.connect(transport);
      return transport.handleRequest(request);
    }

    if (url.pathname === "/") {
      return new Response("Lectern connector is running. MCP endpoint: /mcp\n");
    }

    return new Response("Not found\n", { status: 404 });
  },
} satisfies ExportedHandler;
