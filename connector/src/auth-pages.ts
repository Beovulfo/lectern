import { AuthorizationError, CimdFetchError, type OAuthHelpers } from "@cloudflare/workers-oauth-provider";
import { redeemPairingCode, type AccountsEnv } from "./accounts";

export const READ_SCOPE = "lectern.read";
export const WRITE_SCOPE = "lectern.write";

export interface AuthEnv extends AccountsEnv {
  OAUTH_PROVIDER: OAuthHelpers;
}

const escape = (value: string) => value.replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);

function page(body: string, status = 200, headers = new Headers()): Response {
  headers.set("Content-Type", "text/html; charset=utf-8");
  return new Response(
    `<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Connect to Lectern</title>
<style>
  body{font:17px/1.45 -apple-system,system-ui,sans-serif;background:#05070D;color:#F3F5F9;margin:0;display:grid;place-items:center;min-height:100vh}
  main{max-width:420px;padding:28px;background:#0C111C;border:1px solid #232B3D;border-radius:16px;margin:16px}
  h1{font-size:22px;margin:0 0 8px} p{color:#8A93A6} strong{color:#F3F5F9}
  input[name=code]{font:600 30px ui-monospace,monospace;letter-spacing:8px;width:100%;box-sizing:border-box;padding:12px;border-radius:10px;border:1px solid #232B3D;background:#05070D;color:#F3F5F9;text-align:center}
  label{display:flex;gap:10px;align-items:flex-start;margin:14px 0;color:#F3F5F9}
  .row{display:flex;gap:10px;margin-top:20px} button{flex:1;font:600 17px system-ui;padding:12px;border-radius:999px;border:0}
  .allow{background:#FCDD09;color:#05070D} .deny{background:#232B3D;color:#F3F5F9}
  .warn{color:#FCDD09}
</style><main>${body}</main></html>`,
    { status, headers },
  );
}

function errorPage(message: string, status = 400): Response {
  return page(`<h1>Can't connect</h1><p>${escape(message)}</p>`, status);
}

/** GET shows the pairing form; POST checks the code and finishes the OAuth authorization. */
export async function handleAuthorize(request: Request, env: AuthEnv): Promise<Response> {
  const oauth = env.OAUTH_PROVIDER;
  try {
    if (request.method === "GET") {
      const authRequest = await oauth.parseAuthRequest(request);
      const details = await oauth.describeConsent(authRequest);
      const consent = await oauth.beginConsent(authRequest);
      const origin = details.clientDomain
        ? `Published by <strong>${escape(details.clientDomain)}</strong>.`
        : "This app registered itself, so its name isn't verified.";
      const wantsWrite = authRequest.scope.includes(WRITE_SCOPE) || authRequest.scope.length === 0 || authRequest.scope.includes(READ_SCOPE);
      return page(
        `<h1>Connect ${escape(details.clientName)} to Lectern</h1>
<p>${origin} Access goes to <strong>${escape(details.redirectHost)}</strong>.</p>
${details.redirectIsLoopback ? '<p class="warn">This sends access to an app on this computer. Continue only if you just started connecting from it.</p>' : ""}
<form method="post">
  <input type="hidden" name="handle" value="${escape(consent.handle)}">
  <p>In Lectern, touch and hold a playlist and choose <strong>Share with AI…</strong> or <strong>AI Connector…</strong>. Enter the six-digit code here.</p>
  <input name="code" inputmode="numeric" autocomplete="one-time-code" pattern="[0-9 ]{6,7}" maxlength="7" placeholder="000000" required autofocus>
  <label><input type="checkbox" checked disabled> Read the playlists you share: titles, transcripts, chapters, notes, bookmarks and Recall answers</label>
  <label><input type="checkbox" name="write" value="1" ${wantsWrite ? "checked" : ""}> Allow edits to chapters, playlist and episode names and order, and playlist artwork</label>
  <div class="row"><button class="deny" name="decision" value="deny" formnovalidate>Cancel</button><button class="allow" name="decision" value="approve">Connect</button></div>
</form>`,
        200,
        consent.headers,
      );
    }

    if (request.method === "POST") {
      const form = await request.formData();
      const handle = String(form.get("handle") ?? "");
      if (form.get("decision") !== "approve") {
        const denied = await oauth.denyConsent(request, handle);
        return new Response(null, { status: 302, headers: denied.headers });
      }
      const address = request.headers.get("cf-connecting-ip") ?? "unknown";
      const pairing = await redeemPairingCode(String(form.get("code") ?? ""), address, env);
      if (!pairing.ok) {
        return pairing.reason === "too_many_tries"
          ? errorPage("Too many wrong codes. Wait ten minutes, then start connecting again.", 429)
          : page(
              `<h1>That code didn't work</h1><p>It may have expired (codes last 15 minutes) or been used already. Make a new one in Lectern, then go back and try again.</p><p><a href="javascript:history.back()" style="color:#FCDD09">Go back</a></p>`,
              400,
            );
      }
      const scope = form.get("write") ? [READ_SCOPE, WRITE_SCOPE, "offline_access"] : [READ_SCOPE, "offline_access"];
      const approved = await oauth.approveConsent(request, handle, { scope });
      const { redirectTo } = await oauth.completeAuthorization({
        request: approved.request,
        userId: pairing.accountId,
        metadata: {},
        scope,
        props: { accountId: pairing.accountId },
      });
      approved.headers.set("Location", redirectTo);
      return new Response(null, { status: 302, headers: approved.headers });
    }

    return new Response("Method not allowed", { status: 405 });
  } catch (error) {
    if (error instanceof AuthorizationError && error.redirectTo) return Response.redirect(error.redirectTo, 302);
    if (error instanceof AuthorizationError) return errorPage(error.description ?? "This sign-in link is no longer valid. Start connecting again.");
    if (error instanceof CimdFetchError) return errorPage("This app could not be verified.");
    throw error;
  }
}
