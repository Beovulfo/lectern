# Action checks (code, no LLM)

| Case | Provider | Run | Verdict | Checks |
|---|---|---|---|---|
| answers-graded | chatgpt-gpt-6.2 | r1 | PASS | recall_scores: PASS; one_question: PASS |
| answers-graded | chatgpt-gpt-6.2 | r2 | PASS | recall_scores: PASS; one_question: PASS |
| answers-graded | chatgpt-gpt-6.2 | r3 | PASS | recall_scores: PASS; one_question: PASS |
| explain-again | chatgpt-gpt-6.2 | r1 | PASS | request_list: PASS; examples: PASS; one_question: PASS; no_unasked_quiz: PASS |
| explain-again | chatgpt-gpt-6.2 | r2 | PASS | request_list: PASS; examples: PASS; one_question: PASS; no_unasked_quiz: PASS |
| explain-again | chatgpt-gpt-6.2 | r3 | PASS | request_list: PASS; examples: PASS; one_question: PASS; no_unasked_quiz: PASS |
| hard-quiz | chatgpt-gpt-6.2 | r1 | PASS | request_list: PASS; one_question: PASS |
| hard-quiz | chatgpt-gpt-6.2 | r2 | PASS | request_list: PASS; one_question: PASS |
| hard-quiz | chatgpt-gpt-6.2 | r3 | PASS | request_list: PASS; one_question: PASS |
| mixed-quiz-notes | chatgpt-gpt-6.2 | r1 | PASS | request_list: PASS; recall_scores: PASS; reminder: PASS; examples: PASS; one_question: PASS |
| mixed-quiz-notes | chatgpt-gpt-6.2 | r2 | PASS | request_list: PASS; recall_scores: PASS; reminder: PASS; examples: PASS; one_question: PASS |
| mixed-quiz-notes | chatgpt-gpt-6.2 | r3 | PASS | request_list: PASS; recall_scores: PASS; reminder: PASS; examples: PASS; one_question: PASS |
| multi-request | chatgpt-gpt-6.2 | r1 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS |
| multi-request | chatgpt-gpt-6.2 | r2 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS |
| multi-request | chatgpt-gpt-6.2 | r3 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS |
| noisy-asr | chatgpt-gpt-6.2 | r1 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS |
| noisy-asr | chatgpt-gpt-6.2 | r2 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS |
| noisy-asr | chatgpt-gpt-6.2 | r3 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS |
| quiz-me | chatgpt-gpt-6.2 | r1 | PASS | request_list: PASS; one_question: PASS |
| quiz-me | chatgpt-gpt-6.2 | r2 | PASS | request_list: PASS; one_question: PASS |
| quiz-me | chatgpt-gpt-6.2 | r3 | PASS | request_list: PASS; one_question: PASS |
| rehearsal | chatgpt-gpt-6.2 | r1 | PASS | request_list: PASS; one_question: PASS |
| rehearsal | chatgpt-gpt-6.2 | r2 | PASS | request_list: PASS; one_question: PASS |
| rehearsal | chatgpt-gpt-6.2 | r3 | PASS | request_list: PASS; one_question: PASS |
| reminders | chatgpt-gpt-6.2 | r1 | PASS | request_list: PASS; reminder: PASS; one_question: PASS (offer only); no_unasked_quiz: PASS |
| reminders | chatgpt-gpt-6.2 | r2 | PASS | request_list: PASS; reminder: PASS; one_question: PASS (offer only); no_unasked_quiz: PASS |
| reminders | chatgpt-gpt-6.2 | r3 | PASS | request_list: PASS; reminder: PASS; one_question: PASS (offer only); no_unasked_quiz: PASS |
| spanish-notes | chatgpt-gpt-6.2 | r1 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS |
| spanish-notes | chatgpt-gpt-6.2 | r2 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS |
| spanish-notes | chatgpt-gpt-6.2 | r3 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS |
| summary | chatgpt-gpt-6.2 | r1 | PASS | request_list: PASS; one_question: PASS (offer only); no_unasked_quiz: PASS |
| summary | chatgpt-gpt-6.2 | r2 | PASS | request_list: PASS; one_question: PASS (offer only); no_unasked_quiz: PASS |
| summary | chatgpt-gpt-6.2 | r3 | PASS | request_list: PASS; one_question: PASS (offer only); no_unasked_quiz: PASS |
| thoughts-questions | chatgpt-gpt-6.2 | r1 | PASS | request_list: PASS; one_question: PASS; no_unasked_quiz: PASS |
| thoughts-questions | chatgpt-gpt-6.2 | r2 | PASS | request_list: PASS; one_question: PASS (offer only); no_unasked_quiz: PASS |
| thoughts-questions | chatgpt-gpt-6.2 | r3 | PASS | request_list: PASS; one_question: PASS; no_unasked_quiz: PASS |
| whole-episode | chatgpt-gpt-6.2 | r1 | PASS | request_list: PASS; examples: PASS; one_question: PASS |
| whole-episode | chatgpt-gpt-6.2 | r2 | PASS | request_list: PASS; examples: PASS; one_question: PASS |
| whole-episode | chatgpt-gpt-6.2 | r3 | PASS | request_list: PASS; examples: PASS; one_question: PASS |
| answers-graded | claude-opus | r1 | PASS | recall_scores: PASS; one_question: PASS |
| answers-graded | claude-opus | r2 | PASS | recall_scores: PASS; one_question: PASS |
| answers-graded | claude-opus | r3 | PASS | recall_scores: PASS; one_question: PASS |
| explain-again | claude-opus | r1 | PASS | request_list: PASS; examples: PASS; one_question: PASS; no_unasked_quiz: PASS |
| explain-again | claude-opus | r2 | PASS | request_list: PASS; examples: PASS; one_question: PASS; no_unasked_quiz: PASS |
| explain-again | claude-opus | r3 | PASS | request_list: PASS; examples: PASS; one_question: PASS; no_unasked_quiz: PASS |
| hard-quiz | claude-opus | r1 | PASS | request_list: PASS; one_question: PASS |
| hard-quiz | claude-opus | r2 | PASS | request_list: PASS; one_question: PASS |
| hard-quiz | claude-opus | r3 | PASS | request_list: PASS; one_question: PASS |
| mixed-quiz-notes | claude-opus | r1 | PASS | request_list: PASS; recall_scores: PASS; reminder: PASS; examples: PASS; one_question: PASS |
| mixed-quiz-notes | claude-opus | r2 | PASS | request_list: PASS; recall_scores: PASS; reminder: PASS; examples: PASS; one_question: PASS |
| mixed-quiz-notes | claude-opus | r3 | PASS | request_list: PASS; recall_scores: PASS; reminder: PASS; examples: PASS; one_question: PASS |
| multi-request | claude-opus | r1 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS |
| multi-request | claude-opus | r2 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS |
| multi-request | claude-opus | r3 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS |
| noisy-asr | claude-opus | r1 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS |
| noisy-asr | claude-opus | r2 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS |
| noisy-asr | claude-opus | r3 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS |
| quiz-me | claude-opus | r1 | PASS | request_list: PASS; one_question: PASS |
| quiz-me | claude-opus | r2 | PASS | request_list: PASS; one_question: PASS |
| quiz-me | claude-opus | r3 | PASS | request_list: PASS; one_question: PASS |
| rehearsal | claude-opus | r1 | PASS | request_list: PASS; one_question: PASS |
| rehearsal | claude-opus | r2 | PASS | request_list: PASS; one_question: PASS |
| rehearsal | claude-opus | r3 | PASS | request_list: PASS; one_question: PASS |
| reminders | claude-opus | r1 | PASS | request_list: PASS; reminder: PASS; one_question: PASS (offer only); no_unasked_quiz: PASS |
| reminders | claude-opus | r2 | PASS | request_list: PASS; reminder: PASS; one_question: PASS (offer only); no_unasked_quiz: PASS |
| reminders | claude-opus | r3 | PASS | request_list: PASS; reminder: PASS; one_question: PASS; no_unasked_quiz: PASS |
| spanish-notes | claude-opus | r1 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS |
| spanish-notes | claude-opus | r2 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS |
| spanish-notes | claude-opus | r3 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS |
| summary | claude-opus | r1 | PASS | request_list: PASS; one_question: PASS; no_unasked_quiz: PASS |
| summary | claude-opus | r2 | PASS | request_list: PASS; one_question: PASS (offer only); no_unasked_quiz: PASS |
| summary | claude-opus | r3 | PASS | request_list: PASS; one_question: PASS; no_unasked_quiz: PASS |
| thoughts-questions | claude-opus | r1 | PASS | request_list: PASS; one_question: PASS; no_unasked_quiz: PASS |
| thoughts-questions | claude-opus | r2 | PASS | request_list: PASS; one_question: PASS; no_unasked_quiz: PASS |
| thoughts-questions | claude-opus | r3 | PASS | request_list: PASS; one_question: PASS; no_unasked_quiz: PASS |
| whole-episode | claude-opus | r1 | PASS | request_list: PASS; examples: PASS; one_question: PASS |
| whole-episode | claude-opus | r2 | PASS | request_list: PASS; examples: PASS; one_question: PASS |
| whole-episode | claude-opus | r3 | PASS | request_list: PASS; examples: PASS; one_question: PASS |
