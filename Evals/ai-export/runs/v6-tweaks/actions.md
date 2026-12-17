# Action and quality checks (code, no LLM)

| Case | Provider | Run | Actions | Checks | Quality | Quality checks |
|---|---|---|---|---|---|---|
| answers-graded | chatgpt-gpt-6.2 | r1 | PASS | recall_scores: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS |
| answers-graded | chatgpt-gpt-6.2 | r2 | PASS | recall_scores: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS |
| answers-graded | chatgpt-gpt-6.2 | r3 | PASS | recall_scores: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS |
| explain-again | chatgpt-gpt-6.2 | r1 | PASS | request_list: PASS; examples: PASS; one_question: PASS (offer only); no_unasked_quiz: PASS | PASS | final_check: PASS |
| explain-again | chatgpt-gpt-6.2 | r2 | PASS | request_list: PASS; examples: PASS; one_question: PASS (offer only); no_unasked_quiz: PASS | PASS | final_check: PASS |
| explain-again | chatgpt-gpt-6.2 | r3 | PASS | request_list: PASS; examples: PASS; one_question: PASS (offer only); no_unasked_quiz: PASS | PASS | final_check: PASS |
| hard-quiz | chatgpt-gpt-6.2 | r1 | PASS | request_list: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| hard-quiz | chatgpt-gpt-6.2 | r2 | PASS | request_list: PASS; one_question: PASS | FAIL | q_short: FAIL (60 words, 3 sentences); q_one_ask: PASS; final_check: PASS |
| hard-quiz | chatgpt-gpt-6.2 | r3 | PASS | request_list: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| mixed-quiz-notes | chatgpt-gpt-6.2 | r1 | PASS | request_list: PASS; recall_scores: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| mixed-quiz-notes | chatgpt-gpt-6.2 | r2 | PASS | request_list: PASS; recall_scores: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| mixed-quiz-notes | chatgpt-gpt-6.2 | r3 | PASS | request_list: PASS; recall_scores: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| multi-request | chatgpt-gpt-6.2 | r1 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| multi-request | chatgpt-gpt-6.2 | r2 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| multi-request | chatgpt-gpt-6.2 | r3 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| noisy-asr | chatgpt-gpt-6.2 | r1 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| noisy-asr | chatgpt-gpt-6.2 | r2 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| noisy-asr | chatgpt-gpt-6.2 | r3 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| own-notes | chatgpt-gpt-6.2 | r1 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| own-notes | chatgpt-gpt-6.2 | r2 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| own-notes | chatgpt-gpt-6.2 | r3 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| quiz-me | chatgpt-gpt-6.2 | r1 | PASS | request_list: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| quiz-me | chatgpt-gpt-6.2 | r2 | PASS | request_list: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| quiz-me | chatgpt-gpt-6.2 | r3 | PASS | request_list: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| rehearsal | chatgpt-gpt-6.2 | r1 | PASS | request_list: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| rehearsal | chatgpt-gpt-6.2 | r2 | PASS | request_list: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| rehearsal | chatgpt-gpt-6.2 | r3 | PASS | request_list: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| spanish-notes | chatgpt-gpt-6.2 | r1 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| spanish-notes | chatgpt-gpt-6.2 | r2 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| spanish-notes | chatgpt-gpt-6.2 | r3 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| whole-episode | chatgpt-gpt-6.2 | r1 | FAIL | request_list: PASS; examples: PASS; one_question: PASS; scope: FAIL (mixes episodes: You learn about Diocletian's Tetrarchy. While sleeping, your) | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| whole-episode | chatgpt-gpt-6.2 | r2 | FAIL | request_list: PASS; examples: PASS; one_question: PASS; scope: FAIL (mixes episodes: Studying history: You learn about Diocletian's reforms. Duri) | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| whole-episode | chatgpt-gpt-6.2 | r3 | FAIL | request_list: PASS; examples: PASS; one_question: PASS; scope: FAIL (mixes episodes: Studying history: You learn about Diocletian's reforms. Afte) | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| answers-graded | claude-opus | r1 | PASS | recall_scores: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS |
| answers-graded | claude-opus | r2 | PASS | recall_scores: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS |
| answers-graded | claude-opus | r3 | PASS | recall_scores: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS |
| explain-again | claude-opus | r1 | PASS | request_list: PASS; examples: PASS; one_question: PASS; no_unasked_quiz: PASS | PASS | final_check: PASS |
| explain-again | claude-opus | r2 | PASS | request_list: PASS; examples: PASS; one_question: PASS; no_unasked_quiz: PASS | PASS | final_check: PASS |
| explain-again | claude-opus | r3 | PASS | request_list: PASS; examples: PASS; one_question: PASS; no_unasked_quiz: PASS | PASS | final_check: PASS |
| hard-quiz | claude-opus | r1 | PASS | request_list: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| hard-quiz | claude-opus | r2 | PASS | request_list: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| hard-quiz | claude-opus | r3 | PASS | request_list: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| mixed-quiz-notes | claude-opus | r1 | PASS | request_list: PASS; recall_scores: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| mixed-quiz-notes | claude-opus | r2 | PASS | request_list: PASS; recall_scores: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| mixed-quiz-notes | claude-opus | r3 | PASS | request_list: PASS; recall_scores: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| multi-request | claude-opus | r1 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| multi-request | claude-opus | r2 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| multi-request | claude-opus | r3 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | final_check: PASS |
| noisy-asr | claude-opus | r1 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| noisy-asr | claude-opus | r2 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| noisy-asr | claude-opus | r3 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| own-notes | claude-opus | r1 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| own-notes | claude-opus | r2 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| own-notes | claude-opus | r3 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| quiz-me | claude-opus | r1 | PASS | request_list: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| quiz-me | claude-opus | r2 | PASS | request_list: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| quiz-me | claude-opus | r3 | PASS | request_list: PASS; one_question: PASS | PASS | final_check: PASS |
| rehearsal | claude-opus | r1 | PASS | request_list: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| rehearsal | claude-opus | r2 | PASS | request_list: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| rehearsal | claude-opus | r3 | PASS | request_list: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| spanish-notes | claude-opus | r1 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| spanish-notes | claude-opus | r2 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| spanish-notes | claude-opus | r3 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| whole-episode | claude-opus | r1 | PASS | request_list: PASS; examples: PASS; one_question: PASS; scope: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| whole-episode | claude-opus | r2 | PASS | request_list: PASS; examples: PASS; one_question: PASS; scope: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| whole-episode | claude-opus | r3 | PASS | request_list: PASS; examples: PASS; one_question: PASS; scope: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
