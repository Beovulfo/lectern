// Plays the Lectern app's part until the app has its Settings screen (lesson 5):
// makes an account once (saved in .lectern-account.json, never committed), then prints a
// 6-digit pairing code to type on the sign-in page Claude or ChatGPT opens.
// Usage: npm run pair -- https://your-worker.workers.dev
import { existsSync, readFileSync, writeFileSync } from "node:fs";

const origin = new URL(process.argv[2] ?? "http://localhost:8787").origin;
const file = new URL("../.lectern-account.json", import.meta.url);
const saved = existsSync(file) ? JSON.parse(readFileSync(file, "utf8")) : {};

if (!saved[origin]) {
  const response = await fetch(`${origin}/app/account`, { method: "POST" });
  saved[origin] = await response.json();
  writeFileSync(file, JSON.stringify(saved, null, 2), { mode: 0o600 });
  console.log("Made a new account for", origin);
}
const { account_id, device_secret } = saved[origin];
const response = await fetch(`${origin}/app/pairing-code`, {
  method: "POST",
  headers: { authorization: `Bearer ${account_id}.${device_secret}` },
});
const { code, expires_in } = await response.json();
console.log(`\n  Pairing code: ${code.slice(0, 3)} ${code.slice(3)}   (works once, for ${expires_in / 60} minutes)\n`);
