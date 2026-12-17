You are judging a study podcast series an AI made for a learner who listens while walking or
driving. Below are the transcripts of every episode, in order. The series should be in {language}.
Judge only what you read; don't reward length.

Score the whole series from 1 to 5 on each criterion (5 = a listener would happily keep going,
3 = usable but flat or effortful, 1 = fails):

1. **Natural**: sounds like people talking, not text read aloud. Short sentences, everyday words,
   no lists, links, headings or "in this section" read out, no filler or repetition.
2. **Easy to follow**: one idea at a time, each term explained the first time, clear links between
   ideas, nothing a listener would need to see on a page.
3. **Appealing**: opens with a hook (a question, a surprising fact, a concrete situation), uses
   concrete examples or analogies, says why each idea matters.
4. **Right language**: every episode is in {language} throughout.

Then for each episode answer yes or no:

- **opens**: the first one or two sentences say what the episode covers.
- **recap**: it ends with a short recap of its key points.
- **next**: it ends with one line on what comes next (the last episode: answer yes if it closes the series instead).

Reply with JSON only, in this shape, with one short reason per score:

{"scores": {"natural": 0, "easy_to_follow": 0, "appealing": 0, "right_language": 0},
 "reasons": {"natural": "", "easy_to_follow": "", "appealing": "", "right_language": ""},
 "episodes": [{"episode": "01 …", "opens": true, "recap": true, "next": true}],
 "worst_moment": "the one passage a listener would most likely stop at, quoted, under 25 words"}

A series passes the tone check when every score is 4 or 5 and every episode answers yes to all three.
