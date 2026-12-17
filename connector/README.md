# Lectern connector (MCP server)

This folder is a small web service that lets AI chat apps (Claude, ChatGPT, and later Gemini)
work with your Lectern library: find an episode, read its transcript and chapters, and, in a
later step, write new chapters back to Lectern.

It speaks the **Model Context Protocol (MCP)**, the open standard those apps use to call tools.
It runs as a **Cloudflare Worker** on Cloudflare's free plan. Audio never leaves your iPhone;
only titles, transcripts and chapters of playlists you choose to share are sent.

> **Status: live.** Sign-in with a pairing code from the app; each account keeps the playlists its
> iPhone shares (encrypted, deleted 24 hours after the last sync). Merging to `main` deploys it
> through Cloudflare Workers Builds. How to use it: [README › The AI connector](../README.md#the-ai-connector).

## How MCP works, in one minute

```
 Claude / ChatGPT  ──HTTPS POST /mcp──▶  this Worker  ──▶  your shared playlists
   (MCP client)       JSON-RPC messages     (MCP server)
```

1. **Handshake.** The app sends `initialize`. The server answers with its name, what it can do
   (`tools`), and `instructions`: a short note telling the AI how to use it.
2. **Discovery.** The app sends `tools/list`. Each tool has a name, a description that says
   *when* to use it, and a JSON Schema for its inputs. The AI reads these to decide what to call.
3. **Calls.** When you ask "find episode 4c", the AI sends `tools/call` with
   `search_episodes` and `{ "query": "4c" }`. The server answers with text for the AI to read
   plus the same data as JSON (`structuredContent`).

The transport is **Streamable HTTP**: plain HTTPS POSTs to one URL. We run it **stateless**:
each request builds a fresh server, so any Cloudflare machine can answer any request.

## The tools

| Tool | What it does |
| --- | --- |
| `list_playlists` | Playlists you shared, with episode counts |
| `list_episodes` | Episodes of one playlist, in playing order |
| `search_episodes` | Finds episodes by title, section or playlist; case, accents and dashes don't matter |
| `get_transcript` | Timestamped transcript (`[m:ss] text` or WebVTT), whole or a time range |
| `get_chapters` | Current chapters (Podcasting 2.0 JSON or WebVTT) and their `version` |
| `get_notes` | The learner's notes, answers and bookmarks, timed; a bookmark quotes what was said at that moment |
| `act_on_lectern_notes` | What "Send My Notes to AI" sends for one episode: the app's own prompt (built on the iPhone), transcript and notes in place |
| `evaluate_recall_answers` | What "Evaluate My Answers with AI" sends for one episode: the app's own grading prompt, transcript and answers |
| `create_podcast_from_recipe` | The "Create podcast from…" instructions, for apps that don't show MCP prompts |

| `update_chapters` | Replaces an episode's chapters (list, WebVTT or Podcasting 2.0 JSON), after checking them |

The read tools are marked `readOnlyHint: true`, so apps know they change nothing.
`update_chapters` is a write tool, so Claude and ChatGPT ask you before running it.

## Lesson 2: writing safely

A write tool has to cope with an AI that makes mistakes, retries, and works from old data:

- **Validation** (`src/chapters.ts`). Every format becomes the same `{ start, title }` list,
  then gets checked: the first chapter starts at 0, times go up, every chapter starts before
  the episode ends, titles are 1–120 characters, at most 200 chapters. If anything is wrong,
  nothing is saved, and the error lists each problem so the AI can fix it and try again.
- **Versions** (optimistic concurrency). `get_chapters` returns a `version`, and
  `update_chapters` must send it back as `expected_version`. If someone changed the chapters
  in between, for example you in Lectern, the update is refused instead of overwriting them.
- **Idempotency keys**. Networks drop answers and AIs retry. Each update carries a key; a
  second call with the same key returns the first result and saves nothing new.

## Lesson 3: signing in with a pairing code

MCP uses **OAuth 2.1** for sign-in, the same standard as "Sign in with Google". The AI app
never sees a password; it gets a **token** that works only for this server, only for your
account, and only for what you allowed.

```
Claude                          Worker                                   You
  │ POST /mcp (no token)          │
  │◀──── 401 + "sign in here" ────│  /.well-known/oauth-protected-resource/mcp
  │ POST /oauth/register ────────▶│  Claude registers itself (Dynamic Client Registration)
  │ opens /authorize in a browser ───────────────────────────────────────▶│ types Lectern's
  │                               │◀──── pairing code + read/write ───────│ 6-digit code
  │◀── redirect with a one-time code
  │ POST /oauth/token (+ PKCE) ──▶│
  │◀── access token (1 h) + refresh token (90 days)
  │ POST /mcp + token ───────────▶│  tools, for your account only
```

- **No accounts to manage.** Lectern creates a random account ID and a device secret on the
  iPhone, stored in the Keychain. There's no email or password anywhere.
- **Pairing code.** Lectern shows a 6-digit code that works once and lasts 15 minutes. Typing
  it on the sign-in page proves you hold the iPhone. Ten wrong codes from one address lock it
  for ten minutes.
- **Two permissions** (OAuth scopes): `lectern.read` always, `lectern.write` only if you tick
  "Let it save new chapters". Without write, `update_chapters` isn't even offered.
- **PKCE** stops a stolen one-time code from being exchanged by anyone else.
- **Isolation.** Every token carries its account ID, and each account has its own library.
  Tool arguments can never name another account.
- **Nothing readable at rest.** Device secrets and pairing codes are stored only as SHA-256
  hashes; the OAuth library stores tokens as hashes too.

The OAuth protocol itself (discovery, registration, PKCE, tokens) comes from Cloudflare's
`@cloudflare/workers-oauth-provider`. Writing your own is a classic source of security bugs, so
we only wrote the sign-in page (`src/auth-pages.ts`) and the accounts (`src/accounts.ts`).

**Try it** before the Lectern app has its settings screen: `npm run pair -- <server address>`
plays the app's part and prints a pairing code. Then add the connector in Claude (sign-in:
**OAuth**), type the code on the page that opens, and press **Connect**.

