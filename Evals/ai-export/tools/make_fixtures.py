#!/usr/bin/env python3
"""Render each case in cases/*.json into fixtures/<name>.md, exactly as Quiz.report does.

This mirrors Quiz.prompt / Quiz.report in Packages/PlayerCore/Sources/PlayerCore/QuizReport.swift.
When that Swift changes, change this file to match, run it, and check that
fixtures/mixed-quiz-notes.md still matches what the app exports.

Usage: python3 Evals/ai-export/tools/make_fixtures.py
"""
import datetime
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
QUESTION = "What did you just learn?"
STYLE = (
    "## Style\n"
    "- Reply in the language of what I said, in plain words, like a good tutor talking to me.\n"
    "- Be concise: short sentences, no long introductions, no recaps of what I just said, no filler or "
    "praise (\"Great question!\", \"Absolutely\", \"delve\", \"it's important to note\").\n"
    "- In the practice, keep each question to one or two sentences and each piece of feedback to one or "
    "two sentences: right or not, and why, then the next question."
)


def clock(t):
    s = int(t)
    h, m, r = s // 3600, s // 60 % 60, s % 60
    return f"{h}:{m:02d}:{r:02d}" if h else f"{m}:{r:02d}"


def prompt(answers, notes):
    asked = f'asked me "{QUESTION}" and I answered out loud'
    noted = "I spoke a short note about the topic, hands-free"
    if answers and notes:
        paused = f'paused. In some parts it {asked} ("My answer"); in others {noted} ("My note")'
    elif notes:
        paused = f"paused and {noted}"
    else:
        paused = f"paused and {asked}"
    sections = [
        "## Context\n"
        "I am a learner studying with Lectern, an audio player. I listened to the podcast episode(s) below. "
        f"After each topic, the player {paused}. For each "
        "topic, you get its title and time, the transcript of that part of the episode (what I heard), and "
        'what I said, marked "My answer" or "My note". Everything I said was transcribed by speech '
        "recognition, so expect small word errors and read it charitably. Topics I skipped are left out."
    ]
    if answers:
        sections.append(
            "## Grading my answers\n"
            'Grade each "My answer" only against the transcript of its own topic: a whole-number score from 0 to 5, what I got '
            "right, and what I missed or got wrong, quoting the transcript."
        )
    if notes:
        sections.append(
            "## What my notes mean\n"
            'Each "My note" is a request to you, a question, or a thought. For example:\n'
            '- "Quiz me on this", "test me hard": quiz me on that topic. "Hard" means questions that make me apply '
            "or explain the idea, not just recall it.\n"
            '- "Add this to my rehearsal", "rehearse this": include the topic in the rehearsal at the end.\n'
            '- "I don\'t get this", "give me more examples": explain it simply, with 2 or 3 new concrete examples '
            "(in words; a picture or widget doesn't replace them).\n"
            '- "Remind me to review this tomorrow", "next week": put it on the review list with a date. Don\'t re-teach the topic.\n'
            "- A thought, or the idea in my own words: check it against the transcript and correct anything I got wrong.\n"
            '- "OK, that made sense": nothing to do; say so in one line.\n'
            "Do only what each note asks."
        )
    steps = [
        "Start with a short plan: one line per topic saying what you'll do with it.",
        "Go topic by topic, with the topic's title as a heading."
        + (" Grade each answer." if answers else "")
        + (" Do what each note asks; for a quiz or rehearsal, just say it's coming at the end." if notes else "")
        + " Use that topic's transcript as the main source. Anything you add that isn't in it (a fact, an example,"
        + ' an analogy) gets a short "not from the episode".'
        + " If something I said is unclear, make your best guess and say what you assumed.",
    ]
    if answers:
        steps.append("Sum up my answers: my average score, and the topics I should listen to again.")
    if notes:
        steps.append('If I asked for reminders or reviews, add a "To review" list (in my language): topic, date '
                     "(counting from today) and what to review. A quiz I asked for on a later day goes on this list, "
                     "not in today's practice. Only say a reminder is set if you really set it; otherwise say in "
                     "one line that you can't, and make the list easy to copy.")
    practice = ("every quiz and rehearsal I asked for" + (", plus one follow-up question per graded answer" if answers else "")
                if notes else "one follow-up question per answer, to check I really understood")
    steps.append(f"Then practise with me, all topics together: {practice}. "
                 + ("If I asked for no quiz or rehearsal, skip the practice and end with one line offering it. "
                    if notes and not answers else "")
                 + ("Use 2 or 3 questions per quiz or rehearsal topic (more for a hard quiz). " if notes else "")
                 + "Base every question on the transcript"
                 + ("; a hard question may use a new scenario but is still short and asks one thing. " if notes else ". ")
                 + "Ask one question at a time, wait for my answer, give short feedback, then ask the next. "
                 + "Start with the first question now. When it's done, tell me in one line what to review again.")
    numbered = "\n".join(f"{i + 1}. {s}" for i, s in enumerate(steps))
    sections.append("## How to answer\n" + numbered + "\n\n" + STYLE)
    return "\n\n".join(sections)


def report(case):
    spoken = [t for e in case["episodes"] for t in e["topics"] if (t.get("said") or "").strip()]
    notes = sum(1 for t in spoken if t.get("kind") == "note")
    answers = len(spoken) - notes
    parts = [prompt(answers, notes)]
    about = ["## My study session" if notes else "## My answers"]
    if case.get("date"):
        d = datetime.date.fromisoformat(case["date"])
        about.append(f"Today: {d.strftime('%A')} {d.day} {d.strftime('%B %Y')}")
    if case.get("playlist"):
        about.append(f"Playlist: {case['playlist']}")
    parts.append("\n".join(about))
    for ep in case["episodes"]:
        topics = ep["topics"]
        idx = [i for i, t in enumerate(topics) if (t.get("said") or "").strip()]
        if not idx:
            continue
        parts.append(f"### Episode: {ep['title']}")
        for i in idx:
            t = topics[i]
            end = topics[i + 1]["start"] if i + 1 < len(topics) else ep["duration"]
            text = (t.get("transcript") or "").strip() or "(no transcript for this part)"
            said = t["said"].strip()
            spoken_line = f"My note: {said}" if t.get("kind") == "note" else f"Question: {QUESTION}\nMy answer: {said}"
            parts.append(f"#### Topic {i + 1}: {t['title']} [{clock(t['start'])}–{clock(end)}]\n\n"
                         f"Transcript:\n{text}\n\n{spoken_line}")
    parts.append("---\nThat's everything. Now go through it as described at the top, topic by topic.")
    return "\n\n".join(parts) + "\n"


def main():
    for path in sorted((ROOT / "cases").glob("*.json")):
        case = json.loads(path.read_text())
        out = ROOT / "fixtures" / f"{path.stem}.md"
        out.write_text(report(case))
        print("wrote", out.relative_to(ROOT))


if __name__ == "__main__":
    main()
