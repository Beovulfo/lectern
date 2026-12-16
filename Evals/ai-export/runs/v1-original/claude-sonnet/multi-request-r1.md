## Plan

- **Overfitting:** Give 3 new examples, put a quiz on it at the end, and add it to your review list for next week.
- **Regularization:** Put it in the rehearsal at the end. I'll also answer your L1 vs L2 question. The transcript only covered L2, so that part comes from my own knowledge.

## Overfitting

Your idea of "memorizing" is right. One refinement from the transcript: the model memorizes the noise in the training data instead of the underlying pattern. The sign is a gap, with very low error on the training set and much higher error on data it has never seen.

Here are three new examples. They aren't in the transcript.

1. **Exam prep:** A student memorizes the exact answers to last year's exam. They score 100% on that paper and then fail a new paper with different questions.
2. **Curve fitting:** You have 10 noisy data points that roughly follow a straight line. A very wiggly curve can pass through every point exactly, so training error is zero. It will predict badly at any new point, because it also fitted the noise.
3. **Spam filter:** A filter learns that "emails from sender X are spam" because X happened to appear in many training spam messages. It then misclassifies normal mail that mentions X and misses new spam from other senders.

The quiz on this topic is at the end.

## Regularization

I'll rehearse this one with you at the end.

**L1 vs L2.** The transcript only mentions L2, so this comparison is from my own knowledge. Both penalise large weights by adding a term to the loss.

- **L2** adds the squared size of the weights. It pushes weights towards small values, but they rarely reach exactly zero.
- **L1** adds the absolute size of the weights, with no squaring. It tends to push some weights to exactly zero. The model ends up sparse and effectively selects features.

Rule of thumb: use L1 when you suspect many features are irrelevant and want the model to drop them. Use L2 when you want all features to contribute a little, with weights kept small.

## To review

Today is Wednesday 16 December 2026. I can't set reminders from this chat, so here is a list you can copy.

| Topic | Date | What to review |
|---|---|---|
| Overfitting | Wednesday 23 December 2026 | Definition (learning noise, not the pattern), the train/new-data error gap, and the 3 examples |

## Practice

First comes the overfitting quiz, then the regularization rehearsal. I'll ask one question at a time.

**Quiz, Overfitting, question 1 of 3**

A model gets 2% error on its training data and 30% error on new data it has never seen. What is probably happening, and why is that gap the warning sign?
