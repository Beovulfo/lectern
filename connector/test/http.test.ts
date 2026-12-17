import { describe, expect, it } from "vitest";
import worker from "../src/index";

/** Sends one JSON-RPC message to the Worker exactly as ChatGPT or Claude would. */
async function post(body: unknown) {
  const request = new Request("https://connector.example/mcp", {
    method: "POST",
    headers: { "content-type": "application/json", accept: "application/json, text/event-stream" },
    body: JSON.stringify(body),
  });
  return worker.fetch(request);
}

describe("Worker over HTTP", () => {
  it("answers the MCP handshake", async () => {
    const response = await post({
      jsonrpc: "2.0",
      id: 1,
      method: "initialize",
      params: { protocolVersion: "2025-06-18", capabilities: {}, clientInfo: { name: "curl", version: "1" } },
    });
    expect(response.status).toBe(200);
    const json: any = await response.json();
    expect(json.result.serverInfo.name).toBe("lectern");
    expect(json.result.capabilities.tools).toBeDefined();
  });

  it("calls a tool in one request (stateless)", async () => {
    const response = await post({
      jsonrpc: "2.0",
      id: 2,
      method: "tools/call",
      params: { name: "search_episodes", arguments: { query: "details we skipped" } },
    });
    const json: any = await response.json();
    expect(json.result.structuredContent.results[0].episode_id).toBe(
      "pl_coding_agent:4c - Coding agent the details we skipped.mp3",
    );
  });

  it("has a health check and nothing else", async () => {
    expect((await worker.fetch(new Request("https://connector.example/"))).status).toBe(200);
    expect((await worker.fetch(new Request("https://connector.example/secret"))).status).toBe(404);
  });
});
