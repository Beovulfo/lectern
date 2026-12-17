// Talks to a running connector like an AI app would: handshake, list tools, run the acceptance search.
// Usage: npm run dev   (in one terminal), then   npm run smoke [-- https://your-worker.workers.dev/mcp]
import { Client } from "@modelcontextprotocol/sdk/client/index.js";
import { StreamableHTTPClientTransport } from "@modelcontextprotocol/sdk/client/streamableHttp.js";

const url = new URL(process.argv[2] ?? "http://localhost:8787/mcp");
const client = new Client({ name: "lectern-smoke", version: "1.0.0" });
await client.connect(new StreamableHTTPClientTransport(url));

const { tools } = await client.listTools();
console.log("Tools:", tools.map((t) => t.name).join(", "));

const search = await client.callTool({
  name: "search_episodes",
  arguments: { query: "4c – Coding agent the details we skipped" },
});
const hit = search.structuredContent.results[0];
console.log("Found:", hit.title, "in", hit.playlist);

const transcript = await client.callTool({ name: "get_transcript", arguments: { episode_id: hit.episode_id } });
console.log("Transcript starts:", transcript.structuredContent.transcript.split("\n")[0]);
await client.close();
