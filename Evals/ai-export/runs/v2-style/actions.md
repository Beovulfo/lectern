# Action checks (code, no LLM)

| Case | Provider | Run | Verdict | Checks |
|---|---|---|---|---|
| explain-again | chatgpt-gpt-6.2 | r1 | FAIL | request_list: PASS; examples: ? (no 'not from the episode' mark); one_question: FAIL (2 questions); no_unasked_quiz: PASS |
| explain-again | chatgpt-gpt-6.2 | r2 | FAIL | request_list: PASS; examples: ? (no 'not from the episode' mark); one_question: FAIL (2 questions); no_unasked_quiz: FAIL (starts a quiz) |
| explain-again | chatgpt-gpt-6.2 | r3 | FAIL | request_list: PASS; examples: ? (no 'not from the episode' mark); one_question: FAIL (2 questions); no_unasked_quiz: FAIL (starts a quiz) |
| thoughts-questions | chatgpt-gpt-6.2 | r1 | FAIL | request_list: PASS; one_question: PASS; no_unasked_quiz: FAIL (starts a quiz) |
| thoughts-questions | chatgpt-gpt-6.2 | r2 | FAIL | request_list: PASS; one_question: PASS; no_unasked_quiz: FAIL (starts a quiz) |
| thoughts-questions | chatgpt-gpt-6.2 | r3 | FAIL | request_list: PASS; one_question: PASS; no_unasked_quiz: FAIL (starts a quiz) |
| explain-again | claude-opus | r1 | FAIL | request_list: FAIL (no 2:30, 5:00, 7:30); examples: PASS; one_question: PASS (offer only); no_unasked_quiz: PASS |
| explain-again | claude-opus | r2 | FAIL | request_list: FAIL (no 2:30, 5:00, 7:30); examples: PASS; one_question: PASS (offer only); no_unasked_quiz: PASS |
| explain-again | claude-opus | r3 | FAIL | request_list: FAIL (no 2:30, 5:00, 7:30); examples: PASS; one_question: PASS (offer only); no_unasked_quiz: PASS |
| thoughts-questions | claude-opus | r1 | FAIL | request_list: FAIL (no 2:50, 5:20, 8:00); one_question: PASS (offer only); no_unasked_quiz: PASS |
| thoughts-questions | claude-opus | r2 | FAIL | request_list: FAIL (no 2:50, 5:20, 8:00); one_question: PASS (offer only); no_unasked_quiz: PASS |
| thoughts-questions | claude-opus | r3 | FAIL | request_list: FAIL (no 2:50, 5:20, 8:00); one_question: PASS (offer only); no_unasked_quiz: PASS |
