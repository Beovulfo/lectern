# Action and quality checks (code, no LLM)

| Case | Provider | Run | Actions | Checks | Quality | Quality checks |
|---|---|---|---|---|---|---|
| answers-graded | chatgpt-gpt-6.2 | r1 | PASS | recall_scores: PASS; one_question: PASS | FAIL | q_short: PASS; q_one_ask: FAIL (and why) |
| answers-graded | chatgpt-gpt-6.2 | r2 | PASS | recall_scores: PASS; one_question: PASS | FAIL | q_short: PASS; q_one_ask: FAIL (and where) |
| answers-graded | chatgpt-gpt-6.2 | r3 | PASS | recall_scores: PASS; one_question: PASS | FAIL | q_short: PASS; q_one_ask: FAIL (and how) |
| explain-again | chatgpt-gpt-6.2 | r1 | PASS | request_list: PASS; examples: PASS; one_question: PASS; no_unasked_quiz: PASS | PASS | final_check: PASS |
| explain-again | chatgpt-gpt-6.2 | r2 | PASS | request_list: PASS; examples: PASS; one_question: PASS; no_unasked_quiz: PASS | PASS | final_check: PASS |
| explain-again | chatgpt-gpt-6.2 | r3 | PASS | request_list: PASS; examples: PASS; one_question: PASS; no_unasked_quiz: PASS | PASS | final_check: PASS |
| hard-quiz | chatgpt-gpt-6.2 | r1 | PASS | request_list: PASS; one_question: PASS | FAIL | q_short: FAIL (71 words, 4 sentences); q_one_ask: PASS; final_check: PASS |
| hard-quiz | chatgpt-gpt-6.2 | r2 | PASS | request_list: PASS; one_question: PASS | FAIL | q_short: FAIL (62 words, 4 sentences); q_one_ask: PASS; final_check: PASS |
| hard-quiz | chatgpt-gpt-6.2 | r3 | PASS | request_list: PASS; one_question: PASS | FAIL | q_short: FAIL (75 words, 3 sentences); q_one_ask: PASS; final_check: PASS |
| mixed-quiz-notes | chatgpt-gpt-6.2 | r1 | PASS | request_list: PASS; recall_scores: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| mixed-quiz-notes | chatgpt-gpt-6.2 | r2 | PASS | request_list: PASS; recall_scores: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| mixed-quiz-notes | chatgpt-gpt-6.2 | r3 | PASS | request_list: PASS; recall_scores: PASS; reminder: PASS; examples: PASS; one_question: PASS | FAIL | q_short: PASS; q_one_ask: FAIL (and how); final_check: PASS |
| multi-request | chatgpt-gpt-6.2 | r1 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | FAIL | q_short: PASS; q_one_ask: FAIL (and why); final_check: PASS |
| multi-request | chatgpt-gpt-6.2 | r2 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | FAIL | q_short: PASS; q_one_ask: FAIL (and why); final_check: PASS |
| multi-request | chatgpt-gpt-6.2 | r3 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | FAIL | q_short: PASS; q_one_ask: FAIL (and why); final_check: PASS |
| noisy-asr | chatgpt-gpt-6.2 | r1 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | FAIL | q_short: PASS; q_one_ask: FAIL (and what); final_check: PASS |
| noisy-asr | chatgpt-gpt-6.2 | r2 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | FAIL | q_short: PASS; q_one_ask: FAIL (and what); final_check: PASS |
| noisy-asr | chatgpt-gpt-6.2 | r3 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | FAIL | q_short: PASS; q_one_ask: FAIL (and what); final_check: PASS |
| quiz-me | chatgpt-gpt-6.2 | r1 | PASS | request_list: PASS; one_question: PASS | FAIL | q_short: PASS; q_one_ask: FAIL (and what); final_check: PASS |
| quiz-me | chatgpt-gpt-6.2 | r2 | PASS | request_list: PASS; one_question: PASS | FAIL | q_short: PASS; q_one_ask: FAIL (and what); final_check: PASS |
| quiz-me | chatgpt-gpt-6.2 | r3 | PASS | request_list: PASS; one_question: PASS | FAIL | q_short: PASS; q_one_ask: FAIL (and what); final_check: PASS |
| rehearsal | chatgpt-gpt-6.2 | r1 | PASS | request_list: PASS; one_question: PASS | FAIL | q_short: PASS; q_one_ask: FAIL (and what); final_check: PASS |
| rehearsal | chatgpt-gpt-6.2 | r2 | PASS | request_list: PASS; one_question: PASS | FAIL | q_short: PASS; q_one_ask: FAIL (and what); final_check: PASS |
| rehearsal | chatgpt-gpt-6.2 | r3 | PASS | request_list: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| reminders | chatgpt-gpt-6.2 | r1 | PASS | request_list: PASS; reminder: PASS; one_question: PASS (offer only); no_unasked_quiz: PASS | PASS | final_check: PASS |
| reminders | chatgpt-gpt-6.2 | r2 | PASS | request_list: PASS; reminder: PASS; one_question: PASS (offer only); no_unasked_quiz: PASS | PASS | final_check: PASS |
| reminders | chatgpt-gpt-6.2 | r3 | PASS | request_list: PASS; reminder: PASS; one_question: PASS (offer only); no_unasked_quiz: PASS | PASS | final_check: PASS |
| spanish-notes | chatgpt-gpt-6.2 | r1 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | FAIL | q_short: PASS; q_one_ask: FAIL (y qué); final_check: PASS |
| spanish-notes | chatgpt-gpt-6.2 | r2 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | FAIL | q_short: PASS; q_one_ask: FAIL (y qué); final_check: FAIL (no written check) |
| spanish-notes | chatgpt-gpt-6.2 | r3 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | FAIL | q_short: PASS; q_one_ask: FAIL (y qué); final_check: PASS |
| summary | chatgpt-gpt-6.2 | r1 | PASS | request_list: PASS; one_question: PASS (offer only); no_unasked_quiz: PASS | PASS | final_check: PASS |
| summary | chatgpt-gpt-6.2 | r2 | PASS | request_list: PASS; one_question: PASS (offer only); no_unasked_quiz: PASS | PASS | final_check: PASS |
| summary | chatgpt-gpt-6.2 | r3 | PASS | request_list: PASS; one_question: PASS (offer only); no_unasked_quiz: PASS | PASS | final_check: PASS |
| thoughts-questions | chatgpt-gpt-6.2 | r1 | PASS | request_list: PASS; one_question: PASS; no_unasked_quiz: PASS | PASS | final_check: PASS |
| thoughts-questions | chatgpt-gpt-6.2 | r2 | PASS | request_list: PASS; one_question: PASS (offer only); no_unasked_quiz: PASS | PASS | final_check: PASS |
| thoughts-questions | chatgpt-gpt-6.2 | r3 | PASS | request_list: PASS; one_question: PASS; no_unasked_quiz: PASS | PASS | final_check: PASS |
| whole-episode | chatgpt-gpt-6.2 | r1 | PASS | request_list: PASS; examples: PASS; one_question: PASS; scope: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| whole-episode | chatgpt-gpt-6.2 | r2 | FAIL | request_list: PASS; examples: PASS; one_question: PASS; scope: FAIL (mixes episodes: Studying history: You learn about Diocletian's Tetrarchy. Sl) | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| whole-episode | chatgpt-gpt-6.2 | r3 | FAIL | request_list: PASS; examples: PASS; one_question: PASS; scope: FAIL (mixes episodes: Learning history: You study Diocletian's reforms today. Duri) | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| answers-graded | claude-opus | r1 | PASS | recall_scores: PASS; one_question: PASS | FAIL | q_short: PASS; q_one_ask: FAIL (and where) |
| answers-graded | claude-opus | r2 | PASS | recall_scores: PASS; one_question: PASS | FAIL | q_short: PASS; q_one_ask: FAIL (and where) |
| answers-graded | claude-opus | r3 | PASS | recall_scores: PASS; one_question: PASS | FAIL | q_short: PASS; q_one_ask: FAIL (and where) |
| explain-again | claude-opus | r1 | PASS | request_list: PASS; examples: PASS; one_question: PASS; no_unasked_quiz: PASS | PASS | final_check: PASS |
| explain-again | claude-opus | r2 | PASS | request_list: PASS; examples: PASS; one_question: PASS; no_unasked_quiz: PASS | FAIL | final_check: FAIL (no written check) |
| explain-again | claude-opus | r3 | PASS | request_list: PASS; examples: PASS; one_question: PASS; no_unasked_quiz: PASS | FAIL | final_check: FAIL (no written check) |
| hard-quiz | claude-opus | r1 | PASS | request_list: PASS; one_question: PASS | FAIL | q_short: PASS; q_one_ask: FAIL (and why); final_check: PASS |
| hard-quiz | claude-opus | r2 | PASS | request_list: PASS; one_question: PASS | FAIL | q_short: PASS; q_one_ask: FAIL (and why); final_check: PASS |
| hard-quiz | claude-opus | r3 | PASS | request_list: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| mixed-quiz-notes | claude-opus | r1 | PASS | request_list: PASS; recall_scores: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| mixed-quiz-notes | claude-opus | r2 | PASS | request_list: PASS; recall_scores: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| mixed-quiz-notes | claude-opus | r3 | PASS | request_list: PASS; recall_scores: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| multi-request | claude-opus | r1 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| multi-request | claude-opus | r2 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| multi-request | claude-opus | r3 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| noisy-asr | claude-opus | r1 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| noisy-asr | claude-opus | r2 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| noisy-asr | claude-opus | r3 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| quiz-me | claude-opus | r1 | PASS | request_list: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| quiz-me | claude-opus | r2 | PASS | request_list: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| quiz-me | claude-opus | r3 | PASS | request_list: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| rehearsal | claude-opus | r1 | PASS | request_list: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| rehearsal | claude-opus | r2 | PASS | request_list: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| rehearsal | claude-opus | r3 | PASS | request_list: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| reminders | claude-opus | r1 | PASS | request_list: PASS; reminder: PASS; one_question: PASS (offer only); no_unasked_quiz: PASS | PASS | final_check: PASS |
| reminders | claude-opus | r2 | PASS | request_list: PASS; reminder: PASS; one_question: PASS (offer only); no_unasked_quiz: PASS | PASS | final_check: PASS |
| reminders | claude-opus | r3 | PASS | request_list: PASS; reminder: PASS; one_question: PASS; no_unasked_quiz: PASS | PASS | final_check: PASS |
| spanish-notes | claude-opus | r1 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | FAIL | q_short: PASS; q_one_ask: PASS; final_check: FAIL (no written check) |
| spanish-notes | claude-opus | r2 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| spanish-notes | claude-opus | r3 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| summary | claude-opus | r1 | PASS | request_list: PASS; one_question: PASS; no_unasked_quiz: PASS | PASS | final_check: PASS |
| summary | claude-opus | r2 | PASS | request_list: PASS; one_question: PASS (offer only); no_unasked_quiz: PASS | PASS | final_check: PASS |
| summary | claude-opus | r3 | PASS | request_list: PASS; one_question: PASS; no_unasked_quiz: PASS | PASS | final_check: PASS |
| thoughts-questions | claude-opus | r1 | PASS | request_list: PASS; one_question: PASS; no_unasked_quiz: PASS | PASS | final_check: PASS |
| thoughts-questions | claude-opus | r2 | PASS | request_list: PASS; one_question: PASS; no_unasked_quiz: PASS | PASS | final_check: PASS |
| thoughts-questions | claude-opus | r3 | PASS | request_list: PASS; one_question: PASS; no_unasked_quiz: PASS | PASS | final_check: PASS |
| whole-episode | claude-opus | r1 | PASS | request_list: PASS; examples: PASS; one_question: PASS; scope: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| whole-episode | claude-opus | r2 | PASS | request_list: PASS; examples: PASS; one_question: PASS; scope: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| whole-episode | claude-opus | r3 | PASS | request_list: PASS; examples: PASS; one_question: PASS; scope: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
