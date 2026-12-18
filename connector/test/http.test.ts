import { beforeEach, describe, expect, it } from "vitest";
import worker, { type Env } from "../src/index";
import { MemoryKV } from "./kv";
import { FakeAccounts, sampleUpload, TEST_SECRET } from "./fake-accounts";

/**
 * The whole sign-in, as Claude or ChatGPT does it, against the real Worker code:
 * discovery -> register -> authorize (pairing code) -> token -> MCP calls.
 */

const ORIGIN = "https://connector.example";
const REDIRECT = "https://claude.ai/api/mcp/auth_callback";

let kv: MemoryKV;
let accounts: FakeAccounts;
const env = () => ({ OAUTH_KV: kv, ACCOUNTS: accounts, ENCRYPTION_KEY: TEST_SECRET }) as unknown as Env;
const ctx = () => ({ waitUntil() {}, passThroughOnException() {}, props: {} }) as unknown as ExecutionContext;
const send = (path: string, init: RequestInit = {}) => worker.fetch(new Request(`${ORIGIN}${path}`, init), env(), ctx());

function base64url(bytes: ArrayBuffer | Uint8Array): string {
  const data = bytes instanceof Uint8Array ? bytes : new Uint8Array(bytes);
  return btoa(String.fromCharCode(...data)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

/** What the Lectern app does: make an account, then ask for a pairing code. */
async function newAccountAndCode() {
  const account: any = await (await send("/app/account", { method: "POST" })).json();
  const auth = { authorization: `Bearer ${account.account_id}.${account.device_secret}` };
  const pairing: any = await (await send("/app/pairing-code", { method: "POST", headers: auth })).json();
  return { accountId: account.account_id as string, code: pairing.code as string, auth };
}

/** What "Share with AI" does: upload the sample coding-agent playlist. */
async function share(auth: Record<string, string>) {
  return send("/app/playlists/pl_coding_agent", {
    method: "PUT",
    headers: { ...auth, "content-type": "application/json" },
    body: JSON.stringify(await sampleUpload()),
  });
}

/** What the AI app does, up to the sign-in page. Returns what it needs to finish. */
async function startSignIn(
  scope = "lectern.read lectern.write offline_access",
  clientName = "Claude",
  redirect = REDIRECT,
) {
  const client: any = await (
    await send("/oauth/register", {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({
        client_name: clientName,
        redirect_uris: [redirect],
        token_endpoint_auth_method: "none",
        grant_types: ["authorization_code", "refresh_token"],
        response_types: ["code"],
      }),
    })
  ).json();
  const verifier = base64url(crypto.getRandomValues(new Uint8Array(32)));
  const challenge = base64url(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(verifier)));
  const query = new URLSearchParams({
    response_type: "code",
    client_id: client.client_id,
    redirect_uri: redirect,
    scope,
    state: "state-123",
    code_challenge: challenge,
    code_challenge_method: "S256",
    resource: `${ORIGIN}/mcp`,
  });
  const page = await send(`/authorize?${query}`);
  const html = await page.text();
  const handle = html.match(/name="handle" value="([^"]+)"/)?.[1] ?? "";
  const cookie = (page.headers.get("set-cookie") ?? "").split(";")[0]!;
  return { client, redirect, verifier, page, html, handle, cookie };
}

async function submitCode(signIn: Awaited<ReturnType<typeof startSignIn>>, code: string, write = true) {
  const form = new URLSearchParams({ handle: signIn.handle, code, decision: "approve" });
  if (write) form.set("write", "1");
  return send("/authorize", {
    method: "POST",
    headers: { "content-type": "application/x-www-form-urlencoded", cookie: signIn.cookie, "cf-connecting-ip": "203.0.113.9" },
    body: form,
  });
}

async function exchange(signIn: Awaited<ReturnType<typeof startSignIn>>, location: string) {
  const code = new URL(location).searchParams.get("code")!;
  const response = await send("/oauth/token", {
    method: "POST",
    headers: { "content-type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "authorization_code",
      code,
      redirect_uri: signIn.redirect,
      client_id: signIn.client.client_id,
      code_verifier: signIn.verifier,
      resource: `${ORIGIN}/mcp`,
    }),
  });
  return (await response.json()) as any;
}

