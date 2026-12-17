import { StdioServerTransport } from "@modelcontextprotocol/sdk/server/stdio.js";
import { createServer } from "./server";
import { sampleLibrary } from "./sample-data";

/**
 * The same server over stdio instead of HTTP, for desktop apps that start MCP servers
 * themselves (Claude Desktop's "local MCP servers"). The app launches this process and talks
 * to it through stdin and stdout, so nothing listens on the network.
 *
 * Only the transport differs from src/index.ts: the tools are identical. That's the point of
 * MCP: one server, many ways to reach it.
 */
const server = createServer(sampleLibrary());
await server.connect(new StdioServerTransport());
// stdout carries MCP messages, so anything for people goes to stderr.
console.error("Lectern connector (sample data) is running on stdio.");
