## Your requests

1. **2:40, Overfitting**: your idea that overfitting is "basically memorizing" (check it).
2. **2:40, Overfitting**: give you a couple more examples.
3. **2:40, Overfitting**: quiz you on it.
4. **2:40, Overfitting**: remind you to go over it again next week.
5. **8:40, Regularization**: rehearse this topic.
6. **8:40, Regularization**: explain the difference between L1 and L2.

## Episode: Why models fail on new data

### Overfitting

**Your idea: "basically memorizing."** Mostly right. The episode says an overfit model learns the *noise* in its training data instead of the *pattern*. "Memorizing" is a good way to picture that. The piece to add is how you spot it: very low error on the training set, much higher error on new data it has never seen.

**More examples** (all not from the episode):

- **Student and past exams.** A student memorizes the answers to last year's exam papers word for word. On those papers they score 100%. On this year's exam, with new questions on the same topics, they fail. They learned the answers, not the subject.
- **House prices.** A model predicts house prices from a small dataset. In that data, by chance, the three houses with blue front doors were expensive. The model learns "blue door means expensive". It looks perfect on its training houses and gets new houses wrong, because door colour was noise.
- **Spam filter.** A spam filter is trained on emails where most spam happened to be sent on Tuesdays. It learns "Tuesday means spam". On new mail it flags normal Tuesday emails and misses spam sent on other days.

In each case, training error is low and error on new data is high. That is the gap the episode describes.

**Quiz:** coming in the practice below.

**Reminder:** on the "To review" list below.

### Train, validation and test sets

You didn't leave a note here.

### Regularization

**Rehearsal:** coming in the practice below.

**L1 vs L2.** The episode only covers L2, so everything here about L1 is not from the episode.

- **L2** (from the episode): adds the *squared* size of the weights to the loss. This pushes weights towards small values.
- **L1** (not from the episode): adds the *absolute* size of the weights to the loss (the size without the square). This tends to push many weights all the way to exactly zero, not just to small values (not from the episode).
- **What that means in practice** (not from the episode): L2 keeps every input but shrinks them all. L1 often switches some inputs off completely, so it also acts as a way to pick which inputs matter.

A quick picture (not from the episode): with 100 inputs, L2 might leave you with 100 small weights. L1 might leave you with 15 non-zero weights and 85 zeros.

## To review

I can't set reminders, so here is the list to copy:

- **Wednesday 23 December 2026**: Overfitting. Go over what it is (learning noise instead of the pattern) and its sign (low training error, high error on new data).

## Check

1. "Basically memorizing" idea: done above.
2. More examples: done above.
3. Quiz on Overfitting: coming up in the practice below.
4. Reminder next week: done above, in "To review".
5. Rehearse Regularization: coming up in the practice below.
6. L1 vs L2: done above.

## Practice: Why models fail on new data

Quiz on Overfitting first, then the rehearsal on Regularization. One question at a time.

**Question 1 (Overfitting):** A model has 2% error on its training set and 35% error on new data. What does this gap tell you about the model?
