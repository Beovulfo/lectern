import OAuthProvider, { type OAuthHelpers } from "@cloudflare/workers-oauth-provider";
import { WebStandardStreamableHTTPServerTransport } from "@modelcontextprotocol/sdk/server/webStandardStreamableHttp.js";
import { createServer } from "./server";
import { sampleLibrary } from "./sample-data";
import type { MemoryLibrary } from "./library";
import { authenticateDevice, createAccount, createPairingCode, PAIRING_TTL_SECONDS } from "./accounts";
import { handleAuthorize, READ_SCOPE, WRITE_SCOPE } from "./auth-pages";

/**
 * The Worker. Lesson 3 puts everything behind OAuth 2.1, the sign-in standard MCP uses:
 *
 *   /mcp                     the MCP endpoint; needs a token (else 401 + where to sign in)
 *   /.well-known/...         discovery: tells Claude/ChatGPT where to sign in (public, no data)
 *   /oauth/register          the AI app registers itself (Dynamic Client Registration)
 *   /authorize               the sign-in page: type Lectern's pairing code, choose read/write
 *   /oauth/token             the AI app trades the sign-in for access + refresh tokens
 *   /app/account, /app/pairing-code   used by the Lectern app on the iPhone
 *   /                        health check
 *
 * The OAuth library (@cloudflare/workers-oauth-provider) does the protocol: discovery, client
 * registration, PKCE, token issue and checks. We write only the sign-in page and the MCP part.
 */

export interface Env {
  OAUTH_KV: KVNamespace;
  OAUTH_PROVIDER: OAuthHelpers;
}

interface Props {
  accountId: string;
}

/**
 * Still sample data in lesson 3, one copy per account, kept while this Worker instance lives.
 * Lesson 4 replaces it with each account's real, synced library.
 */
const libraries = new Map<string, MemoryLibrary>();
function libraryFor(accountId: string): MemoryLibrary {
  let library = libraries.get(accountId);
  if (!library) libraries.set(accountId, (library = sampleLibrary()));
  return library;
}

/** The MCP endpoint. Only reached with a valid token; ctx.props says whose it is. */
const mcpHandler = {
  async fetch(request: Request, _env: Env, ctx: ExecutionContext & { props: Props; auth?: { scope: string[] } }) {
    const scopes = ctx.auth?.scope ?? [];
    const server = createServer(libraryFor(ctx.props.accountId), { canWrite: scopes.includes(WRITE_SCOPE) });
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

    // Called by the Lectern app to show a pairing code. Needs the app's own credentials.
    if (url.pathname === "/app/pairing-code" && request.method === "POST") {
      const accountId = await authenticateDevice(request, env);
      if (!accountId) return Response.json({ error: "unauthorized" }, { status: 401 });
      return Response.json({ code: await createPairingCode(accountId, env), expires_in: PAIRING_TTL_SECONDS });
    }

    if (url.pathname === "/") return new Response("Lectern connector is running. MCP endpoint: /mcp\n");
    return new Response("Not found\n", { status: 404 });
  },
};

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
