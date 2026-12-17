## Your requests

1. **2:40, Overfitting**: a thought ("overfitting is basically memorizing"), so I'll check it.
2. **2:40, Overfitting**: give me a couple more examples.
3. **2:40, Overfitting**: quiz me on it.
4. **2:40, Overfitting**: remind me to go over it again next week.
5. **8:40, Regularization**: rehearse this one.
6. **8:40, Regularization**: what's the difference between L1 and L2?

## Overfitting

**Your thought.** Mostly right. "Memorizing" is a good way to put it, with one detail from the episode: the model learns the *noise* in the training data instead of the *pattern*. You spot it by a gap: very low error on the training set, much higher error on new data it has never seen.

**More examples** (all not from the episode):
- A student learns the answers to last year's exam by heart. They score 100% on that paper, then fail this year's exam because the questions changed. (not from the episode)
- A spam filter learns that every spam email in its training set happened to be sent on a Tuesday. It flags Tuesday emails as spam and misses spam sent on other days. (not from the episode)
- A house-price model fits every sale in one small town perfectly, including one odd sale where a buyer overpaid. On houses it hasn't seen, its predictions are way off. (not from the episode)

In each case, training performance looks great and new-data performance is poor. That's the gap.

**Quiz:** coming up in the practice below.

**Reminder:** on the "To review" list below.

## Regularization

**Rehearsal:** coming up in the practice below.

**L1 vs L2.** The episode only covers L2: it adds the squared size of the weights to the loss, which pushes weights towards small values.

L1 adds the absolute size of the weights instead (not from the episode). The practical difference: L1 tends to push some weights all the way to exactly zero, so it effectively drops features. L2 shrinks all weights a bit but rarely makes them exactly zero (not from the episode). So L1 is handy when you suspect many inputs are useless; L2 is the usual default for keeping all weights small (not from the episode).

## To review

I can't set reminders, so here's a list to copy:

- **Overfitting**, Wednesday 23 December 2026: go over what overfitting is (learning noise instead of pattern) and how to spot it (the gap between training and new-data error).

## Check

1. Thought on overfitting checked: done above.
2. More examples of overfitting: done above.
3. Quiz on overfitting: coming up in the practice below.
4. Reminder for next week: done above (To review list).
5. Rehearse regularization: coming up in the practice below.
6. L1 vs L2: done above.

## Practice: Why models fail on new data

Quiz on Overfitting first, then the rehearsal on Regularization. One question at a time.

**Question 1 (Overfitting):** What does an overfitting model learn from its training data instead of the pattern?
