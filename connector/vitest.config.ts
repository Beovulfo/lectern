import { defineConfig } from "vitest/config";

// Tests run in Node. The Worker code uses only web standards, plus one Cloudflare-only import
// that the OAuth library needs at load time; a tiny stub stands in for it.
export default defineConfig({
  resolve: {
    alias: { "cloudflare:workers": new URL("./test/cloudflare-workers-stub.ts", import.meta.url).pathname },
  },
  test: {
    server: { deps: { inline: ["@cloudflare/workers-oauth-provider"] } },
  },
});
