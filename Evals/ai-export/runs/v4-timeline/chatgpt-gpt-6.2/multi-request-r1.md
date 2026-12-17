Study plan

Overfitting: Check your understanding, give two new examples, quiz you and schedule a review.

Train, validation and test sets: Skipped, as you left no note.

Regularization: Explain L1 versus L2 and include regularization in your rehearsal.

1. Overfitting

Your understanding is correct. Overfitting is essentially memorizing training data rather than learning generalizable patterns. More precisely, the model learns noise alongside meaningful information.

Two additional examples (not from the episode):

House price prediction: A model learns the exact prices of the houses in its training dataset but makes poor predictions for previously unseen properties.

Image classification: A model learns to recognize dogs because most training pictures contain grass. It subsequently struggles to recognize dogs photographed indoors.

The key symptom is a significant gap between training performance and performance on unseen data.

Your quiz is included in today's practice below.

2. Train, validation and test sets

No note. Nothing to review here today.

3. Regularization

The episode introduces three techniques for reducing overfitting: L2 regularization, dropout and early stopping.

L1 vs. L2 regularization

The following comparison extends beyond the episode.

Both techniques penalize large weights, but they calculate the penalty differently.

Property

	

L1

	

L2




Penalty

	

𝜆
∑
𝑖
∣
𝑤
𝑖
∣
λ∑
i
	​

∣w
i
	​

∣

	

𝜆
∑
𝑖
𝑤
𝑖
2
λ∑
i
	​

w
i
2
	​





Effect

	

Can make weights exactly zero

	

Shrinks weights towards zero




Feature selection

	

Implicit

	

Generally no




Typical benefit

	

Sparse models

	

Stable models

Visualizing the penalties

L1: |w|

L2: w²

Comparison assuming λ = 1.

For example, imagine a model with five feature weights:

Original

	

After L1*

	

After L2*




4.0

	

3.2

	

2.8




2.0

	

1.3

	

1.4




0.5

	

0.0

	

0.3




0.2

	

0.0

	

0.1




0.1

	

0.0

	

0.05

*Illustrative values, not calculated from an actual model.

Memory aid: L1 promotes sparsity; L2 promotes shrinkage.

Your regularization rehearsal will follow the overfitting quiz.

To review

Wednesday, 23 December 2026

Overfitting · 7-day review
Explain overfitting in your own words.
Recognize the training–validation error gap.
Give two examples of poor generalization.
Copy review plan

I've interpreted next week as seven days from today. I cannot set an automatic reminder in this temporary chat.

Practice session

Episode: Why models fail on new data

Question 1 of 6 · Overfitting quiz
17%

A model achieves 99% accuracy on its training data but only 65% on previously unseen data.

What is likely happening, and why?