/** Signs in all the way and returns an access token. */
async function signedIn(write = true, shared = true) {
  const { accountId, code, auth } = await newAccountAndCode();
  if (shared) expect((await share(auth)).status).toBe(200);
  const signIn = await startSignIn();
  const approved = await submitCode(signIn, code, write);
  const tokens = await exchange(signIn, approved.headers.get("location")!);
  return { accountId, tokens, auth };
}

async function callTool(token: string, name: string, args: Record<string, unknown>): Promise<any> {
  return (await mcp(token, "tools/call", { name, arguments: args })).json();
}

async function mcp(token: string | undefined, method: string, params: unknown = {}) {
  return send("/mcp", {
    method: "POST",
    headers: {
      "content-type": "application/json",
      accept: "application/json, text/event-stream",
      ...(token ? { authorization: `Bearer ${token}` } : {}),
    },
    body: JSON.stringify({ jsonrpc: "2.0", id: 1, method, params }),
  });
}

beforeEach(() => {
  kv = new MemoryKV();
  accounts = new FakeAccounts();
});

describe("public endpoints hold no personal data", () => {
  it("has a health check and nothing else", async () => {
    expect((await send("/")).status).toBe(200);
    expect((await send("/secret")).status).toBe(404);
  });

  it("refuses MCP without a token, and says where to sign in", async () => {
    const response = await mcp(undefined, "tools/list");
    expect(response.status).toBe(401);
    expect(response.headers.get("www-authenticate")).toContain(
      `resource_metadata="${ORIGIN}/.well-known/oauth-protected-resource/mcp"`,
    );
  });

  it("publishes OAuth discovery metadata", async () => {
    const resource: any = await (await send("/.well-known/oauth-protected-resource/mcp")).json();
    expect(resource.resource).toBe(`${ORIGIN}/mcp`);
    expect(resource.scopes_supported).toEqual(["lectern.read"]);
    const server: any = await (await send("/.well-known/oauth-authorization-server")).json();
    expect(server.authorization_endpoint).toBe(`${ORIGIN}/authorize`);
    expect(server.registration_endpoint).toBe(`${ORIGIN}/oauth/register`);
    expect(server.code_challenge_methods_supported).toContain("S256");
  });

  it("only gives pairing codes to the app that owns the account", async () => {
    expect((await send("/app/pairing-code", { method: "POST" })).status).toBe(401);
    const { accountId } = await newAccountAndCode();
    const forged = { authorization: `Bearer ${accountId}.not-the-secret` };
    expect((await send("/app/pairing-code", { method: "POST", headers: forged })).status).toBe(401);
  });

  it("stores no readable secrets or codes", async () => {
    const { code } = await newAccountAndCode();
    const everything = kv.keys().join(" ");
    expect(everything).not.toContain(code);
  });
});

