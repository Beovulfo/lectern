# Lectern connector (MCP server)

This folder is a small web service that lets MCP clients such as Claude and Codex study with
your Lectern library: find an episode, read its transcript, chapters, notes, bookmarks and Recall
answers, and save new chapters back to Lectern.

It speaks the **Model Context Protocol (MCP)**, the open standard those apps use to call tools.
It runs as a **Cloudflare Worker** on Cloudflare's free plan. Audio never leaves the iPhone; only
text from the playlists you choose to share is sent.

> **Status: live** at `https://lectern-connector.lectern-connector.workers.dev/mcp`. Every merge to
> `main` that touches `connector/` deploys it (see [Deploy](#deploy-from-github)). How to use it
> as a learner: [README › The AI connector](../README.md#the-ai-connector).

**Contents:** [Words](#words-in-lectern) · [Architecture](#architecture) · [How MCP works](#how-mcp-works-in-one-minute) ·
[Tools](#the-tools) · [Prompts](#the-prompts) · [Writing safely](#lesson-2-writing-safely) ·
[Sign-in](#lesson-3-signing-in-with-a-pairing-code) · [Storage and privacy](#storage-encryption-and-retention) ·
[Limits](#limits) · [Context size](#keeping-the-ais-context-small) · [Files](#where-things-are) ·
[Local development](#try-it-on-your-computer) · [Tests](#tests) · [Deploy](#deploy-from-github)

## Words in Lectern

```
Playlist        a folder the user shared
└─ Episode      one audio file (episode_id)
   └─ Chapter   a timed section of the episode (get_chapters / update_chapters)
```

Users and the app also say **topics** or **topic map** for an episode's chapters; the server's
instructions tell the AI they mean the same. Chapters are saved on the phone as
`Episode.chapters.vtt`, the standard WebVTT chapters format.

## Architecture

```
 iPhone (Lectern app)                Cloudflare (this Worker)                AI app (Claude)
 ────────────────────                ────────────────────────                ───────────────
 Share with AI on / app opens ─PUT /app/playlists/{id}─▶  AccountObject
   (titles, transcripts, chapters,     (device secret)     one Durable Object   ◀─ POST /mcp ── tools/call
    notes, bookmarks, answers,                             per account:            (OAuth token)
    study-session text; never audio)                       encrypted SQLite
 app opens ◀──── GET /app/changes ─────────────────────── chapters the AI saved ◀── update_chapters
 saves Episode.chapters.vtt ── POST /app/changes/ack ───▶ deleted here
                                       OAUTH_KV: OAuth clients, tokens, accounts, pairing codes
```

- **The phone is the source of truth.** It builds everything it shares, including the study-session
  text that `act_on_lectern_notes` and `evaluate_recall_answers` return (`Quiz.report` in
  `Packages/PlayerCore/.../QuizReport.swift`, the same code as the in-app Send buttons). The server
  stores and returns it verbatim, so the prompt lives in one place.
- **The server only relays text.** It keeps each account's shared playlists for a while and holds
  chapters the AI saved until the phone picks them up.
- **Two kinds of callers.** The app signs its `/app/...` calls with its device secret. AI apps
  call `/mcp` with an OAuth token from the pairing-code sign-in. Neither can reach another account.

App endpoints (in `src/index.ts`):

| Call | When |
| --- | --- |
| `POST /app/account` | The connector is turned on: a new anonymous account |
| `POST /app/pairing-code` | A 6-digit code for the sign-in page |
| `PUT /app/playlists/{id}` | Share with AI on, or the app opened: upload that playlist |
| `DELETE /app/playlists/{id}` | Share with AI off: delete it now |
| `GET /app/changes` · `POST /app/changes/ack` | Chapters, names, orders and artwork the AI saved (`changes`, `renames`, `edits`), then deleted once the phone saved them (`applied`, `renamed`, `edited`) |
| `GET /app/status` | What's shared and how much of the 5 MB it uses |
| `DELETE /app/account` | Turn Off and Delete: everything goes |

## How MCP works, in one minute

```
 Claude / ChatGPT  ──HTTPS POST /mcp──▶  this Worker  ──▶  your shared playlists
   (MCP client)       JSON-RPC messages     (MCP server)
```

1. **Handshake.** The app sends `initialize`. The server answers with its name, what it can do
   (`tools`, `prompts`), and `instructions`: a short note telling the AI how to use it.
2. **Discovery.** The app sends `tools/list` and `prompts/list`. Each tool has a name, a
   description that says *when* to use it, and a JSON Schema for its inputs.
3. **Calls.** When you ask "find episode 4c", the AI sends `tools/call` with
   `search_episodes` and `{ "query": "4c" }`. The server answers with text for the AI to read
   plus a small JSON summary (`structuredContent`).

The transport is **Streamable HTTP**: plain HTTPS POSTs to one URL. We run it **stateless**:
each request builds a fresh server, so any Cloudflare machine can answer any request.

## Connect Claude or Codex

Follow the [pairing steps](../README.md#the-ai-connector) for each client. Claude uses a custom
connector. For Codex CLI, run this on the computer where you use Codex.

```sh
codex mcp add lectern --url https://lectern-connector.lectern-connector.workers.dev/mcp
```

Codex opens an OAuth flow. Only approve the localhost callback if you started it yourself.
Enter the one-time code from **Share with AI…**, choose whether to allow edits and click
**Connect**. To reconnect an existing entry, use `codex mcp login lectern`. Start a new
Codex session and ask it to list your Lectern playlists. For a podcast, ask it to use
`create_podcast_from_recipe` with your topic. The tool returns instructions for the AI.

**Local verification.** Codex CLI 0.172.0-alpha.2 paired with a local Wrangler Worker using
the sample upload in `test/fake-accounts.ts`. Using the Codex app server, we called
`list_playlists`, `list_episodes`, `get_chapters` and `get_transcript` for episode 4c,
then `create_podcast_from_recipe` and `update_playlist_name`. The rename appeared in
`GET /app/changes`, ready for the phone. The loopback test in `test/http.test.ts`
replays this OAuth flow with a simulated client. Device sync still needs an iOS check.

### ChatGPT web

OpenAI [documents full MCP support](https://help.openai.com/en/articles/12584461) for
Business, Enterprise and Edu on the web, subject to workspace permissions. Use
[Plugins](https://chatgpt.com/plugins) › **+ › Add custom MCP server**, enter Lectern and
the HTTPS URL above, select **OAuth**, review and acknowledge the warning, then select
**Create as a plugin**. Pair as above. In a new chat, select Lectern and ask for a
playlist by name. If there is no prompt menu, request `create_podcast_from_recipe`
directly. ChatGPT web has not been verified end to end. Modes requiring standard
`search` and `fetch` tools are unsupported. Lectern provides `search_episodes` instead.

## The tools

Use IDs returned by earlier tools. Read tools are marked
`readOnlyHint: true`. The server offers `update_*` tools only if you allowed edits at sign-in.
Your client may also ask you to confirm individual changes.

| Tool | Inputs | Returns |
| --- | --- | --- |
| `list_playlists` | none | Shared playlists: `playlist_id`, name, episode count |
| `list_episodes` | `playlist_id`, `cursor?` | 50 episodes per page in playing order (title, `file_title` when renamed, section, length, `has_transcript`, `has_notes`, `has_recall_answers`, `has_lectern_notes`, `chapter_count`), `next_cursor` |
| `search_episodes` | `query`, `playlist_id?` | The best 10 matches by title, section or playlist; case, accents and dashes don't matter |
| `get_transcript` | `episode_id`, `format` (`text` or `vtt`), `from_seconds?`, `to_seconds?` | About 5,000 tokens per page, `[m:ss] words` lines or WebVTT, with `next_from_seconds`. A missing transcript says "open Lectern and tap Transcribe Now" |
| `get_chapters` | `episode_id`, `format` (`json` or `vtt`) | Chapters as Podcasting 2.0 JSON or WebVTT, and their `version` |
| `get_notes` | `episode_id` | The learner's notes, answers and bookmarks, one timed line each; a bookmark quotes what the episode said at that moment |
| `act_on_lectern_notes` | `episode_id` | Exactly what "Send My Notes to AI" sends: the app's prompt, transcript and notes in place. `ready: false` with how to make some if there are none |
| `evaluate_recall_answers` | `episode_id` | Exactly what "Evaluate My Answers with AI" sends: the grading prompt, transcript and answers |
| `create_podcast_from_recipe` | `source`, `language?` | The "Create podcast from…" instructions as a tool, for apps that don't show MCP prompts (ChatGPT) |
| `update_chapters` | `episode_id`, `expected_version`, `idempotency_key`, one of `chapters` / `webvtt` / `podcasting20` | Saves new chapters after checking them; the phone picks them up and writes `Episode.chapters.vtt` next to the audio |
| `update_playlist_name` | `playlist_id`, `name`, `idempotency_key` | The name Lectern shows for a playlist; the folder keeps its name. The phone saves it on its next sync (app build 32 and later) |
| `update_episode_name` | `episode_id`, `name` (empty = back to the file's title), `idempotency_key` | The title Lectern shows for an episode; the audio file keeps its name. Last name given wins |
| `update_playlist_order` | `playlist_ids` (top first), `idempotency_key` | The library's order; playlists left out follow in their order. Folders don't move |
| `update_episode_order` | `playlist_id`, `episode_ids` (playing order), `idempotency_key` | A playlist's playing order, like reordering in Edit; episodes left out follow. Files don't move |
| `update_playlist_artwork` | `playlist_id`, `artwork` (`automatic`, `lectern`, a built-in design: study, science, ideas, mind, languages, history, maths, code, world, health, business, talks, or a digit `number-0`…`number-9`), `idempotency_key` | The artwork Lectern shows; no uploads |

## The prompts

Prompts are ready-made requests the person picks from Claude's **+** menu › Lectern. Each one
tells the AI which tools to call and what to give back. They live in `src/prompts.ts`.

| Prompt | Arguments | What it does |
| --- | --- | --- |
| `lectern_notes`, "Act on my Lectern notes" | `episode?` (default: latest) | Calls `act_on_lectern_notes` and does every request in the notes, topic by topic |
| `evaluate_recall`, "Evaluate my Recall answers" | `episode?` | Calls `evaluate_recall_answers` and grades each answer |
| `key_points`, "Key points and study guide" | `what` (an episode or a playlist) | Episode by episode: 5–8 key points with times, terms, 3 questions with answers; offers to save chapters |
| `make_chapters`, "Make chapters" | `what` (an episode or a playlist) | Reads each transcript, saves 4–12 chapters with `update_chapters`, then lists what it saved |
| `study_recap`, "Study recap" | `episode?` (default: latest with notes) | Explains each bookmark and note with what the episode said there, with a question each |
| `create_podcast_from`, "Create podcast from…" | `source`, `language?` | Makes a zip: ~5-minute episodes, each with audio, `.vtt` transcript and `.chapters.vtt` chapters, plus `cover.png`. Checked by `Evals/create-podcast` |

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

**Without the app:** `npm run pair -- <server address>` plays the app's part and prints a
pairing code, handy for testing a server of your own.

## Storage, encryption and retention

Transcripts and learning notes are private data, so:

- **Opt-in only.** Nothing is sent until the person turns on Share with AI, and only for the
  playlists switched on. Never audio.
- **One small database per account**: a SQLite-backed Durable Object (`AccountObject`,
  `src/account-object.ts`), logic in `src/store.ts`. Only that account's requests reach it.
- **Encrypted at rest** (`src/crypto.ts`): AES-GCM with a key per account, derived with HKDF from
  the Worker secret `ENCRYPTION_KEY` and the account's storage ID. No key is stored; a copy of the
  storage alone is unreadable. Storage keys are hashes.
- **Short-lived.** A shared playlist is deleted 24 hours after the phone last uploaded it
  (`SHARE_TTL_HOURS`), by the object's alarm. Share with AI off deletes it at once; Turn Off and
  Delete removes the account. Saved chapters wait only until the phone picks them up.
- **No personal data.** Accounts are random IDs; there is no email, name or password.

The privacy policy for learners: [docs/PRIVACY.md](../docs/PRIVACY.md).

## Limits

Server settings in `wrangler.jsonc` (`vars`), so they change without an app update:

| Limit | Value |
| --- | --- |
| Shared text per account | 5 MB (`SHARE_QUOTA_BYTES`). Over it, the upload gets `413`; the app shares the most recently played playlists first and names the ones left out |
| Retention | 24 hours after the last sync (`SHARE_TTL_HOURS`) |
| MCP calls | 60 per minute per account |
| Per playlist | 50 episodes; per episode 200 chapters (titles up to 120 characters), 500 notes |
| Sign-in | Pairing code: once, 15 minutes; 10 wrong codes lock that address for 10 minutes. Access token 1 hour, refresh token 90 days |

## Keeping the AI's context small

Everything a tool says, its description and every result, goes into the AI's context window,
which is limited and shared with your conversation. So:

- **Few tools, each with one clear job.** Ten tools is small enough that apps load them all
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
| `src/account-object.ts` | The Durable Object for one account, and its expiry alarm |
| `src/store.ts` | Upload checks, quota, encryption, expiry, waiting changes |
| `src/crypto.ts` | AES-GCM with a per-account key (HKDF) |
| `src/prompts.ts` | The ready prompts and `create_podcast_from_recipe` |
| `src/auth-pages.ts` | The sign-in page: pairing code and read/write choice |
| `src/accounts.ts` | Accounts without personal data, pairing codes, wrong-code limits |
| `src/server.ts` | The tools: names, descriptions, input schemas, and what each returns |
| `src/library.ts` | The data shapes (playlist, episode, chapter, transcript) and the `Library` interface |
| `src/sample-data.ts` | A made-up library for local runs and tests, with the acceptance episode "4c – Coding agent the details we skipped" |
| `src/chapters.ts` | Reading WebVTT and Podcasting 2.0 chapters, and checking them before saving |
| `src/search.ts` | Title matching that ignores case, accents and dash styles |
| `src/formats.ts` | Timestamps, WebVTT and Podcasting 2.0 JSON |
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
   **+** menu › Connectors, with the tools and prompts above, on the sample library.
4. Ask: *"Find '4c – Coding agent the details we skipped' in '4 – Putting it together the
   coding agent', read its transcript, make chapters with timestamps and save them."*
   Claude asks before running `update_chapters`. The sample data resets when the server
   restarts.

Local servers work only in the desktop app on that Mac. Claude on the web and the iPhone
reach servers from Anthropic's cloud, which is why the next step puts it online.

## Tests

```sh
npm run typecheck
npm test
```

`test/` talks to the server with a real MCP client, in memory and over HTTP: every tool and
prompt, sign-in and pairing, uploads and the quota (`413`), expiry, encryption, keeping
accounts apart, the phone's `/app/...` calls and the stdio server. The **Connector** GitHub workflow
(`.github/workflows/connector.yml`) runs both on every pull request and push to `main` that
touches `connector/`. The app side (what the iPhone uploads) is tested in
`Packages/PlayerCore/Tests/PlayerCoreTests/ConnectorTests.swift`.

## Deploy from GitHub

The live server deploys from this repository, so GitHub is the single source of truth:

- **Cloudflare Workers Builds** is connected to `Beovulfo/lectern`, branch `main`, root
  directory `/connector`, deploy command `npx wrangler deploy`. Every merge that changes
  `connector/` builds and deploys it (free plan: 3,000 build minutes a month). Pull requests
  don't deploy.
- **Secrets stay in Cloudflare**, never in the repo: `ENCRYPTION_KEY` (32 random bytes, base64),
  set once with `openssl rand -base64 32 | npx wrangler secret put ENCRYPTION_KEY`.
- `OAUTH_KV` and the `AccountObject` migration are created by the first deploy.
- After a deploy: `npm run smoke -- https://lectern-connector.lectern-connector.workers.dev/mcp`.

## Run your own copy

Claude connects from Anthropic's servers, not from your computer, so a server needs a public
HTTPS address. A free Cloudflare account gives you one at `https://lectern-connector.<you>.workers.dev`.

1. Create a free account at [dash.cloudflare.com](https://dash.cloudflare.com/sign-up).
2. In `connector/`, run `npx wrangler login` (opens the browser), set `ENCRYPTION_KEY` as above,
   then `npm run deploy`. Wrangler prints the address.
3. Check it: `npm run smoke -- https://lectern-connector.<you>.workers.dev/mcp`
4. In Claude: open [claude.ai/customize/connectors](https://claude.ai/customize/connectors) (or **Plugins**, then **Find and add more plugins** at the bottom) › **+ Add › Add custom connector**. Name it "Lectern",
   paste the address ending in `/mcp`, and add it. Claude finds the sign-in by itself.
   Run `npm run pair -- <address>` and type the code on the page that opens.