## Keeping the AI's context small

Everything a tool says, its description and every result, goes into the AI's context window,
which is limited and shared with your conversation. So:

- **Few tools, each with one clear job.** Six tools is small enough that apps load them all
  up front; Claude and ChatGPT only defer loading when a connection has many tools.
- **Descriptions say *when* to use a tool**, and the server `instructions` give the order
  (search, read, then write), so the AI doesn't explore by trial and error.
- **Short answers.** Results are compact JSON, and the transcript is sent once as text, not
  twice (text plus a JSON copy).
- **Pages, not dumps.** `list_episodes` returns 50 at a time with `next_cursor`.
  `get_transcript` returns about 5,000 tokens per page with `next_from_seconds`, and
  `from_seconds`/`to_seconds` read just a part. Search returns the best 10.
- **Errors that point the way**, such as "call search_episodes", so a mistake costs one more
  call, not a confused conversation.

## Where things are

| File | What's in it |
| --- | --- |
| `src/index.ts` | The Worker: OAuth in front, `/mcp` for tokens only, the app's `/app/...` calls |
| `src/auth-pages.ts` | The sign-in page: pairing code and read/write choice |
| `src/accounts.ts` | Accounts without personal data, pairing codes, wrong-code limits |
| `src/server.ts` | The tools: names, descriptions, input schemas, and what each returns |
| `src/library.ts` | The data shapes (playlist, episode, chapter, transcript) and the `Library` interface |
| `src/sample-data.ts` | A made-up library with the acceptance episode "4c – Coding agent the details we skipped" |
| `src/chapters.ts` | Reading WebVTT and Podcasting 2.0 chapters, and checking them before saving |
| `src/search.ts` | Title matching that ignores case, accents and dash styles |
| `src/formats.ts` | Timestamps, WebVTT and Podcasting 2.0 JSON |
| `test/` | Tests that talk to the server with a real MCP client, in memory and over HTTP |
| `src/stdio.ts` | The same server over stdio, for Claude Desktop on your Mac |
| `scripts/smoke.mjs` | Signs in and talks to a running server like an AI app would |
| `scripts/pair.mjs` | Plays the Lectern app: prints a pairing code |

## Try it on your computer

You need Node.js 22 or later.

```sh
cd connector
npm install
npm test            # runs the tests
npm run dev         # serves the Worker on http://localhost:8787
npm run smoke       # in a second terminal: handshake, list tools, run the acceptance search
npm run inspector   # optional: MCP Inspector, a web page to call tools by hand
```

In MCP Inspector, choose **Streamable HTTP**, enter `http://localhost:8787/mcp` and press
**Connect**, then open **Tools**.

## Try it in Claude Desktop, all on your Mac

Claude Desktop can start a **local** MCP server itself and talk to it through stdin/stdout
(the "stdio" transport). `src/stdio.ts` serves the same tools that way, so nothing needs to be
online.

1. Run `npm install` in `connector/`, and find your Node path with `which node`.
2. In Claude Desktop: **Settings › Developer › Edit Config**. That opens
   `~/Library/Application Support/Claude/claude_desktop_config.json`. Add:

   ```json
   {
     "mcpServers": {
       "lectern-sample": {
         "command": "/opt/homebrew/bin/node",
         "args": [
           "/Users/you/path/to/lectern/connector/node_modules/tsx/dist/cli.mjs",
           "/Users/you/path/to/lectern/connector/src/stdio.ts"
         ]
       }
     }
   }
   ```

   Use your own Node path and folder. Keep any servers already in the file.
3. Quit Claude Desktop completely (⌘Q) and open it again. "lectern-sample" appears under the
   **+** menu › Connectors, with its five tools.
4. Ask: *"Find '4c – Coding agent the details we skipped' in '4 – Putting it together the
   coding agent', read its transcript, make chapters with timestamps and save them."*
   Claude asks before running `update_chapters`. The sample data resets when the server
   restarts.

Local servers work only in the desktop app on that Mac. Claude on the web and the iPhone
reach servers from Anthropic's cloud, which is why the next step puts it online.

## Put it online and connect Claude

Claude connects from Anthropic's servers, not from your computer, so the server needs a public
HTTPS address. A free Cloudflare account gives you one at `https://lectern-connector.<you>.workers.dev`.

1. Create a free account at [dash.cloudflare.com](https://dash.cloudflare.com/sign-up).
2. In `connector/`, run `npx wrangler login` (opens the browser), then `npm run deploy`.
   Wrangler prints the address.
3. Check it: `npm run smoke -- https://lectern-connector.<you>.workers.dev/mcp`
4. In Claude: **Settings › Connectors › Add custom connector**. Name it "Lectern",
   paste the address ending in `/mcp`, and add it. Claude finds the sign-in by itself.
   Run `npm run pair -- <address>` and type the code on the page that opens.
5. In a new chat, turn on the connector from the **+** menu and ask:
   *"Find the episode '4c – Coding agent the details we skipped' in the playlist
   '4 – Putting it together the coding agent' and summarise its transcript."*

The first deploy creates the `OAUTH_KV` storage in your Cloudflare account by itself.
