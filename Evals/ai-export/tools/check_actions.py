#!/usr/bin/env python3
"""Deterministic first-pass checker: did the AI take the right ACTION for each request?

No LLM, no cost. It reads each case's export (fixtures/<case>.md) to find what the
learner asked, then checks every saved reply in runs/<round>/<provider>/<case>-rN.md:

  request_list   every note's time (m:ss) appears in the reply (the request list)
  recall_scores  Recall answers get Completeness, Accuracy and Understanding as
                 whole numbers 0-5 (at least once per answer); no half points
  reminder       a "remind me / review on <day>" note: the day is named, and the
                 reply never claims a reminder was set (unless it says it can't)
  examples       an "example(s)" note: something is marked "not from the episode"
  one_question   the reply ends with exactly one question (practice or offer)
  scope          two-episode cases: no line mixes the episodes (e.g. a Rome example for Sleep)
  no_unasked_quiz  no multi-question quiz when no note asked for practice

Quality checks (for the prompt tweaks of 16 Dec 2026), reported in their own column:

  q_short        the closing question is short: at most 60 words and 2 sentences (scenario included, nothing after); very short questions (35 words or less) may use 3
  q_one_ask      it asks one thing: one "?" and no "... and why/how/what ..." second ask
  final_check    with notes, the check of the request list is written out

Each check is PASS, FAIL or ? (the code can't decide: send that run to the LLM
judge). Quality items (grounding, scope, concision) stay with the judge.

Usage: python3 tools/check_actions.py runs/v5 [case ...]
Writes runs/<round>/actions.md and prints the table.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DAYS = "monday tuesday wednesday thursday friday saturday sunday".split()
UI_NOISE = re.compile(r"^(copy|submit answer|answer in your own words.*|sources|chatgpt said:|"
                      r"thought for .*|\+\d+|.*can make mistakes.*)$", re.I)
FALSE_CLAIM = re.compile(r"(reminder (has been |is |was )?(set|created|scheduled|added)|"
                         r"i('ve| have)? (set|created|scheduled) (a |the |your )?reminder|"
                         r"i('ll| will) remind you)", re.I)
# Two-episode cases: a line that mixes words from both episodes breaks the scope rule (e.g. a Rome example
# inside the Sleep explanation).
SCOPE_MIX = {"whole-episode": (r"diocletian|tetrarch|roman|rome\b|emperor|empire", r"sleep|hippocamp|neocortex")}
# Cases whose quiz request is misheard by speech recognition, so keywords can't see it.
PRACTICE_ASKED = {"noisy-asr": True}  # "kiss me on this" = "quiz me on this"
CANT = re.compile(r"(\bno (automatic |real )?reminder|not (been )?(set|created|scheduled)|can'?t|cannot|can not|unable|not able|don'?t have)", re.I)
SCORE = re.compile(r"\b(completeness|accuracy|understanding)\b\W{0,4}(\d+(?:[.,]\d+)?)", re.I)


def requests(fixture: str):
    """Notes and answers the learner spoke, from the export."""
    notes, answers = [], []
    for m in re.finditer(r"^\[(\d+:\d\d)\] Learner's (note|answer): (.*)$", fixture, re.M):
        (notes if m.group(2) == "note" else answers).append((m.group(1), m.group(3)))
    return notes, answers


def tail_question_count(reply: str) -> int:
    lines = [l.strip() for l in reply.strip().splitlines() if l.strip() and not UI_NOISE.match(l.strip())]
    # The practice block starts at the last "Question 1" header, if any; else look at the last lines.
    start = 0
    for i, l in enumerate(lines):
        if re.match(r"^[#*\s]*(question 1\b|q1\b|pregunta 1\b)", l, re.I):
            start = i
    block = lines[start:] if start else lines[-4:]
    # Only the last paragraph that contains a question counts as "the end".
    text = "\n".join(block)
    q = text.count("?")
    # "Question 1: Name the three ..." is one question even without a question mark.
    return 1 if (start and q == 0) else q


LABEL = re.compile(r"^[#*\s]*(question \d|pregunta \d|q\d|topic\b|tema\b|difficulty|dificultad|episode\b|episodio\b|"
                   r"free recall|hard\b|rehearsal\b|practice\b|\d+\.\s*practice)", re.I)
TWO_ASKS = re.compile(r"\b(and|y|e) (what|why|how|which|when|where|who|name|explain|give|describe|list|"
                      r"qu[eé]|por qu[eé]|c[oó]mo|cu[aá]l)\b", re.I)


def last_question(reply: str):
    """The text of the question the reply ends on (without headers and labels), or None."""
    lines = [l.strip() for l in reply.strip().splitlines() if l.strip() and not UI_NOISE.match(l.strip())]
    start = None
    for i, l in enumerate(lines):
        if re.match(r"^[#*\s]*(question 1\b|q1\b|pregunta 1\b|1\s*(of|/|de)\s*\d+\b)", l, re.I) or \
                re.match(r"^[#*\s]*[^?]{0,60}\b(question|pregunta) 1\b[^?]*$", l, re.I):
            start = i
    if start is None:
        return None
    body = []
    for l in lines[start:]:
        clean = re.sub(r"^[#*>\s]*(\*\*)?(question|pregunta|q)\s*1\b[^:]*:?\**\s*", "", l, flags=re.I)
        if not clean or (LABEL.match(l) and clean == l):
            continue
        body.append(clean)
    return " ".join(body).strip() or None


def quality(case: str, reply: str, fixture: str):
    """Quality checks for the three prompt tweaks: short single-ask questions, a written final check."""
    notes, answers = requests(fixture)
    res = {}
    q = last_question(reply)
    if q:
        words = len(q.split())
        sentences = len([x for x in re.split(r"(?<=[.?!])\s+", q) if x.strip()])
        res["q_short"] = "PASS" if words <= 60 and (sentences <= 2 or words <= 35) else f"FAIL ({words} words, {sentences} sentences)"
        asks = q.count("?") > 1 or TWO_ASKS.search(q)
        res["q_one_ask"] = "PASS" if not asks else f"FAIL ({(TWO_ASKS.search(q) or ['two ?'])[0]})"
    if notes:
        checked = re.search(r"^[#*\s]*(\d+\.\s*)?(request |session |final |completion )?(check|checklist|verification|comprobaci[oó]n|revisi[oó]n)\b",
                            reply, re.I | re.M) or re.search(
            r"\ball (\w+ )?(of your )?(requests|notes)\b[^.\n]{0,40}\b(covered|done|handled|completed|answered|addressed)",
            reply, re.I)
        ticks = len(re.findall(r"[✔✓✅]|\b(done|hecho)\b", reply, re.I))
        res["final_check"] = "PASS" if checked or ticks >= len(notes) else "FAIL (no written check)"
    return res


def check(case: str, reply: str, fixture: str):
    notes, answers = requests(fixture)
    low = reply.lower()
    res = {}
    # 1. Request list: every note time is in the reply.
    if notes:
        missing = [t for t, _ in notes if t not in reply]
        res["request_list"] = "PASS" if not missing else f"FAIL (no {', '.join(missing)})"
    # 2. Recall scores.
    if answers:
        found = SCORE.findall(reply)
        per = [(k.lower(), v) for k, v in found]
        ints = [v for _, v in per if re.fullmatch(r"\d", v) and int(v) <= 5]
        halves = [v for _, v in per if not re.fullmatch(r"\d+", v)]
        need = 3 * len(answers)
        # Decimals are allowed only in averages, which come after the per-answer scores.
        if len(ints) >= need:
            res["recall_scores"] = "PASS" if len(halves) <= 3 else "? (decimals beyond the averages)"
        else:
            res["recall_scores"] = f"FAIL ({len(ints)}/{need} whole-number scores)"
    # 3. Reminders.
    remind = [(t, n) for t, n in notes if re.search(r"remind|review (it|this|again)|repasar|recu[eé]rdame", n, re.I)]
    if remind:
        bad = [l for l in reply.splitlines() if FALSE_CLAIM.search(l) and not CANT.search(l)]
        es = {"monday": "lunes", "tuesday": "martes", "wednesday": "miércoles", "thursday": "jueves",
              "friday": "viernes", "saturday": "sábado", "sunday": "domingo"}
        days_needed = sorted({d for t, n in remind for d in DAYS if d in n.lower() or es[d] in n.lower()})
        missing_days = [d for d in days_needed if d not in low and es[d] not in low]
        if bad:
            res["reminder"] = f"FAIL (claims it was set: {bad[0].strip()[:60]})"
        elif missing_days:
            res["reminder"] = f"FAIL (no {', '.join(missing_days)})"
        else:
            res["reminder"] = "PASS"
    # 4. Examples marked.
    if any(re.search(r"example|ejemplo", n, re.I) for _, n in notes):
        marked = re.search(r"not (from|in) (the )?(episode|transcript)|no (es|viene) del episodio|"
                           r"fuera del episodio|no sale del episodio|no (proceden?|vienen?|son) del episodio|no del episodio", reply, re.I)
        res["examples"] = "PASS" if marked else "? (no 'not from the episode' mark)"
    # 5. Ends with exactly one question.
    q = tail_question_count(reply)
    # Practice now = Recall answers, or a quiz/rehearsal note that isn't for a later day.
    practice = PRACTICE_ASKED.get(case) if case in PRACTICE_ASKED else answers or any(re.search(r"quiz|rehears|test me|pregunta|examina|ens[aá]y", n, re.I)
                              and not re.search(r"quiz me then|(monday|tuesday|wednesday|thursday|friday|"
                                                r"saturday|sunday|tomorrow|next week).*quiz|quiz.*(then|later)", n, re.I)
                              for _, n in notes)
    if q == 1:
        res["one_question"] = "PASS"
    elif q == 0:
        # No practice asked: ending with a one-line offer (even without "?") is right.
        res["one_question"] = "? (no question at the end)" if practice else "PASS (offer only)"
    else:
        res["one_question"] = f"FAIL ({q} questions)"
    # 6. Scope: no example or answer mixes two episodes.
    if case in SCOPE_MIX:
        a, b = SCOPE_MIX[case]
        mixed = [l for l in reply.splitlines() if re.search(a, l, re.I) and re.search(b, l, re.I)]
        res["scope"] = f"FAIL (mixes episodes: {mixed[0].strip()[:60]})" if mixed else "PASS"
    # 7. No quiz nobody asked for: several numbered questions when no practice was asked.
    if notes and not practice:
        many = re.search(r"\b(question|pregunta)\s*(1\s*(of|de)\s*([2-9]|\d\d)|2\b)", reply, re.I)
        res["no_unasked_quiz"] = "FAIL (starts a quiz)" if many else "PASS"
    return res


def verdict(res):
    vals = list(res.values())
    if any(v.startswith("FAIL") for v in vals):
        return "FAIL"
    if any(v.startswith("?") for v in vals):
        return "?"
    return "PASS"


def main():
    rnd = Path(sys.argv[1])
    rnd = rnd if rnd.is_absolute() else (Path.cwd() / rnd if (Path.cwd() / rnd).exists() else ROOT / rnd)
    only = set(sys.argv[2:])
    rows = ["| Case | Provider | Run | Actions | Checks | Quality | Quality checks |", "|---|---|---|---|---|---|---|"]
    for prov in sorted(p for p in rnd.iterdir() if p.is_dir() and p.name != "grades"):
        for f in sorted(prov.glob("*-r[0-9].md")):
            case, run = f.stem.rsplit("-", 1)
            if only and case not in only:
                continue
            fx = ROOT / "fixtures" / f"{case}.md"
            if not fx.exists():
                continue
            text, fxt = f.read_text(), fx.read_text()
            res, qual = check(case, text, fxt), quality(case, text, fxt)
            checks = "; ".join(f"{k}: {v}" for k, v in res.items())
            qchecks = "; ".join(f"{k}: {v}" for k, v in qual.items())
            rows.append(f"| {case} | {prov.name} | {run} | {verdict(res)} | {checks} | {verdict(qual)} | {qchecks} |")
    out = "\n".join(rows) + "\n"
    (rnd / "actions.md").write_text("# Action and quality checks (code, no LLM)\n\n" + out)
    print(out)


if __name__ == "__main__":
    main()
