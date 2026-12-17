import { describe, expect, it } from "vitest";
import { Client } from "@modelcontextprotocol/sdk/client/index.js";
import { StdioClientTransport } from "@modelcontextprotocol/sdk/client/stdio.js";

describe("stdio entry point (Claude Desktop)", () => {
  it("serves the same tools when started as a local process", async () => {
    const client = new Client({ name: "test", version: "1.0.0" });
    await client.connect(new StdioClientTransport({ command: "npx", args: ["tsx", "src/stdio.ts"] }));
    const result = (await client.callTool({ name: "search_episodes", arguments: { query: "4c coding agent" } })) as any;
    expect(result.structuredContent.results[0].title).toBe("4c – Coding agent the details we skipped");
    await client.close();
  }, 20_000);
});
