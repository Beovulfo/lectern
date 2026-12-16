**Plan**
- Overfitting: check your idea, give 2 more examples, quiz you at the end, add it to the review list for next week.
- Regularization: explain L1 vs L2, rehearse it at the end.

## Overfitting

You're mostly right. "Memorizing" is a good shorthand. To be exact, the episode says the model learns the *noise* in the training data instead of the *pattern*. The sign is a gap: very low error on training data, much higher error on new data.

Two more examples (these are mine, not from the episode):
- **House prices.** A model learns that one house sold high because it had a blue door. The blue door was just chance. On new houses, it guesses wrong.
- **Spam filter.** A filter learns that every spam email in its training set came on a Tuesday. It flags real Tuesday emails as spam and misses spam sent on other days.

Both look almost perfect on the training data and fail on new data. That's the gap.

Quiz coming at the end.

## Regularization

Rehearsal coming at the end.

**L1 vs L2.** You're right, the episode only covers L2. The rest of this is not from the transcript.
- **L2** adds the *squared* size of the weights to the loss. It pushes all weights towards small values, but they rarely reach exactly zero.
- **L1** adds the *absolute* size of the weights (no squaring). It pushes many weights all the way to zero.

So in practice: L2 makes every weight a bit smaller. L1 switches some inputs off completely, so it also works as a way of picking which features matter.

## To review

I can't set reminders from here, so here's a list to copy:

| Topic | Date | What to review |
|---|---|---|
| Overfitting | Wednesday 23 December 2026 | Noise vs pattern, and the gap between training error and error on new data |

## Practice

Five questions: three on Overfitting (quiz), two on Regularization (rehearsal). One at a time.

**Question 1 (Overfitting):** A model has 2% error on its training set and 30% error on new data. What is going on, and what in those numbers tells you?
