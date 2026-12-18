import OAuthProvider, { type OAuthHelpers } from "@cloudflare/workers-oauth-provider";
import { WebStandardStreamableHTTPServerTransport } from "@modelcontextprotocol/sdk/server/webStandardStreamableHttp.js";
import { createServer } from "./server";
import { authenticateDevice, createAccount, createPairingCode, deleteAccount, PAIRING_TTL_SECONDS } from "./accounts";
import { handleAuthorize, READ_SCOPE, WRITE_SCOPE } from "./auth-pages";
import type { AccountApi, AccountEnv } from "./account-object";
import { libraryFrom } from "./store";

export { AccountObject } from "./account-object";

/**
 * The Worker. Lesson 3 puts everything behind OAuth 2.1, the sign-in standard MCP uses:
 *
 *   /mcp                     the MCP endpoint; needs a token (else 401 + where to sign in)
 *   /.well-known/...         discovery: tells Claude/ChatGPT where to sign in (public, no data)
 *   /oauth/register          the AI app registers itself (Dynamic Client Registration)
 *   /authorize               the sign-in page: type Lectern's pairing code, choose read/write
 *   /oauth/token             the AI app trades the sign-in for access + refresh tokens
 *   /app/...                 used by the Lectern app on the iPhone (needs its device secret):
 *     POST   /app/account              turn the connector on: a new account
 *     POST   /app/pairing-code         a code to type on the sign-in page
 *     PUT    /app/playlists/{id}       "Share with AI" on, or the app opened: upload this playlist
 *     DELETE /app/playlists/{id}       "Share with AI" off: delete it here
 *     GET    /app/changes              chapters and names the AI saved, waiting for the phone
 *     POST   /app/changes/ack          the phone saved them: delete them here
 *     GET    /app/status               what's shared, how much of the cap it uses
 *     DELETE /app/account              "Turn off and delete": everything goes
 *   /                        health check
 *
 * The OAuth library (@cloudflare/workers-oauth-provider) does the protocol: discovery, client
 * registration, PKCE, token issue and checks. We write only the sign-in page and the MCP part.
 */

export interface Env extends AccountEnv {
  OAUTH_KV: KVNamespace;
  OAUTH_PROVIDER: OAuthHelpers;
  /** One Durable Object per account (lesson 4). */
  ACCOUNTS: DurableObjectNamespace;
}

interface Props {
  accountId: string;
}

/** The account's own Durable Object. The account ID only ever comes from a checked token or device secret. */
export function accountFor(env: Env, accountId: string): AccountApi {
  return env.ACCOUNTS.get(env.ACCOUNTS.idFromName(accountId)) as unknown as AccountApi;
}

/** The MCP endpoint. Only reached with a valid token; ctx.props says whose it is. */
const mcpHandler = {
  async fetch(request: Request, env: Env, ctx: ExecutionContext & { props: Props; auth?: { scope: string[] } }) {
    const scopes = ctx.auth?.scope ?? [];
    const account = accountFor(env, ctx.props.accountId);
    if (!(await account.allowRequest())) {
      return Response.json(
        { error: "rate_limited", error_description: "Too many requests this minute. Wait a moment and try again." },
        { status: 429, headers: { "retry-after": "30" } },
      );
    }
    const server = createServer(libraryFrom(account), { canWrite: scopes.includes(WRITE_SCOPE) });
    const transport = new WebStandardStreamableHTTPServerTransport({
      sessionIdGenerator: undefined, // stateless: no sessions to remember
      enableJsonResponse: true, // plain JSON answers instead of an event stream
    });
    await server.connect(transport);
    return transport.handleRequest(request);
  },
};

/** Everything that isn't /mcp or an OAuth protocol endpoint. */
const appHandler = {
  async fetch(request: Request, env: Env): Promise<Response> {
    const url = new URL(request.url);

    if (url.pathname === "/authorize") return handleAuthorize(request, env);

    // Called by the Lectern app when the person turns the connector on.
    if (url.pathname === "/app/account" && request.method === "POST") {
      const account = await createAccount(env);
      return Response.json({ account_id: account.accountId, device_secret: account.deviceSecret });
    }

    if (url.pathname.startsWith("/app/")) return phoneRoutes(request, env, url);

    if (url.pathname === "/") return new Response("Lectern connector is running. MCP endpoint: /mcp\n");
    return new Response("Not found\n", { status: 404 });
  },
};

/** Biggest upload we read: one whole account's worth. The per-account cap is checked after parsing. */
const MAX_BODY_BYTES = 5 * 1024 * 1024;

async function readJSON(request: Request): Promise<unknown> {
  const length = Number(request.headers.get("content-length") ?? 0);
  if (length > MAX_BODY_BYTES) throw new RangeError();
  const text = await request.text();
  if (text.length > MAX_BODY_BYTES) throw new RangeError();
  return JSON.parse(text);
}

