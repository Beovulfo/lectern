**Plan**
- Overfitting: check your "memorizing" idea, give more examples, add a review for next week, quiz you at the end.
- Train, validation and test sets: skipped, nothing to do.
- Regularization: explain L1 vs L2, rehearse it at the end.

## Overfitting

**Your idea:** "Overfitting is basically memorizing." Close. The episode's point is that the model learns the *noise* in its training data instead of the *pattern*. Memorizing is a good picture of that. The sign to look for is the gap: very low error on training data, much higher error on new data.

**More examples** (not from the episode):
1. A student memorizes the answers to last year's exam. They score 100% on that paper, but fail this year's exam because the questions changed.
2. A spam filter learns that every spam email in its training set came on a Tuesday. It flags Tuesday emails as spam and misses spam sent on other days. The day was noise, not the pattern.
3. A house-price model fits every training house perfectly, including one odd sale where a buyer overpaid. It then predicts strange prices for similar new houses.

Quiz coming at the end.

## Train, validation and test sets

You skipped this one.

## Regularization

Rehearsal coming at the end.

**L1 vs L2** (not from the episode, which only covers L2):
- **L2** adds the *squared* size of the weights to the loss. It pushes all weights towards small values, but rarely to exactly zero.
- **L1** adds the *absolute* size of the weights to the loss. It tends to push some weights all the way to zero, so the model ends up using fewer inputs. This is why L1 is often used to pick out which features matter.

In short: L2 makes weights small, L1 makes some of them zero.

## To review

I can't set reminders, so here's a list to copy:

- **Overfitting**: Wednesday 23 December 2026. Go over what overfitting is and how to spot it (the train vs new-data error gap).

## Practice: Why models fail on new data

Quiz on Overfitting, then rehearsal on Regularization. One question at a time.

**Question 1 (Overfitting):** What is the sign that a model is overfitting?
