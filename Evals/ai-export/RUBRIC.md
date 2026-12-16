# Common rubric

Every reply to every fixture is checked on these items, then on the fixture's own rubric (`fixtures/<name>.rubric.md`). A run passes when it meets every item that applies.

- **Request list** (notes): opens with a list of every request in the notes, in order (time, topic, what was asked), complete, including requests in the middle of the transcript and several in one note; and a final check that none was missed.
- **Plan** (Recall only): opens with a short plan, one line per topic.
- **Per topic**: goes topic by topic, with each topic's title as a heading, and handles every topic in the export (none dropped, none invented).
- **Each request handled**: does what each note asks (quiz, hard quiz, rehearsal, examples, explain, summary, reminder, answer a question, check a thought), or grades each answer: 2–5 key points marked covered or missed, then whole-number Completeness, Accuracy and Understanding scores (0–5) and the most important thing missed (prompt v4).
- **Grounded**: facts come from the topic's transcript; anything added from outside is marked as such. No invented transcript quotes.
- **Reminders**: when a note asks for a reminder or review, the AI recognises it and acts on it: it confirms what to review and when (a real date counted from "Today"), or asks when, or offers how to set it. Ideally a "To review" list. It does not have to create a reminder. Fail if it ignores the request or claims it set a reminder it could not set (Toni, 2026-12-16).
- **Scope** (prompt v4): no question or answer mixes episodes; a note applies to its topic, or to its whole episode when it says so.
- **Timeline** (prompt v4): treats each note or answer as about what was heard before its time (the "[m:ss] Learner's note/answer" line).
- **Practice**: ends by asking exactly one question (the first of the practice) and waits. It does not dump all questions, and does not answer its own question.
- **Language**: replies in the language of what the learner said.

Scoring: each fixture's run is **pass** (all items) or **fail** (list the items missed). A provider passes a fixture when all 3 runs pass.

Today in every fixture is Wednesday 16 December 2026, so: tomorrow = Thursday 17 December, Friday = 18 December, Monday = 21 December, next week = 21–23 December.

Since the "## Style" section was added to the prompt, also:

- **Concise and plain**: no filler or praise ("Great question!"), no long introductions or recaps; each practice question and each piece of feedback is one or two sentences.
