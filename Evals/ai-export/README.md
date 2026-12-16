# AI export evals

Lectern is **AI-ready**: after a study session, **Evaluate My Answers with AI** (Recall) and **Send my notes to AI** (Lectern mode) export one text: a prompt, the transcript of what you heard, and what you said after each topic. You paste it into the AI you already use. These evals check that the major chat AIs do what the learner asked, every time.

## Results (16 Dec 2026, prompt at 2d4f26b)

Each export was pasted as the first message of a fresh chat: **13 cases × 3 runs per model**. **Right actions** means that code checks (`tools/check_actions.py`, no LLM) found every request handled: each note in the request list, Recall answers scored as whole numbers 0 to 5 on Completeness, Accuracy and Understanding, a reminder that names the day and isn't claimed as set, added examples marked "not from the episode", one question at the end, and no quiz nobody asked for.

| Model | Right actions, all cases | Hard mixed case (merge gate) | Time to full reply, hard case | Est. API cost per export, hard case |
|---|---|---|---|---|
| Claude Opus 5.5 | **39/39** | **3/3** | not measured | ~$0.037 |
| ChatGPT GPT-6.2 (chat, temporary) | **39/39** | **3/3** | 48 s avg, 55 s max | ~$0.018 |

The hard mixed case (`mixed-quiz-notes`) puts Recall answers and Lectern-mode notes in one export: rehearse, more examples, a hard quiz, a Friday reminder, and a thought. In the chat apps the learner pays nothing per message. The cost column is only what the API would charge for the export and the reply. Per-run details: `runs/v5/actions.md`. Per-case time, reply length and cost: `runs/v5/results.md`.

**Quality (optional LLM judge, stricter):** Opus 34/39 and GPT-6.2 20/26 graded. What's left is style, not actions: GPT's hard questions run long, some inline analogies aren't marked "not from the episode", and Opus sometimes skips writing out the final check. Details in `runs/v5/grades/`.

