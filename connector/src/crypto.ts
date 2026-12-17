/**
 * Encryption at rest. Everything an account shares is stored encrypted with AES-GCM under a key
 * of its own. That key is derived (HKDF) from one secret the Worker holds, ENCRYPTION_KEY, and the
 * account's storage ID. So a copy of the storage alone is unreadable, and no key is ever stored.
 *
 * Web Crypto does this natively in well under a millisecond for our sizes.
 */

const encoder = new TextEncoder();
const decoder = new TextDecoder();

/** Imports the Worker's secret (base64, 32 random bytes) and derives the account's key. */
export async function accountKey(secretBase64: string | undefined, accountStorageId: string): Promise<CryptoKey> {
  if (!secretBase64) throw new Error("ENCRYPTION_KEY is not set, so nothing can be stored. See connector/README.md.");
  const secret = Uint8Array.from(atob(secretBase64), (c) => c.charCodeAt(0));
  if (secret.length < 32) throw new Error("ENCRYPTION_KEY must be at least 32 bytes (base64).");
  const master = await crypto.subtle.importKey("raw", secret, "HKDF", false, ["deriveKey"]);
  return crypto.subtle.deriveKey(
    { name: "HKDF", hash: "SHA-256", salt: encoder.encode("lectern-connector-v1"), info: encoder.encode(accountStorageId) },
    master,
    { name: "AES-GCM", length: 256 },
    false,
    ["encrypt", "decrypt"],
  );
}

/** JSON -> 12-byte random IV followed by the ciphertext. */
export async function seal(key: CryptoKey, value: unknown): Promise<Uint8Array> {
  const iv = crypto.getRandomValues(new Uint8Array(12));
  const data = new Uint8Array(await crypto.subtle.encrypt({ name: "AES-GCM", iv }, key, encoder.encode(JSON.stringify(value))));
  const out = new Uint8Array(iv.length + data.length);
  out.set(iv);
  out.set(data, iv.length);
  return out;
}

export async function open<T>(key: CryptoKey, sealed: Uint8Array): Promise<T> {
  const bytes = sealed instanceof Uint8Array ? sealed : new Uint8Array(sealed as ArrayBuffer);
  const plain = await crypto.subtle.decrypt({ name: "AES-GCM", iv: bytes.slice(0, 12) }, key, bytes.slice(12));
  return JSON.parse(decoder.decode(plain)) as T;
}

/** Storage keys are hashes, so IDs (which contain file names) aren't readable either. */
export async function hashKey(value: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", encoder.encode(value));
  return Array.from(new Uint8Array(digest).slice(0, 16), (b) => b.toString(16).padStart(2, "0")).join("");
}
