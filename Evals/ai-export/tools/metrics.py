#!/usr/bin/env python3
"""Summarise one round of runs into a results table.

Usage: python3 Evals/ai-export/tools/metrics.py runs/<round>   (prints Markdown; also writes runs/<round>/results.md)

Reads runs/<round>/<provider>/<case>-rN.md (replies), runs/<round>/<provider>/metrics.jsonl (timings, when
recorded) and runs/<round>/grades/<case>.json (judge verdicts). Token counts are estimates (characters / 4),
and costs are API-price estimates for the same text; chat apps charge nothing per message, and hidden
reasoning tokens are not counted.
"""
import json
import pathlib
import statistics
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
# USD per million tokens (input, output), public list prices checked 2026-12-16.
PRICES = {
    "claude-opus": (4.0, 20.0),       # Claude Opus 5.5
    "chatgpt-gpt-6.2": (2.0, 10.0),   # assumed gpt-6.2-sol; Astra would be 4x
}
tok = lambda text: max(1, round(len(text) / 4))


def main(round_dir):
    rd = (ROOT / round_dir).resolve()
    grades = {p.stem: json.loads(p.read_text()) for p in sorted((rd / "grades").glob("*.json"))}
    rows, per_provider = [], {}
    for prov_dir in sorted(p for p in rd.iterdir() if p.is_dir() and p.name in PRICES):
        prov = prov_dir.name
        times = {}
        mfile = prov_dir / "metrics.jsonl"
        if mfile.exists():
            for line in mfile.read_text().splitlines():
                if line.strip():
                    m = json.loads(line)
                    times[(m["case"], str(m["run"]).lstrip("r"))] = m.get("seconds")
        cases = sorted({p.name.rsplit("-r", 1)[0] for p in prov_dir.glob("*-r?.md")})
        for case in cases:
            export = (ROOT / "fixtures" / f"{case}.md").read_text()
            runs = sorted(prov_dir.glob(f"{case}-r?.md"))
            verdicts = {str(r["run"]): r for r in grades.get(case, {}).get("runs", []) if r["provider"] == prov}
            passes, words, outs, secs, costs = 0, [], [], [], []
            for run in runs:
                n = run.stem.rsplit("-r", 1)[1]
                reply = run.read_text()
                v = verdicts.get(n)
                passes += bool(v and v["pass"])
                words.append(len(reply.split()))
                outs.append(tok(reply))
                pin, pout = PRICES[prov]
                costs.append((tok(export) * pin + tok(reply) * pout) / 1e6)
                if times.get((case, n)) is not None:
                    secs.append(times[(case, n)])
            graded = sum(1 for r in runs if verdicts.get(r.stem.rsplit("-r", 1)[1]))
            row = dict(case=case, prov=prov, passes=passes, n=len(runs), graded=graded,
                       consistent=passes in (0, graded), export_tok=tok(export),
                       words=statistics.mean(words), out_tok=statistics.mean(outs),
                       cost=statistics.mean(costs), secs=secs)
            rows.append(row)
            per_provider.setdefault(prov, []).append(row)
    out = ["| Case | Provider | Pass | Consistent | Export tokens | Reply words (avg) | Time s (avg / max) | Est. API cost per export |",
           "|---|---|---|---|---|---|---|---|"]
    for r in rows:
        t = f"{statistics.mean(r['secs']):.0f} / {max(r['secs']):.0f}" if r["secs"] else "n/a"
        out.append(f"| {r['case']} | {r['prov']} | {r['passes']}/{r['n']} | {'yes' if r['consistent'] else 'no'} | "
                   f"{r['export_tok']} | {r['words']:.0f} | {t} | ${r['cost']:.4f} |")
    out += ["", "| Provider | Pass | Cases passing 3/3 | Reply words (avg) | Time s (avg / max) | Est. API cost per export (avg) |",
            "|---|---|---|---|---|---|"]
    for prov, rs in per_provider.items():
        secs = [s for r in rs for s in r["secs"]]
        t = f"{statistics.mean(secs):.0f} / {max(secs):.0f}" if secs else "n/a"
        out.append(f"| {prov} | {sum(r['passes'] for r in rs)}/{sum(r['n'] for r in rs)} | "
                   f"{sum(r['passes'] == r['n'] for r in rs)}/{len(rs)} | {statistics.mean(r['words'] for r in rs):.0f} | "
                   f"{t} | ${statistics.mean(r['cost'] for r in rs):.4f} |")
    text = "\n".join(out) + "\n"
    (rd / "results.md").write_text(text)
    print(text)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "runs/v2-style")