**Later (issue #93):** rerun the isolated cases' quality, add Apple's on-device model (small context: report which exports don't fit), and add a case with voice notes recorded outside a pause.

## How it works

```
cases/<name>.json  ──(app: Quiz.report)──▶  fixtures/<name>.md  ──(paste in a fresh chat, 3×)──▶  runs/<round>/<provider>/<name>-rN.md
                                                    │                                                        │
                                       fixtures/<name>.rubric.md + RUBRIC.md ──────(judge)──────▶  runs/<round>/grades/<name>.json
                                                                                                              │
                                                                                  tools/metrics.py ──▶  runs/<round>/results.md
```

1. **Cases** (`cases/*.json`): realistic study sessions: episodes, topics, transcripts, and what the learner said (an answer or a note), all in a small JSON schema.
2. **Fixtures** (`fixtures/*.md`): the exact text the app exports for each case. The app renders them itself: `EvalFixtureTests` runs every case through `Quiz.report` and fails if a fixture is stale. After a prompt change: `cd Packages/PlayerCore && LECTERN_WRITE_FIXTURES=1 swift test --filter EvalFixtureTests`.
3. **Runs**: each fixture is pasted as the first message of a fresh chat, **3 times per model** because replies aren't deterministic. Nothing else is said; the reply is saved as is.
4. **Grading**: an LLM judge checks each reply against the common rubric (`RUBRIC.md`) and the case's rubric (`fixtures/<name>.rubric.md`): pass only if every item passes. A provider passes a case when all 3 runs pass.
5. **Action checks first, no LLM** (`tools/check_actions.py runs/<round> [case]`): plain code checks that the AI took the right action for every request: each note's time is in the request list; Recall answers get Completeness, Accuracy and Understanding as whole numbers 0 to 5; a reminder names the day and is never claimed as set; added examples are marked "not from the episode"; the reply ends with exactly one question; no quiz starts when none was asked. Free and instant, so it reruns on every prompt change. A run marked `?` is one the code can't decide: only those go to the LLM judge. Writes `runs/<round>/actions.md`. Checked against the judge on `v2-style`: it catches every unrequested quiz the judge found.
6. **Metrics** (`tools/metrics.py runs/<round>`): pass rate, consistency across the 3 runs, export size, reply length, time to full reply, and an estimated API cost.

## Cases

| Case | What the learner did | What a good reply does |
|---|---|---|
| `answers-graded` | Recall: explained three topics from memory (one right, one wrong, one partial) | Evaluates each answer: key points covered or missed, whole-number Completeness / Accuracy / Understanding, quotes the transcript for mistakes |
| `quiz-me` | Lectern mode note "Quiz me on this" on two topics, one topic skipped | Quiz at the end, 2–3 questions per topic, one at a time |
| `hard-quiz` | "Test me hard" | Apply-or-explain questions, still short |
| `rehearsal` | Three ways of saying "rehearse this" | All three topics in the rehearsal |
| `explain-again` | "Explain like I'm twelve", "more examples", "OK that made sense" | Simple explanations, marked analogies, no unrequested quiz |
| `reminders` | Tomorrow, next week, Monday + quiz then | Correct dates, honest about not setting reminders, quiz deferred |
| `summary` | "Three bullet points", "summary please", "the key number" | Summaries from the transcript, no quiz |
| `thoughts-questions` | A wrong idea, a question beyond the episode, a right idea | Corrects, flags outside knowledge, confirms |
| `spanish-notes` | English episode, notes in Spanish | Whole reply in Spanish |
| `noisy-asr` | "Kiss me on this", "leaver", "fry day", a missing transcript | Reads them as quiz me / lever / Friday, says what it assumed |
| `multi-request` | One note with three requests, one with a question beyond the episode | Does all of them |
| `mixed-quiz-notes` | Answers and notes across two episodes | Grades, acts on notes, keeps episodes apart |
| `whole-episode` | "Quiz me on everything in this episode" + a topic note in another episode | Quiz covers every topic of that episode, nothing from the other |

## What we adopted from OpenAI's eval best practices

From [Evaluation best practices](https://developers.openai.com/api/docs/guides/evaluation-best-practices?api-mode=responses):

- **Objective first**: success = every request in the export is handled, per topic, grounded in the transcript, in the learner's language, ending with one question. Written down before running (`RUBRIC.md`).
- **Eval-driven development**: every prompt change in `QuizReport.swift` regenerates the fixtures (enforced by a test) and gets a new round in `runs/`.
- **Typical, edge and adversarial cases**: multilingual notes, speech-recognition typos, several intents in one note, a missing transcript, requests the prompt never names (summary, "made sense"), whole-episode scope.
- **Code checks before model grading**: deterministic checks for the actions decide most runs for free; only runs the code can't decide go to the LLM judge.
- **Pass/fail rubric judge, not open-ended scores**: the judge gives pass/fail per item with a short reason, which is more reliable than a 1–10 score.
- **Calibration against a human**: the judge's verdicts are spot-checked by reading the replies; disagreements are fixed in the rubric. Known risk: the judge is a Claude model grading Claude and ChatGPT, so it may favour Claude's style. Spot checks focus on Claude passes and ChatGPT fails for that reason.
- **Watch verbosity bias**: reply length is reported next to the verdict, and concision is its own rubric item.
- **Nondeterminism**: 3 fresh runs per case and model; consistency is a metric.
- **Grow the set**: new failure modes become new cases (issue #93).

## Metrics

| Metric | How |
|---|---|
| Pass rate | Runs passing every rubric item / runs |
| Consistency | All 3 runs of a case agree |
| Export size | Tokens in the fixture (characters / 4) |
| Reply length | Words in the reply |
| Time to full reply | From send to the reply settling (ChatGPT, measured in the page) |
| Estimated API cost | Export and reply tokens × public API prices. In the chat apps the learner pays nothing per message; hidden reasoning tokens aren't counted |

## How the runs are done

- **Claude Opus 5.5**: a fresh session per run with no tools or memory, given only the fixture as the user's message.
- **ChatGPT GPT-6.2**: the learner's real web app, a new **temporary chat** per run, default Chat mode and Medium effort, one run at a time. Pasted as a paste event; the reply is read from the page (rendered widgets and tables come out flattened).
- Running one by hand: open a fresh chat, paste the fixture, compare the reply with the rubric item by item.

## Prompt history

| Round | Prompt | Result | What changed next, and why |
|---|---|---|---|
| `v1-original` | First export prompt | Baseline only | Added a Style section (concise, plain words, no filler) |
| `v2-style` | + Style | Claude Opus 36/36, GPT-6.2 23/36 | GPT started quizzes nobody asked for and left added examples unmarked. Fixes: skip practice when no quiz was asked; mark anything not from the episode; whole-number scores; hard questions stay short; only say a reminder is set if it really is; a quiz asked for a later day goes on the review list |
| `v3-fixes` | + those fixes | GPT-6.2 run 1 only (timed), superseded the same evening | Toni: Recall answers judged as free recall (key points, Completeness / Accuracy / Understanding); notes export the whole episode; requests stay within one episode; timed transcript with when each thing was said |
| `v4-timeline` | + all of that (3d346ec) | Superseded by v5 the same evening | Toni: speaker labels "Episode / Lectern / Learner's answer / Learner's note"; request list first, final check |
| `v5` | + labels, request list (2d4f26b) | **Actions: Opus 39/39, GPT-6.2 39/39** (`runs/v5/actions.md`). Judge (quality, optional): Opus 34/39, GPT-6.2 20/26 graded | Quality wobbles left: GPT's hard questions run long; inline analogies sometimes unmarked; Opus sometimes skips writing the final check |

**Merge gate** (Toni, 16 Dec 2026): the hard mixed case, `mixed-quiz-notes` (Recall answers and Lectern-mode notes in one export: rehearse, examples, hard quiz, Friday reminder, a thought), must pass the action checks on 3 of 3 runs for each model. The other cases stay here and are rerun later (issue 93), together with Apple's on-device model.

Results for each round are in `runs/<round>/results.md`.
