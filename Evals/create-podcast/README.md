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
| Each audio file plays, 3 to 12 minutes (ffprobe) | Real episodes, the length the prompt asks for |
| `NN Title.vtt` next to each: WebVTT, 5+ cues in order, covering at least 80% of the audio and ending inside it | The player's transcript and Recall pauses |
| `NN Title.chapters.vtt`: 2+ topics, the first at 0, rising, inside the audio, short titles | The topic map |
| `cover.png`, square, at least 512 px | The playlist artwork |

Then the zip is unzipped into a folder and added in Lectern on the simulator, once per model, to
confirm it opens with transcript, topics and cover.

## Models

- Claude Opus 5.5 in claude.ai, with the Lectern connector or the prompt pasted.
- ChatGPT (GPT-6.2): run once first to see whether it can make audio at all; reported either way.

## Results

Not run yet. Runs go in `runs/<date>/<model>/<case>-rN.zip` (zips are not committed; the
checker's JSON and a summary are).
