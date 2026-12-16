## Your requests

1. **2:40, Overfitting:** check my idea ("overfitting is basically memorizing"), give a couple more examples, quiz me on it, and remind me to go over it next week.
2. **8:40, Regularization:** rehearse this topic, and explain the difference between L1 and L2 (the episode only covered L2).

## Overfitting

**Your idea:** "Memorizing" is close. More exactly, per the episode: the model learns the *noise* in its training data instead of the *pattern*. The sign to look for is a gap: very low error on the training set, much higher error on new data.

**More examples** (not from the episode):
- **A student and old exams:** a student memorizes the exact answers to last year's exam. They score 100% on those questions, then fail this year's exam, which asks the same ideas in new words.
- **House prices:** a model learns that every house on one street with a red door sold high, just because of a few lucky sales. It nails the training houses but gets new houses wrong, because door color was noise, not the real pattern.
- **Spam filter:** a filter flags any email containing one sender's odd signature, because that sender happened to send spam in the training data. Near-perfect on old emails, but it misses new spam and blocks good mail from that sender.

**Quiz:** coming at the end.
**Reminder:** on the "To review" list below.

## Train, validation and test sets

You skipped this topic, so nothing to do here.

## Regularization

**Rehearsal:** coming at the end.

**L1 vs L2** (not from the episode):
- **L2** (from the episode) adds the *squared* size of the weights to the loss. It shrinks all weights towards small values, but rarely to exactly zero.
- **L1** adds the *absolute* size of the weights to the loss. It tends to push some weights to exactly zero, so the model ends up using fewer inputs. That makes L1 useful when you suspect many inputs don't matter.
- In short: L2 makes every weight small; L1 switches some weights off completely.

## To review

I can't set reminders from here, so here's a list you can copy:

- **Wednesday 23 December 2026, Overfitting:** go over what overfitting is (learning noise instead of pattern) and its sign (low training error, high error on new data).

## Check

- Overfitting idea checked, examples given, reminder listed, quiz below.
- Regularization L1 vs L2 explained, rehearsal below.

## Practice

Episode: Why models fail on new data. We'll do the Overfitting quiz first, then the Regularization rehearsal. One question at a time.

**Question 1 (Overfitting):** According to the episode, what sign tells you a model is overfitting?
