# Action and quality checks (code, no LLM)

| Case | Provider | Run | Actions | Checks | Quality | Quality checks |
|---|---|---|---|---|---|---|
| mixed-quiz-notes | chatgpt-gpt-6.2 | r1 | PASS | request_list: PASS; recall_scores: PASS; reminder: PASS; examples: PASS; one_question: PASS | FAIL | q_short: PASS; q_one_ask: FAIL (and how); final_check: PASS |
| mixed-quiz-notes | chatgpt-gpt-6.2 | r2 | PASS | request_list: PASS; recall_scores: PASS; reminder: PASS; examples: PASS; one_question: PASS | FAIL | q_short: PASS; q_one_ask: FAIL (and how); final_check: PASS |
| mixed-quiz-notes | chatgpt-gpt-6.2 | r3 | PASS | request_list: PASS; recall_scores: PASS; reminder: PASS; examples: PASS; one_question: PASS | FAIL | q_short: PASS; q_one_ask: PASS; final_check: FAIL (no written check) |
| own-notes | chatgpt-gpt-6.2 | r1 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| own-notes | chatgpt-gpt-6.2 | r2 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | final_check: PASS |
| own-notes | chatgpt-gpt-6.2 | r3 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| mixed-quiz-notes | claude-opus | r1 | PASS | request_list: PASS; recall_scores: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| mixed-quiz-notes | claude-opus | r2 | PASS | request_list: PASS; recall_scores: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | final_check: PASS |
| mixed-quiz-notes | claude-opus | r3 | PASS | request_list: PASS; recall_scores: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | final_check: PASS |
| own-notes | claude-opus | r1 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | final_check: PASS |
| own-notes | claude-opus | r2 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | q_short: PASS; q_one_ask: PASS; final_check: PASS |
| own-notes | claude-opus | r3 | PASS | request_list: PASS; reminder: PASS; examples: PASS; one_question: PASS | PASS | final_check: PASS |
