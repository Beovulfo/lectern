**Plan**
- Overfitting: check your idea, give 3 more examples, quiz you, add a review for next week.
- Regularization: explain L1 vs L2, then rehearse it with you.

## Overfitting

You're mostly right. Overfitting is like memorizing, but the key part is *what* gets memorized: the noise in the training data, not the real pattern. You can spot it by the gap. Error on the training set is very low, and error on new data is much higher.

More examples (these are mine, not from the episode):
- **Spam filter:** It learns that every spam email in training came from a server called "mail7", so it flags anything from mail7. Real spam from other servers gets through.
- **House prices:** A model fits every quirk of 50 houses, like "the one with a blue door sold high". It nails those 50, then guesses badly on the next house that comes up for sale.
- **Student and an exam:** A student learns last year's answers by heart. Same questions: full marks. New questions on the same topic: fails.

Quiz: coming at the end.

## Regularization

Rehearsal: coming at the end.

**L1 vs L2** (the episode only covered L2, so this part is extra, not from the transcript):
- **L2** adds the *squared* size of the weights to the loss. It shrinks all weights towards small values, but they rarely reach exactly zero.
- **L1** adds the *absolute* size of the weights to the loss. It pushes some weights all the way to zero, so the model ends up using fewer features.

In short: use L2 to keep every weight small, and L1 when you also want the model to drop features it doesn't need.

## To review

I can't set reminders here, so here's a list you can copy:

| Topic | Date | What to review |
|---|---|---|
| Overfitting | Wednesday 23 December 2026 | The definition (noise vs pattern) and the training vs new-data error gap |

## Practice

5 questions: 3 on Overfitting (quiz) and 2 on Regularization (rehearsal). One at a time.

**Question 1 (Overfitting):** A model has 2% error on its training data and 30% error on new data. What is going on, and how can you tell?
