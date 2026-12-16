1. Your requests

Time

	

Topic

	

Request




2:40

	

Overfitting

	

Check your understanding




2:40

	

Overfitting

	

Give two more examples




2:40

	

Overfitting

	

Quiz you




2:40

	

Overfitting

	

Review next week




8:40

	

Regularization

	

Rehearse the topic




8:40

	

Regularization

	

Explain L1 vs. L2

2. Topic-by-topic review
Topic 1 — Overfitting

Your understanding is correct. Overfitting is essentially memorizing training-specific details, including noise, instead of learning patterns that generalize to unseen data.

Two additional examples (not from the episode):

House price prediction: A model learns the exact prices of training houses but makes large errors when predicting prices for new properties.

Image classification: A model learns to recognize dogs because most training images contain grass. When shown a dog indoors, it struggles to classify it correctly.

The characteristic signal is low training error combined with significantly higher error on unseen data.

Your quiz is included in the practice section below.

Topic 2 — Train, validation and test sets

No requests for this topic.

Topic 3 — Regularization

The episode introduces three techniques for reducing overfitting: L2 regularization, dropout and early stopping.

L1 vs. L2 regularization

The following comparison extends beyond the episode.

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

	

Can eliminate weights

	

Shrinks weights




Exactly zero weights

	

Common

	

Generally uncommon




Feature selection

	

Implicit

	

Generally no




Result

	

Sparse model

	

More distributed weights

Comparing L1 and L2 penalties

L1: |w|

L2: w²

Comparison assuming λ = 1. L2 penalizes large weights more heavily, while L1 encourages sparsity.

Concrete example (not from the episode):

Imagine a model with five feature weights:

Model

	

Weights




Original

	

4, −2, 0.8, 0.3, 0.1




With L1

	

3, −1, 0.4, 0, 0




With L2

	

2.5, −1.2, 0.5, 0.2, 0.05

These are illustrative values, not calculated optimization results.

The key distinction to remember:

L1: Encourages feature elimination.

L2: Encourages smaller weights.

Your regularization rehearsal will follow the overfitting quiz.

3. To review

Wednesday, 23 December 2026

Overfitting · Weekly review
Definition of overfitting
Training vs. unseen data error
Practical examples
Copy reminder

I've used your stated study-session date, 16 December, as the reference. I cannot schedule a reminder in this temporary chat.

4. Request checklist

 Understanding verified

 Additional examples provided

 Review date recorded

 L1 vs. L2 explained

 Overfitting quiz — 3 questions

 Regularization rehearsal — 3 questions

5. Interactive practice
Question 1 of 6 · Overfitting
0% completed

A model achieves 99% accuracy on its training data but only 65% on unseen data.

What is likely happening, and why?

Answer in your own words. I'll assess your answer before moving to the next question.