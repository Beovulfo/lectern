## Your requests

1. **2:40, Overfitting:** check my idea ("overfitting is basically memorizing"), give a couple more examples, quiz me, remind me to go over it next week.
2. **8:40, Regularization:** add it to the rehearsal, and explain the difference between L1 and L2.

## Overfitting

**Your idea:** Mostly right. Memorizing is a good picture. The episode's exact point is that the model learns the *noise* in the training data instead of the *pattern*. The sign is a gap: very low error on training data, much higher error on new data.

**More examples** (not from the episode):
- **A student and past exams:** a student memorizes the answers to last year's exam word for word. They score 100% on that exam, then fail this year's, because the questions are worded differently. They learned the answers, not the method.
- **Spam filter:** a filter is trained on a small set of emails where, by chance, every spam email was sent on a Tuesday. It learns "Tuesday = spam" and starts blocking normal Tuesday emails. The day of the week was noise, not the pattern.
- **House prices:** a model predicts the training houses' prices almost perfectly, down to quirks like "house #37 sold high because the buyer was in a hurry." On new houses, its predictions are way off, because those quirks don't repeat.

**Quiz:** coming in the practice at the end.

## Train, validation and test sets

No note here. Nothing to do.

## Regularization

**Rehearsal:** coming in the practice at the end.

**L1 vs L2** (L1 is not from the episode; the episode only covers L2):
- **L2** adds the *squared* size of the weights to the loss. It pushes all weights towards small values, but rarely to exactly zero.
- **L1** adds the *absolute* size of the weights to the loss. It tends to push some weights all the way to zero, so the model ends up ignoring some inputs. That makes L1 useful when you suspect many inputs don't matter.
- In short: L2 shrinks every weight a bit; L1 switches some weights off completely.

## To review

I can't set reminders, so here is a list to copy:

- **Overfitting**, Wednesday 23 December 2026: review what overfitting is, the training vs new-data error gap, and the examples.

## Check

- Overfitting idea checked, examples given, review on the list, quiz below.
- Regularization L1 vs L2 explained, rehearsal below.

## Practice: Why models fail on new data

One question at a time. Answer, and I'll give feedback and ask the next.

**Question 1 (Overfitting):** What sign tells you a model is overfitting?
