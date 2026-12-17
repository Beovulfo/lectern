# "Create podcast from…" evals

The Lectern connector offers one prompt, **Create podcast from…** (`create_podcast_from` in
`connector/src/prompts.ts`). You give it a link, a PDF or a topic, and your AI makes a study
podcast series that Lectern opens as is: numbered episodes with audio, a timed transcript and
topics for each, and a cover, in one zip. These evals check that the AI really delivers that.

## Cases

`cases.json`: a web page, an attached PDF, and a topic only in Spanish. Each is run 2 times per
model, each in a fresh chat with the connector's prompt and nothing else.

## Code checks (no LLM, free)

`tools/check_zip.py run.zip` reads the zip the way Lectern reads a folder. A run passes when all of these hold:

| Check | Why |
|---|---|
| One folder, 2+ audio files numbered `01 …`, `02 …` in order | Lectern plays a folder in file order |
| Every episode has all three files: audio, `NN Title.vtt`, `NN Title.chapters.vtt` | Nothing missing in Lectern |
| Each audio file plays and lasts about 5 minutes (4 to 6, with 15 s slack) | One chapter per short episode, as the prompt asks |
| Transcript: WebVTT, 5+ cues in order, covering at least 80% of the audio and ending inside it | The player's transcript and Recall pauses |
| Natural pace: 110 to 200 spoken words a minute | Not rushed, not padded with silence |
| Sounds spoken: 25 words or fewer per sentence on average, no links or list items read out | Written text read aloud is hard to follow |
| Topics: 3 to 6, the first at 0, rising, inside the audio, short titles | The topic map |
| `cover.png`, square, at least 512 px | The playlist artwork |

Then the zip is unzipped into a folder and added in Lectern on the simulator, once per model, to
confirm it opens with transcript, topics and cover.

## Tone judge (LLM, only for what code can't check)

`tools/judge_prompt.py run.zip [--language Spanish]` prints the transcripts with the rubric in
[`judge.md`](judge.md). Paste it into a fresh chat with a different model from the one that made
the zip. It scores the series 1 to 5 on **natural**, **easy to follow**, **appealing** and **right
language**, and says for each episode whether it opens with what it covers, ends with a recap,
and points to the next one. A run passes the tone check when every score is 4 or 5 and every
episode has all three.

A run passes the eval when it passes both the code checks and the tone check.

## Models

- Claude Opus 5.5 in claude.ai, with the Lectern connector or the prompt pasted.
- ChatGPT (GPT-6.2): run once first to see whether it can make audio at all; reported either way.

## Results

Not run yet. Runs go in `runs/<date>/<model>/<case>-rN.zip` (zips are not committed; the
checker's JSON and a summary are).
