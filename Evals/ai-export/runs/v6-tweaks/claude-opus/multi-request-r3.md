## Your requests

1. **2:40, Overfitting**: check my idea ("overfitting is basically memorizing").
2. **2:40, Overfitting**: give me a couple more examples.
3. **2:40, Overfitting**: quiz me on it.
4. **2:40, Overfitting**: remind me to go over it again next week.
5. **8:40, Regularization**: rehearse this topic.
6. **8:40, Regularization**: what's the difference between L1 and L2?

## Overfitting

**Your idea:** "Memorizing" is close. The episode puts it more precisely: the model learns the *noise* in its training data instead of the *pattern*. The way you spot it is a gap: very low error on the training set, much higher error on new data it has never seen. So it's memorizing the wrong things, and you only find out when you test it on data it hasn't seen.

**More examples** (all not from the episode):
- A student learns the answers to last year's exam by heart. They score 100% on that exam and fail this year's, because the questions changed. (not from the episode)
- A spam filter notices that every spam email in its training data happened to arrive on a Tuesday. It starts flagging Tuesday emails as spam, and real spam on other days gets through. (not from the episode)
- A house-price model fits a wiggly curve through every single sale in one town, including one odd sale where a house went cheap because of a family deal. On new houses its predictions jump around wildly. (not from the episode)

In each case: great on the data it saw, bad on new data. That's the gap.

**Quiz:** coming up in the practice below.

**Reminder:** added to the "To review" list below.

## Regularization

**Rehearsal:** coming up in the practice below.

**L1 vs L2:** The episode only covers L2: it adds the squared size of the weights to the loss, which pushes weights towards small values.

L1 (not from the episode) adds the *absolute* size of the weights to the loss instead of the squared size. The practical difference: L2 shrinks all weights towards small values but rarely to exactly zero, while L1 tends to push many weights all the way to zero, so the model ends up using only a few features (not from the episode). A simple way to picture it: L2 turns every knob down a bit; L1 switches some knobs off entirely (not from the episode).

## To review

I can't set reminders, so here's a list you can copy:

- **Overfitting**: Wednesday 23 December 2026. Review what overfitting is (learning noise instead of the pattern) and its sign (low training error, high error on new data).

## Check

1. Check your idea on overfitting: done above.
2. More examples of overfitting: done above.
3. Quiz on overfitting: coming up in the practice below.
4. Reminder for next week: done above (To review list).
5. Rehearse regularization: coming up in the practice below.
6. L1 vs L2: done above.

## Practice: Why models fail on new data

We'll do the overfitting quiz first, then the regularization rehearsal. One question at a time.

**Overfitting, question 1:** According to the episode, what does an overfitting model learn from its training data instead of the pattern?
