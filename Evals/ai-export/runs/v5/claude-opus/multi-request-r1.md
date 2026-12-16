## Your requests

1. **[2:40] Overfitting**: check your idea ("overfitting is basically memorizing").
2. **[2:40] Overfitting**: give a couple more examples.
3. **[2:40] Overfitting**: quiz me on it.
4. **[2:40] Overfitting**: remind me to go over it again next week.
5. **[8:40] Regularization**: rehearse this topic.
6. **[8:40] Regularization**: what's the difference between L1 and L2?

## Overfitting

**Your idea:** "Memorizing" is close. The episode says a model overfits when it learns the *noise* in its training data instead of the *pattern*. So it memorizes the quirks of those exact examples rather than the general rule. Also keep the sign the episode gives you: very low error on the training set, much higher error on new data.

**More examples** (not from the episode):
- **A student and past exams.** A student learns the answers to last year's exam by heart. They score 100% on that paper, but fail this year's exam because the questions are worded differently. They learned the answers, not the subject.
- **A spam filter.** In the training emails, every spam message happened to arrive on a Tuesday. The filter learns "Tuesday = spam". It is near-perfect on the training emails, then flags normal Tuesday emails and misses spam that arrives on other days.
- **A curve through points.** You have 10 noisy points that roughly follow a straight line. A very wiggly curve passes exactly through all 10, so training error is zero. But for a new point it guesses badly, because it bent itself around the noise instead of following the line.

**Quiz:** coming in the practice at the end.

**Reminder:** on the "To review" list below.

## Train, validation and test sets

No notes here, so nothing to do.

## Regularization

**Rehearsal:** coming in the practice at the end.

**L1 vs L2** (not from the episode; the episode only covers L2):
- **L2** adds the *squared* size of the weights to the loss. It pushes all weights towards small values, but rarely to exactly zero.
- **L1** adds the *absolute* size of the weights to the loss. It tends to push some weights all the way to zero, so the model ends up using only some of its inputs. That makes L1 useful when you suspect many inputs don't matter.
- In short: L2 makes every weight small; L1 switches some weights off completely.

## To review

I can't set reminders, so here is a list to copy:

- **Overfitting**: Wednesday 23 December 2026. Go over what overfitting is (learning noise instead of the pattern) and its sign (low training error, high error on new data).

## Check

1. Check your idea: done.
2. More examples: done.
3. Quiz on overfitting: in the practice below.
4. Reminder for next week: on the "To review" list.
5. Rehearse regularization: in the practice below.
6. L1 vs L2: done.

## Practice: Why models fail on new data

Overfitting quiz (3 questions), then regularization rehearsal (3 questions). One at a time.

**Question 1 (Overfitting):** What sign tells you a model is overfitting?
