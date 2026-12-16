**Plan**
- Overfitting: check your idea, give 2–3 examples, quiz you at the end, add it to the review list for next week.
- Train, validation and test sets: you skipped it, so nothing to do.
- Regularization: explain L1 vs L2, then rehearse it at the end.

## Overfitting

**Your idea:** "Overfitting is basically memorizing." Mostly right. The episode adds two details: the model memorizes the *noise* in the training data instead of the pattern, and you spot it by a gap: very low error on the training set, much higher error on new data.

**More examples** (not from the episode):
1. A student memorizes the answers to last year's exam word for word. They score 100% on that exam, but fail when the questions are reworded.
2. A photo classifier learns "wolf" from training pictures that all happen to have snow in the background. It then calls a husky in the snow a wolf and misses a wolf on grass. It learned the snow, not the animal.
3. You draw a wiggly curve that passes exactly through every point of 10 noisy house-price measurements. It fits those 10 perfectly, but predicts nonsense for the 11th house, while a simple straight line would have done better.

Quiz: coming at the end.

## Train, validation and test sets

You skipped this one. Nothing to do.

## Regularization

**L1 vs L2** (not from the episode; the episode only covered L2):
- **L2** adds the *squared* size of the weights to the loss. It shrinks all weights towards small values, but rarely makes any exactly zero.
- **L1** adds the *absolute* size of the weights to the loss. It tends to push many weights all the way to zero, so the model ends up using only a few inputs. That makes it useful when you suspect most features don't matter.
- In short: L2 makes weights small; L1 makes many weights zero.

Rehearsal: coming at the end.

## To review

I can't set reminders, so here's a list you can copy:

- **Overfitting**, Wednesday 23 December 2026: what overfitting is (learning noise instead of the pattern) and its sign (low training error, high error on new data).

## Practice: Why models fail on new data

Quiz on Overfitting first, then the rehearsal on Regularization. One question at a time.

**Question 1 (Overfitting):** A model has 2% error on its training data and 30% error on new data. What is going on, and what in the numbers tells you?
