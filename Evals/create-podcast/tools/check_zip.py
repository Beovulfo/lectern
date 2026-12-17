#!/usr/bin/env python3
"""Checks a "Create podcast from…" zip the way Lectern will read it. Code only, no LLM.

Usage: check_zip.py <file.zip> [more.zip ...] [--json out.json]

Each zip passes when every check below passes. Audio length needs ffprobe (from ffmpeg);
without it, audio is only checked to exist and not be empty.
"""
import json
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import zipfile
from pathlib import PurePosixPath

AUDIO = {".m4a", ".mp3", ".aac", ".wav", ".m4b"}
NUMBERED = re.compile(r"^\d{2,3} \S")
# The prompt asks 4 to 6 minutes; 15 s of slack for intros and pauses.
MIN_SECONDS, MAX_SECONDS = 4 * 60 - 15, 6 * 60 + 15
# Natural speech is about 130 to 170 words a minute; outside 110 to 200 sounds rushed or padded.
MIN_WPM, MAX_WPM = 110, 200
WRITTEN = re.compile(r"https?://|www\.|^\s*(?:[-*•]|\d+[.)])\s", re.MULTILINE)
TIME = re.compile(r"(?:(\d+):)?(\d{1,2}):(\d{2})[.,](\d{3})")


def seconds(stamp):
    hours, minutes, secs, millis = TIME.fullmatch(stamp.strip()).groups()
    return int(hours or 0) * 3600 + int(minutes) * 60 + int(secs) + int(millis) / 1000


def cues(text):
    """(start, end, text) for each cue of a WebVTT file; raises ValueError when it isn't one."""
    if not text.lstrip("\ufeff").startswith("WEBVTT"):
        raise ValueError("doesn't start with WEBVTT")
    found = []
    for block in re.split(r"\n\s*\n", text.replace("\r\n", "\n")):
        lines = [line for line in block.split("\n") if line.strip()]
        for index, line in enumerate(lines):
            if "-->" in line:
                start, end = (part.split()[0] for part in line.split("-->"))
                found.append((seconds(start), seconds(end), " ".join(lines[index + 1:]).strip()))
                break
    return found


def duration(data, suffix):
    """Audio length in seconds with ffprobe, or None when ffprobe isn't installed."""
    if not shutil.which("ffprobe"):
        return None
    # A real file, not a pipe: an .m4a often keeps its index at the end.
    with tempfile.NamedTemporaryFile(suffix=suffix) as handle:
        handle.write(data)
        handle.flush()
        result = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration",
                                 "-of", "csv=p=0", handle.name], capture_output=True, text=True)
    try:
        return float(result.stdout.strip())
    except ValueError:
        return 0.0


def png_size(data):
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        return None
    return struct.unpack(">II", data[16:24])


def check(path):
    results = []

    def record(name, ok, detail=""):
        results.append({"check": name, "ok": bool(ok), "detail": detail})

    with zipfile.ZipFile(path) as archive:
        files = {PurePosixPath(n): archive.read(n) for n in archive.namelist()
                 if not n.endswith("/") and "__MACOSX" not in n and not PurePosixPath(n).name.startswith(".")}
    folders = {p.parent for p in files}
    record("one folder", len(folders) == 1, ", ".join(sorted(str(f) for f in folders)))
    by_name = {p.name: data for p, data in files.items()}

    audio = sorted(name for name in by_name if PurePosixPath(name).suffix.lower() in AUDIO)
    record("has episodes", len(audio) >= 2, f"{len(audio)} audio files")
    numbers = [int(name.split(" ")[0]) for name in audio if NUMBERED.match(name)]
    record("numbered in order", len(numbers) == len(audio) and numbers == list(range(1, len(audio) + 1)),
           ", ".join(audio))

    for name in audio:
        stem, suffix = PurePosixPath(name).stem, PurePosixPath(name).suffix.lower()
        data = by_name[name]
        length = duration(data, suffix)
        playable = len(data) > 10_000 and (length is None or length > 30)
        record(f"{name}: audio plays", playable,
               f"{len(data) // 1024} KB" + ("" if length is None else f", {length / 60:.1f} min"))
        if length:
            record(f"{name}: about 5 minutes (4 to 6)", MIN_SECONDS <= length <= MAX_SECONDS, f"{length / 60:.1f} min")

        transcript = by_name.get(f"{stem}.vtt")
        try:
            lines = cues(transcript.decode("utf-8")) if transcript else []
            ordered = all(a[0] <= b[0] for a, b in zip(lines, lines[1:]))
            inside = not length or (lines and lines[-1][1] <= length + 3)
            covers = not length or (lines and lines[-1][1] >= 0.8 * length)
            record(f"{name}: timed transcript", transcript and len(lines) >= 5 and ordered and inside and covers,
                   f"{len(lines)} cues" + (f", ends {lines[-1][1]:.0f}s" if lines else ""))
            spoken = " ".join(line[2] for line in lines)
            words = len(spoken.split())
            if length and words:
                pace = words / (length / 60)
                record(f"{name}: natural pace", MIN_WPM <= pace <= MAX_WPM, f"{pace:.0f} words/min")
            sentences = [s for s in re.split(r"[.!?¿¡]+\s", spoken) if s.strip()]
            average = words / max(len(sentences), 1)
            written = WRITTEN.findall("\n".join(line[2] for line in lines))
            record(f"{name}: sounds spoken", words and average <= 25 and not written,
                   f"{average:.0f} words/sentence" + (f", read out: {written[:3]}" if written else ""))
        except (ValueError, AttributeError) as error:
            record(f"{name}: timed transcript", False, str(error))

        chapters = by_name.get(f"{stem}.chapters.vtt")
        try:
            topics = cues(chapters.decode("utf-8")) if chapters else []
            starts = [t[0] for t in topics]
            good = (3 <= len(topics) <= 6 and starts[0] <= 1 and starts == sorted(set(starts))
                    and (not length or starts[-1] < length)
                    and all(0 < len(t[2]) <= 60 for t in topics))
            record(f"{name}: topics", good, " | ".join(f"{t[0]:.0f}s {t[2]}" for t in topics))
        except (ValueError, AttributeError) as error:
            record(f"{name}: topics", False, str(error))

    stems = {PurePosixPath(name).stem for name in audio}
    complete = all(f"{stem}.vtt" in by_name and f"{stem}.chapters.vtt" in by_name for stem in stems)
    record("every episode has audio, transcript and topics", bool(stems) and complete,
           ", ".join(sorted(stem for stem in stems if f"{stem}.chapters.vtt" not in by_name
                            or f"{stem}.vtt" not in by_name)))

    cover = by_name.get("cover.png")
    size = png_size(cover) if cover else None
    record("cover.png", size is not None and size[0] == size[1] and size[0] >= 512,
           "missing" if cover is None else f"{size[0]}x{size[1]}" if size else "not a PNG")
    return {"zip": str(path), "passed": all(r["ok"] for r in results), "checks": results}


def main(argv):
    out = None
    if "--json" in argv:
        out = argv[argv.index("--json") + 1]
        argv = argv[:argv.index("--json")]
    reports = [check(p) for p in argv]
    for report in reports:
        print(f"\n{'PASS' if report['passed'] else 'FAIL'}  {report['zip']}")
        for r in report["checks"]:
            print(f"  {'ok ' if r['ok'] else 'NO '} {r['check']}  {r['detail']}")
    if out:
        with open(out, "w", encoding="utf-8") as handle:
            json.dump(reports, handle, indent=2, ensure_ascii=False)
    return 0 if all(r["passed"] for r in reports) else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
