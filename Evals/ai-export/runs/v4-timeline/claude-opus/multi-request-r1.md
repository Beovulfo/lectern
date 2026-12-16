**Plan**
- **Overfitting:** check your idea, give 2 more examples, add a reminder for next week, and quiz you at the end.
- **Train, validation and test sets:** you skipped it, so nothing to do.
- **Regularization:** explain L1 vs L2, and rehearse it at the end.

---

### Overfitting

**Your idea: "overfitting is basically memorizing."** Mostly right. The episode says the model learns the *noise* in its training data instead of the *pattern*. "Memorizing" fits that well. The part to keep in mind is how you spot it: very low error on the training set and much higher error on new data. That gap is the sign.

**Two more examples** (not from the episode):
1. **A student and past exam papers.** A student learns the answers to last year's exam by heart. On those exact questions they score 100%. On this year's exam, with the same topics but new questions, they fail. They learned the answers, not the method.
2. **A spam filter.** It's trained on a few hundred emails, and by chance every spam email in that set was sent on a Monday. The filter learns "Monday = spam". It scores perfectly on its training emails, then flags normal Monday emails and misses spam sent on other days. It picked up a coincidence (noise) instead of the real signs of spam.

Quiz coming at the end.

### Train, validation and test sets

Skipped, nothing to do.

### Regularization

**L1 vs L2** (the episode only covers L2, so this whole part is not from the episode):
- **L2** adds the *squared* size of the weights to the loss. It shrinks all weights towards small values but rarely makes any of them exactly zero.
- **L1** adds the *absolute* size of the weights (no squaring). It tends to push some weights all the way to exactly zero. In effect it switches off features the model doesn't need, so it also works as a way of picking features.
- In short: L2 makes every weight small, while L1 makes many weights zero and leaves a few that matter.

Rehearsal coming at the end.

---

### To review
I can't set reminders from here, so here is a list you can copy:

- **Wednesday 23 December 2026:** Overfitting. What it is (learning noise instead of the pattern) and how to spot it (the gap between training error and error on new data).

---

### Practice: Why models fail on new data

Quiz on Overfitting first, then the rehearsal of Regularization.

**Question 1 (Overfitting):** A model has 2% error on its training data and 30% error on new data. What is going on, and what tells you so?