describe("signing in with a pairing code", () => {
  it("shows the sign-in page with the app's name and where access goes", async () => {
    const signIn = await startSignIn();
    expect(signIn.page.status).toBe(200);
    expect(signIn.html).toContain("Connect Claude to Lectern");
    expect(signIn.html).toContain("claude.ai");
    expect(signIn.handle).not.toBe("");
  });

  it("goes all the way to working MCP calls with read and write", async () => {
    const { tokens } = await signedIn(true);
    expect(tokens.access_token).toBeTruthy();
    expect(tokens.refresh_token).toBeTruthy();
    expect(tokens.scope.split(" ")).toEqual(expect.arrayContaining(["lectern.read", "lectern.write"]));

    const list: any = await (await mcp(tokens.access_token, "tools/list")).json();
    expect(list.result.tools.map((t: any) => t.name)).toContain("update_chapters");
    const search: any = await (
      await mcp(tokens.access_token, "tools/call", { name: "search_episodes", arguments: { query: "4c" } })
    ).json();
    expect(search.result.structuredContent.results[0].title).toBe("4c – Coding agent the details we skipped");
  });

  it("read-only access hides update_chapters", async () => {
    const { tokens } = await signedIn(false);
    expect(tokens.scope).not.toContain("lectern.write");
    const list: any = await (await mcp(tokens.access_token, "tools/list")).json();
    expect(list.result.tools.map((t: any) => t.name)).not.toContain("update_chapters");
    expect(list.result.tools.map((t: any) => t.name)).not.toContain("update_episode_name");
    expect(list.result.tools.map((t: any) => t.name)).not.toContain("update_playlist_name");
    const write: any = await (
      await mcp(tokens.access_token, "tools/call", { name: "update_chapters", arguments: {} })
    ).json();
    expect(write.error ?? write.result?.isError).toBeTruthy();
  });

  it("a code works only once", async () => {
    const { code } = await newAccountAndCode();
    const first = await startSignIn();
    expect((await submitCode(first, code)).status).toBe(302);
    const second = await startSignIn();
    expect((await submitCode(second, code)).status).toBe(400);
  });

  it("a wrong code saves nothing, and too many wrong codes lock the door", async () => {
    await newAccountAndCode();
    const signIn = await startSignIn();
    const wrong = await submitCode(signIn, "000000");
    expect(wrong.status).toBe(400);
    expect(await wrong.text()).toContain("That code didn't work");
    for (let i = 0; i < 9; i++) await submitCode(signIn, "000000");
    expect((await submitCode(signIn, "000000")).status).toBe(429);
  });

  it("each account sees only its own library", async () => {
    const a = await signedIn(true);
    const b = await signedIn(true);
    expect(a.accountId).not.toBe(b.accountId);
    const id = "pl_coding_agent:4c - Coding agent the details we skipped.mp3";
    await mcp(a.tokens.access_token, "tools/call", {
      name: "update_chapters",
      arguments: { episode_id: id, expected_version: 0, idempotency_key: "isolation-1", chapters: [{ start: 0, title: "A's" }] },
    });
    const forA: any = await (await mcp(a.tokens.access_token, "tools/call", { name: "get_chapters", arguments: { episode_id: id } })).json();
    const forB: any = await (await mcp(b.tokens.access_token, "tools/call", { name: "get_chapters", arguments: { episode_id: id } })).json();
    expect(forA.result.structuredContent.version).toBe(1);
    expect(forB.result.structuredContent.version).toBe(0);
  });

  it("refuses a made-up token", async () => {
    expect((await mcp("fake:token:value", "tools/list")).status).toBe(401);
  });
});

