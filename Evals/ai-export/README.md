# AI export evals

Lectern's **Evaluate My Answers with AI** and **Send my notes to AI** share a prompt plus the learner's answers and notes (`Quiz.report` in `PlayerCore/QuizReport.swift`). These evals check that an AI reading that text does what the learner asked.

Each fixture is an export exactly as the app makes it (`fixtures/<name>.md`), with a rubric next to it (`fixtures/<name>.rubric.md`).

## Running one by hand

1. Open a fresh chat with no other context (Claude, ChatGPT, Gemini).
2. Paste the whole fixture as the first message.
3. Check the reply against the rubric, item by item.

Each case's sample data is in `cases/<name>.json`. The app renders the fixtures itself: `EvalFixtureTests` in PlayerCore runs every case through `Quiz.report` and fails if a fixture differs from what the app would send. When the prompt in `QuizReport.swift` changes, write the fixtures again and rerun the evals:

```sh
cd Packages/PlayerCore && LECTERN_WRITE_FIXTURES=1 swift test --filter EvalFixtureTests
```

## Fixtures

| Fixture | What it covers |
|---|---|
| `mixed-quiz-notes` | Two episodes: three graded answers (one right, one wrong, one partial) and four notes (rehearse, more examples, hard quiz plus a Friday reminder, a plain thought). |
