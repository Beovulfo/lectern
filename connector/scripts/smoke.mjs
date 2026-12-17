// Signs in and talks to a running connector exactly like an AI app would:
// app account + pairing code -> register -> authorize -> token -> MCP tools.
// Usage: npm run dev   (one terminal), then   npm run smoke [-- https://your-worker.workers.dev/mcp]
import { Client } from "@modelcontextprotocol/sdk/client/index.js";
import { StreamableHTTPClientTransport } from "@modelcontextprotocol/sdk/client/streamableHttp.js";

const mcpUrl = new URL(process.argv[2] ?? "http://localhost:8787/mcp");
const origin = mcpUrl.origin;
const redirect = "https://claude.ai/api/mcp/auth_callback";
const b64url = (bytes) => Buffer.from(bytes).toString("base64url");
const post = (path, body, headers = {}) => fetch(`${origin}${path}`, { method: "POST", body, headers, redirect: "manual" });

// 1. What Lectern does on the iPhone: an account, then a pairing code.
const account = await (await post("/app/account")).json();
const device = { authorization: `Bearer ${account.account_id}.${account.device_secret}` };
const { code } = await (await post("/app/pairing-code", undefined, device)).json();
console.log("Pairing code from 'Lectern':", code);
// A new account is empty: share one small playlist, as "Share with AI" does.
const shared = await fetch(`${origin}/app/playlists/pl_smoke`, {
  method: "PUT", headers: { ...device, "content-type": "application/json" },
  body: JSON.stringify({ name: "4 – Putting it together the coding agent", episodes: [{
    id: "pl_smoke:4c.mp3", title: "4c – Coding agent the details we skipped", duration: 1092,
    transcript: [{ start: 0, end: 41, text: "Welcome back. Today we go back for the details we skipped." }],
  }] }),
});
console.log("Shared a playlist:", shared.status, JSON.stringify(await shared.json()));

// 2. What Claude does: register, open the sign-in page (PKCE), submit the code, get tokens.
const client = await (await post("/oauth/register", JSON.stringify({
  client_name: "Lectern smoke test", redirect_uris: [redirect], token_endpoint_auth_method: "none",
  grant_types: ["authorization_code", "refresh_token"], response_types: ["code"],
}), { "content-type": "application/json" })).json();
const verifier = b64url(crypto.getRandomValues(new Uint8Array(32)));
const challenge = b64url(new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(verifier))));
const query = new URLSearchParams({
  response_type: "code", client_id: client.client_id, redirect_uri: redirect, scope: "lectern.read lectern.write offline_access",
  state: "smoke", code_challenge: challenge, code_challenge_method: "S256", resource: mcpUrl.href,
});
const page = await fetch(`${origin}/authorize?${query}`);
const handle = (await page.text()).match(/name="handle" value="([^"]+)"/)?.[1];
const cookie = (page.headers.get("set-cookie") ?? "").split(";")[0];
const approved = await post("/authorize", new URLSearchParams({ handle, code, write: "1", decision: "approve" }), {
  "content-type": "application/x-www-form-urlencoded", cookie,
});
const authCode = new URL(approved.headers.get("location")).searchParams.get("code");
const tokens = await (await post("/oauth/token", new URLSearchParams({
  grant_type: "authorization_code", code: authCode, redirect_uri: redirect, client_id: client.client_id,
  code_verifier: verifier, resource: mcpUrl.href,
}), { "content-type": "application/x-www-form-urlencoded" })).json();
console.log("Signed in. Scopes:", tokens.scope);

// 3. MCP with the token.
const mcp = new Client({ name: "lectern-smoke", version: "1.0.0" });
await mcp.connect(new StreamableHTTPClientTransport(mcpUrl, { requestInit: { headers: { authorization: `Bearer ${tokens.access_token}` } } }));
const { tools } = await mcp.listTools();
console.log("Tools:", tools.map((t) => t.name).join(", "));
const search = await mcp.callTool({ name: "search_episodes", arguments: { query: "4c – Coding agent the details we skipped" } });
const hit = search.structuredContent.results[0];
console.log("Found:", hit.title, "in", hit.playlist);
const transcript = await mcp.callTool({ name: "get_transcript", arguments: { episode_id: hit.episode_id } });
console.log("Transcript starts:", transcript.content[0].text.split("\n")[2]);
const anonymous = await fetch(mcpUrl, { method: "POST", headers: { "content-type": "application/json" }, body: "{}" });
console.log("Without a token:", anonymous.status, anonymous.status === 401 ? "(refused, as it should be)" : "(UNEXPECTED)");
await mcp.close();
const status = await (await fetch(`${origin}/app/status`, { headers: device })).json();
console.log("Status:", JSON.stringify(status));
const removed = await fetch(`${origin}/app/account`, { method: "DELETE", headers: device });
const after = await fetch(`${origin}/app/status`, { headers: device });
console.log("Deleted the account:", removed.status, "then status:", after.status, after.status === 401 ? "(gone, as it should be)" : "(UNEXPECTED)");
