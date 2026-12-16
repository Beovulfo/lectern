**Plan**
- **Overfitting:** check your "memorizing" idea, give 2 new examples, add a review for next week, quiz at the end.
- **Regularization:** explain L1 vs L2, rehearsal at the end.

## Overfitting

Mostly right. "Memorizing" is a good way to say it. To be exact, the episode says the model learns the *noise* in the training data instead of the *pattern*. The sign is a gap: very low error on the training set, much higher error on new data.

Two more examples (mine, not from the episode):
- **Spam filter:** it learns that every spam email in training came from addresses ending in ".xyz". New spam from Gmail addresses gets through. It learned a coincidence, not what makes spam spam.
- **House prices:** a model fits 20 houses so closely that it "knows" the blue house sold for more. It scores almost perfectly on those 20 houses but predicts badly for the next street, because paint color was noise.

Quiz: coming at the end.

## Regularization

Rehearsal: coming at the end.

**L1 vs L2** (the episode only covered L2, so this part is from me):
- **L2** adds the *squared* size of the weights to the loss. It shrinks all weights towards small values, but they rarely reach exactly zero.
- **L1** adds the *absolute* size of the weights to the loss. It tends to push some weights to exactly zero, so the model ends up using fewer inputs. That's why L1 is often used to pick out which features matter.
- In short: L2 makes all weights small, L1 makes some weights zero.

## To review

| Topic | Date | What to review |
|---|---|---|
| Overfitting | Wednesday 23 December 2026 | Noise vs pattern, and the training/new-data error gap |

I can't set reminders here, so copy this into your calendar or to-do app.

## Practice

Two topics: Overfitting (quiz, 3 questions) and Regularization (rehearsal, 3 questions). One question at a time.

**Question 1 (Overfitting):** A model has 2% error on its training data and 30% error on new data. What is going on, and how can you tell?
