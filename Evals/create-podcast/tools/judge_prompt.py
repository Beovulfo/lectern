#!/usr/bin/env python3
"""Builds the tone judge's prompt for one "Create podcast from…" zip. The judge is an LLM, used only
for what code can't check (does it sound natural, is it easy to follow, is it appealing).

Usage: check_zip.py first, then: judge_prompt.py <file.zip> [--language Spanish] > judge.txt
Paste judge.txt into a fresh chat with a different model from the one that made the zip, and
save its JSON reply next to the zip as <case>-rN.judge.json.
"""
import re
import sys
import zipfile
from pathlib import Path, PurePosixPath

RUBRIC = Path(__file__).resolve().parent.parent / "judge.md"


def transcript(text):
    """The spoken words of a WebVTT file, one cue per line, without times."""
    lines = []
    for block in re.split(r"\n\s*\n", text.replace("\r\n", "\n")):
        rows = [row for row in block.split("\n") if row.strip()]
        for index, row in enumerate(rows):
            if "-->" in row:
                lines.append(" ".join(rows[index + 1:]).strip())
                break
    return "\n".join(lines)


def main(argv):
    language = argv[argv.index("--language") + 1] if "--language" in argv else "the source's language"
    with zipfile.ZipFile(argv[0]) as archive:
        names = sorted(n for n in archive.namelist() if n.endswith(".vtt") and not n.endswith(".chapters.vtt"))
        episodes = [(PurePosixPath(n).stem, transcript(archive.read(n).decode("utf-8"))) for n in names]
    parts = [RUBRIC.read_text(encoding="utf-8").replace("{language}", language), "\n# Transcripts\n"]
    for stem, text in episodes:
        parts.append(f"\n## Episode {stem}\n\n{text}\n")
    sys.stdout.write("".join(parts))


if __name__ == "__main__":
    main(sys.argv[1:])