describe("the Lectern app and the AI, together (lesson 4)", () => {
  const EP = "pl_coding_agent:4c - Coding agent the details we skipped.mp3";

  it("pairs a Codex loopback client and delivers its approved rename on the next sync", async () => {
    const { auth, code } = await newAccountAndCode();
    expect((await share(auth)).status).toBe(200);
    // Codex requests the advertised resource scope plus offline access at registration.
    const login = await startSignIn("lectern.read offline_access", "Codex", "http://127.0.0.1:44363/callback");
    expect(login.html).toContain("app on this computer");
    expect(login.html).toContain("playlist and episode names");
    const approved = await submitCode(login, code, true);
    const { access_token: token } = await exchange(login, approved.headers.get("location")!);
    const list = await callTool(token, "list_playlists", {});
    const playlist = list.result.structuredContent.playlists[0];
    expect(playlist.id).toBe("pl_coding_agent");
    const chapters = await callTool(token, "get_chapters", { episode_id: EP });
    expect(chapters.result.structuredContent.episode_id).toBe(EP);
    const transcript = await callTool(token, "get_transcript", { episode_id: EP });
    expect(transcript.result.content[0].text).toContain("Welcome back");
    const recipe = await callTool(token, "create_podcast_from_recipe", { source: "photosynthesis" });
    expect(recipe.result.content[0].text).toContain("photosynthesis");
    await callTool(token, "update_playlist_name", {
      playlist_id: playlist.id, name: "Demo Codex", idempotency_key: "codex-demo-test",
    });
    const pending: any = await (await send("/app/changes", { headers: auth })).json();
    expect(pending.renames).toMatchObject([{ kind: "playlist", playlist_id: playlist.id, name: "Demo Codex" }]);
  });

  it("tells the AI how to share when nothing is shared yet", async () => {
    const { tokens } = await signedIn(true, false);
    const list = await callTool(tokens.access_token, "list_playlists", {});
    expect(list.result.content[0].text).toContain("Share with AI");
  });

  it("uploads need the app's own credentials", async () => {
    const response = await send("/app/playlists/pl_coding_agent", { method: "PUT", body: "{}" });
    expect(response.status).toBe(401);
  });

  it("reports what's shared and how much of the cap it uses", async () => {
    const { auth } = await signedIn();
    const status: any = await (await send("/app/status", { headers: auth })).json();
    expect(status.playlists[0]).toMatchObject({ id: "pl_coding_agent", episodes: 3 });
    expect(status.quota_bytes).toBe(5 * 1024 * 1024);
    expect(status.used_bytes).toBeGreaterThan(0);
  });

  it("the AI's chapters reach the phone, and are deleted once applied", async () => {
    const { tokens, auth } = await signedIn();
    const saved = await callTool(tokens.access_token, "update_chapters", {
      episode_id: EP,
      expected_version: 0,
      idempotency_key: "acceptance-1",
      chapters: [
        { start: 0, title: "Why go back" },
        { start: "1:58", title: "When to stop" },
      ],
    });
    expect(saved.result.content[0].text).toContain("next time the user opens it");

    const pending: any = await (await send("/app/changes", { headers: auth })).json();
    expect(pending.changes).toMatchObject([{ episode_id: EP, base_version: 0, version: 1, chapters: [{ start: 0 }, { start: 118 }] }]);

    const ack: any = await (
      await send("/app/changes/ack", {
        method: "POST",
        headers: { ...auth, "content-type": "application/json" },
        body: JSON.stringify({ applied: [{ episode_id: EP, version: 1 }] }),
      })
    ).json();
    expect(ack.removed).toBe(1);
    const after: any = await (await send("/app/changes", { headers: auth })).json();
    expect(after.changes).toEqual([]);
  });

  it("names the AI gives reach the phone, and are deleted once saved", async () => {
    const { tokens, auth } = await signedIn();
    const named = await callTool(tokens.access_token, "update_episode_name", {
      episode_id: EP,
      name: "Sandboxes and budgets",
      idempotency_key: "rename-acceptance-1",
    });
    expect(named.result.content[0].text).toContain("keep their names");
    await callTool(tokens.access_token, "update_playlist_name", {
      playlist_id: "pl_coding_agent",
      name: "Coding agents",
      idempotency_key: "rename-acceptance-2",
    });

    const pending: any = await (await send("/app/changes", { headers: auth })).json();
    expect(pending.changes).toEqual([]);
    const byKind = Object.fromEntries(pending.renames.map((r: any) => [r.kind, r]));
    expect(byKind.episode).toMatchObject({ episode_id: EP, playlist_id: "pl_coding_agent", name: "Sandboxes and budgets" });
    expect(byKind.playlist).toMatchObject({ playlist_id: "pl_coding_agent", name: "Coding agents" });

    const ack: any = await (
      await send("/app/changes/ack", {
        method: "POST",
        headers: { ...auth, "content-type": "application/json" },
        body: JSON.stringify({ renamed: pending.renames.map((r: any) => r.change_id) }),
      })
    ).json();
    expect(ack.removed).toBe(2);
    const after: any = await (await send("/app/changes", { headers: auth })).json();
    expect(after.renames).toEqual([]);
  });

  it("orders and artwork reach the phone under edits, and are deleted once applied", async () => {
    const { tokens, auth } = await signedIn();
    await callTool(tokens.access_token, "update_playlist_artwork", {
      playlist_id: "pl_coding_agent",
      artwork: "code",
      idempotency_key: "art-acceptance-1",
    });
    await callTool(tokens.access_token, "update_episode_order", {
      playlist_id: "pl_coding_agent",
      episode_ids: [EP],
      idempotency_key: "order-acceptance-1",
    });
    const pending: any = await (await send("/app/changes", { headers: auth })).json();
    const byKind = Object.fromEntries(pending.edits.map((e: any) => [e.kind, e]));
    expect(byKind.artwork).toMatchObject({ playlist_id: "pl_coding_agent", artwork: "code" });
    expect(byKind.episode_order).toMatchObject({ playlist_id: "pl_coding_agent", episode_ids: [EP] });
    const ack: any = await (
      await send("/app/changes/ack", {
        method: "POST",
        headers: { ...auth, "content-type": "application/json" },
        body: JSON.stringify({ edited: pending.edits.map((e: any) => e.change_id) }),
      })
    ).json();
    expect(ack.removed).toBe(2);
  });

  it("lets the AI read the learner's notes and answers", async () => {
    const { tokens } = await signedIn();
    const notes = await callTool(tokens.access_token, "get_notes", { episode_id: EP });
    const text: string = notes.result.content[0].text;
    expect(text).toContain("[2:10] Learner's note: Stop conditions");
    expect(text).toContain("[10:00] Lectern: Anything to note, ask or review later?");
    expect(text).toContain("[10:00] Learner's answer: Why a throwaway workspace");
    expect(text).toContain(`[17:25] Learner's bookmark (episode at that moment: "Next time we turn all of this`);
    expect(text.indexOf("[10:00]")).toBeLessThan(text.indexOf("[17:25]"));
  });

  it("gives the AI the app's own exports: Lectern notes ready, no Recall answers yet", async () => {
    const { tokens } = await signedIn();
    const notes = await callTool(tokens.access_token, "act_on_lectern_notes", { episode_id: EP });
    expect(notes.result.structuredContent.ready).toBe(true);
    expect(notes.result.content[0].text).toContain("## My study session");
    const recall = await callTool(tokens.access_token, "evaluate_recall_answers", { episode_id: EP });
    expect(recall.result.structuredContent.ready).toBe(false);
    expect(recall.result.content[0].text).toContain("has no Recall answers yet");
  });

  it("says when a transcript is still being made on the phone", async () => {
    const { tokens } = await signedIn();
    const missing = await callTool(tokens.access_token, "get_transcript", {
      episode_id: "pl_coding_agent:4b - Giving the agent tools.mp3",
    });
    expect(missing.result.isError).toBe(true);
    expect(missing.result.content[0].text).toContain("open Lectern to finish transcribing");
  });

  it("turning sharing off hides the playlist from the AI", async () => {
    const { tokens, auth } = await signedIn();
    expect((await send("/app/playlists/pl_coding_agent", { method: "DELETE", headers: auth })).status).toBe(200);
    const search = await callTool(tokens.access_token, "search_episodes", { query: "4c" });
    expect(search.result.structuredContent.results).toEqual([]);
  });

  it("refuses uploads that are too big before reading them", async () => {
    const { auth } = await newAccountAndCode();
    const response = await send("/app/playlists/pl_coding_agent", {
      method: "PUT",
      headers: { ...auth, "content-type": "application/json", "content-length": String(6 * 1024 * 1024) },
      body: "{}",
    });
    expect(response.status).toBe(413);
  });

  it("Turn off and delete removes the data, the AI's access and the account", async () => {
    const { tokens, auth } = await signedIn();
    expect((await send("/app/account", { method: "DELETE", headers: auth })).status).toBe(200);
    expect((await mcp(tokens.access_token, "tools/list")).status).toBe(401);
    expect((await send("/app/status", { headers: auth })).status).toBe(401);
  });

  it("slows down an AI that calls too often", async () => {
    const { tokens } = await signedIn();
    let last = 200;
    for (let i = 0; i < 61; i++) last = (await mcp(tokens.access_token, "tools/list")).status;
    expect(last).toBe(429);
  });
});
