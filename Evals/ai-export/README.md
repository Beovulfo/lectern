# AI export evals

Lectern's **Check my answers with AI** and **Send my notes to AI** share a prompt plus the learner's answers and notes (`Quiz.report` in `PlayerCore/QuizReport.swift`). These evals check that an AI reading that text does what the learner asked.

Each fixture is an export exactly as the app makes it (`fixtures/<name>.md`), with a rubric next to it (`fixtures/<name>.rubric.md`).

## Running one by hand

1. Open a fresh chat with no other context (Claude, ChatGPT, Gemini).
2. Paste the whole fixture as the first message.
3. Check the reply against the rubric, item by item.

When the prompt in `QuizReport.swift` changes, regenerate the fixtures with the same sample data and run them again.

## Fixtures

| Fixture | What it covers |
|---|---|
| `mixed-quiz-notes` | Two episodes: three graded answers (one right, one wrong, one partial) and four notes (rehearse, more examples, hard quiz plus a Friday reminder, a plain thought). |