/** Everything the Lectern app calls. Each needs the app's account ID and device secret. */
async function phoneRoutes(request: Request, env: Env, url: URL): Promise<Response> {
  const accountId = await authenticateDevice(request, env);
  if (!accountId) return Response.json({ error: "unauthorized" }, { status: 401 });
  const account = accountFor(env, accountId);
  const method = request.method;
  const path = url.pathname;

  try {
    if (path === "/app/pairing-code" && method === "POST") {
      return Response.json({ code: await createPairingCode(accountId, env), expires_in: PAIRING_TTL_SECONDS });
    }

    const playlist = path.match(/^\/app\/playlists\/([^/]+)$/);
    if (playlist) {
      const playlistId = decodeURIComponent(playlist[1]!);
      if (method === "PUT") {
        const outcome = await account.sharePlaylist(playlistId, await readJSON(request));
        if (!outcome.ok) return Response.json({ error: outcome.error }, { status: outcome.status });
        return Response.json({
          shared: true,
          bytes: outcome.bytes,
          used_bytes: outcome.usedBytes,
          quota_bytes: outcome.quotaBytes,
          expires_at: new Date(outcome.expiresAt).toISOString(),
        });
      }
      if (method === "DELETE") {
        await account.unsharePlaylist(playlistId);
        return Response.json({ shared: false });
      }
    }

    if (path === "/app/changes" && method === "GET") {
      const changes = await account.pendingChanges();
      const renames = await account.pendingRenames();
      const edits = await account.pendingEdits();
      return Response.json({
        // Kept apart from renames: an app that doesn't know a kind would fail to read the whole list.
        edits: edits.map(({ changeId, edit }) => ({
          change_id: changeId,
          kind: edit.kind,
          ...(edit.kind === "playlist_order" ? { playlist_ids: edit.playlistIds } : { playlist_id: edit.playlistId }),
          ...(edit.kind === "episode_order" ? { episode_ids: edit.episodeIds } : {}),
          ...(edit.kind === "artwork" ? { artwork: edit.artwork } : {}),
        })),
        renames: renames.map((r) => ({
          change_id: r.changeId,
          kind: r.kind,
          playlist_id: r.playlistId,
          ...(r.kind === "episode" ? { episode_id: r.id } : {}),
          name: r.name,
        })),
        changes: changes.map((c) => ({
          episode_id: c.episodeId,
          playlist_id: c.playlistId,
          base_version: c.baseVersion,
          version: c.version,
          chapters: c.chapters,
        })),
      });
    }

    if (path === "/app/changes/ack" && method === "POST") {
      const body = (await readJSON(request)) as {
        applied?: { episode_id?: unknown; version?: unknown }[];
        renamed?: unknown[];
        edited?: unknown[];
      };
      const applied = (body.applied ?? [])
        .filter((a) => typeof a.episode_id === "string" && typeof a.version === "number")
        .map((a) => ({ episodeId: a.episode_id as string, version: a.version as number }));
      const renamed = (body.renamed ?? []).filter((id): id is string => typeof id === "string");
      const edited = (body.edited ?? []).filter((id): id is string => typeof id === "string");
      const removed =
        (await account.acknowledge(applied)) +
        (renamed.length ? await account.acknowledgeRenames(renamed) : 0) +
        (edited.length ? await account.acknowledgeEdits(edited) : 0);
      return Response.json({ removed });
    }

    if (path === "/app/status" && method === "GET") return Response.json(await account.status());

    if (path === "/app/account" && method === "DELETE") {
      await account.wipe();
      const grants = await env.OAUTH_PROVIDER.listUserGrants(accountId).catch(() => ({ items: [] }));
      for (const grant of grants.items) await env.OAUTH_PROVIDER.revokeGrant(grant.id, accountId);
      await deleteAccount(accountId, env);
      return Response.json({ deleted: true });
    }
  } catch (error) {
    if (error instanceof RangeError) return Response.json({ error: "Upload too large." }, { status: 413 });
    if (error instanceof SyntaxError) return Response.json({ error: "Body is not valid JSON." }, { status: 400 });
    throw error;
  }

  return Response.json({ error: "not_found" }, { status: 404 });
}

/**
 * OAuth needs the server's public address (the "resource" every token is bound to). We learn it
 * from the first request, so the same code works on localhost, workers.dev or a custom domain.
 */
const providers = new Map<string, OAuthProvider<Env>>();
function providerFor(origin: string): OAuthProvider<Env> {
  let provider = providers.get(origin);
  if (!provider) {
    provider = new OAuthProvider<Env>({
      apiRoute: "/mcp",
      apiHandler: mcpHandler as never,
      defaultHandler: appHandler as never,
      authorizeEndpoint: "/authorize",
      tokenEndpoint: "/oauth/token",
      clientRegistrationEndpoint: "/oauth/register",
      scopesSupported: [READ_SCOPE, WRITE_SCOPE, "offline_access"],
      requiredScopes: [READ_SCOPE],
      resourceMetadata: { resource: `${origin}/mcp` },
      accessTokenTTL: 3600, // an hour; ChatGPT and Claude refresh it quietly
      refreshTokenTTL: 90 * 24 * 3600, // stay connected for 90 days
    });
    providers.set(origin, provider);
  }
  return provider;
}

export default {
  fetch(request: Request, env: Env, ctx: ExecutionContext) {
    return providerFor(new URL(request.url).origin).fetch(request, env, ctx);
  },
} satisfies ExportedHandler<Env>;
