/**
 * Accounts without personal data. Lectern makes an account on the iPhone the first time the
 * person turns the connector on: a random ID and a random device secret, kept in the iPhone's
 * Keychain. There is no email, name or password anywhere.
 *
 * To connect an AI app, Lectern asks for a 6-digit pairing code that lasts 15 minutes and works
 * once. The person types it on the sign-in page the AI app opens. That proves the person holds
 * the iPhone, and the AI app gets a token for that account only.
 *
 * Stored in KV (the same namespace the OAuth library uses, under "lectern:"). Secrets are kept
 * only as SHA-256 hashes, so a copy of the store can't be used to sign in.
 */

export const PAIRING_TTL_SECONDS = 900;
/** Wrong codes allowed per address in ten minutes, so a 6-digit code can't be guessed. */
export const MAX_PAIRING_TRIES = 10;

export interface AccountsEnv {
  OAUTH_KV: KVNamespace;
}

function randomToken(bytes: number): string {
  const data = crypto.getRandomValues(new Uint8Array(bytes));
  return btoa(String.fromCharCode(...data)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

async function sha256(text: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

/** Constant-time comparison, so response timing reveals nothing about a secret. */
function sameText(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

/** Creates an account. The secret is returned once and never stored in readable form. */
export async function createAccount(env: AccountsEnv): Promise<{ accountId: string; deviceSecret: string }> {
  const accountId = `acct_${randomToken(16)}`;
  const deviceSecret = randomToken(32);
  await env.OAUTH_KV.put(
    `lectern:account:${accountId}`,
    JSON.stringify({ secretHash: await sha256(deviceSecret), createdAt: new Date().toISOString() }),
  );
  return { accountId, deviceSecret };
}

/** Reads "Authorization: Bearer <accountId>.<deviceSecret>" from the app; the account ID if valid. */
export async function authenticateDevice(request: Request, env: AccountsEnv): Promise<string | null> {
  const header = request.headers.get("authorization") ?? "";
  const match = header.match(/^Bearer (acct_[\w-]+)\.([\w-]+)$/);
  if (!match) return null;
  const [, accountId, secret] = match as unknown as [string, string, string];
  const stored = await env.OAUTH_KV.get<{ secretHash: string }>(`lectern:account:${accountId}`, "json");
  if (!stored) return null;
  return sameText(stored.secretHash, await sha256(secret)) ? accountId : null;
}

/** A new 6-digit pairing code for the account. Asking again replaces nothing: each code expires alone. */
export async function createPairingCode(accountId: string, env: AccountsEnv): Promise<string> {
  // 000000–999999, from a uniform random number (rejecting the biased top of the range).
  let value: number;
  do value = crypto.getRandomValues(new Uint32Array(1))[0]!;
  while (value >= 4_294_000_000);
  const code = String(value % 1_000_000).padStart(6, "0");
  await env.OAUTH_KV.put(`lectern:pair:${await sha256(code)}`, accountId, { expirationTtl: PAIRING_TTL_SECONDS });
  return code;
}

export type PairingResult = { ok: true; accountId: string } | { ok: false; reason: "wrong" | "too_many_tries" };

/** Trades a pairing code for its account, once. Counts wrong tries per client address. */
export async function redeemPairingCode(code: string, clientAddress: string, env: AccountsEnv): Promise<PairingResult> {
  const triesKey = `lectern:tries:${await sha256(clientAddress)}`;
  const tries = Number((await env.OAUTH_KV.get(triesKey)) ?? 0);
  if (tries >= MAX_PAIRING_TRIES) return { ok: false, reason: "too_many_tries" };

  const clean = code.replace(/\D/g, "");
  const key = `lectern:pair:${await sha256(clean)}`;
  const accountId = clean.length === 6 ? await env.OAUTH_KV.get(key) : null;
  if (!accountId) {
    await env.OAUTH_KV.put(triesKey, String(tries + 1), { expirationTtl: 600 });
    return { ok: false, reason: "wrong" };
  }
  await env.OAUTH_KV.delete(key); // works once
  return { ok: true, accountId };
}

/** "Turn off and delete": the account record goes, so its device secret stops working. */
export async function deleteAccount(accountId: string, env: AccountsEnv): Promise<void> {
  await env.OAUTH_KV.delete(`lectern:account:${accountId}`);
}
