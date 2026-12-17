import { beforeEach, describe, expect, it } from "vitest";
import worker, { type Env } from "../src/index";
import { MemoryKV } from "./kv";

/**
 * The whole sign-in, as Claude or ChatGPT does it, against the real Worker code:
 * discovery -> register -> authorize (pairing code) -> token -> MCP calls.
 */

const ORIGIN = "https://connector.example";
const REDIRECT = "https://claude.ai/api/mcp/auth_callback";

let kv: MemoryKV;
const env = () => ({ OAUTH_KV: kv }) as unknown as Env;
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

/** What the AI app does, up to the sign-in page. Returns what it needs to finish. */
async function startSignIn(scope = "lectern.read lectern.write offline_access") {
  const client: any = await (
    await send("/oauth/register", {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({
        client_name: "Claude",
        redirect_uris: [REDIRECT],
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
    redirect_uri: REDIRECT,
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
  return { client, verifier, page, html, handle, cookie };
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
      redirect_uri: REDIRECT,
      client_id: signIn.client.client_id,
      code_verifier: signIn.verifier,
      resource: `${ORIGIN}/mcp`,
    }),
  });
  return (await response.json()) as any;
}

/** Signs in all the way and returns an access token. */
async function signedIn(write = true) {
  const { accountId, code } = await newAccountAndCode();
  const signIn = await startSignIn();
  const approved = await submitCode(signIn, code, write);
  const tokens = await exchange(signIn, approved.headers.get("location")!);
  return { accountId, tokens };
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
