ChatGPT said:
Study plan

Overfitting: two practical examples, a quiz and a review next week.

Regularization: explain L1 versus L2 and rehearse the three regularization techniques.

Topic 1: Overfitting

Your interpretation is correct. Overfitting is essentially memorizing training data rather than learning patterns that generalize. More precisely, the model learns noise alongside genuine patterns.

Two examples (not from the episode):

House price prediction: A model learns the exact prices of its training houses, including random pricing anomalies. It performs poorly when predicting prices for new houses.

Image classification: A model learns to recognize dogs because most dogs in its training dataset appear on grass. It struggles to recognize dogs indoors because it learned an irrelevant pattern.

The key indicator is low training error combined with significantly higher validation or test error.

Your quiz is coming at the end.

Topic 3: Regularization
Difference between L1 and L2

The L1 explanation and extended comparison are not from the episode.

Both techniques penalize large weights by adding a penalty to the loss function.

	

L1 (Lasso)

	

L2 (Ridge)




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

	

Pushes weights towards zero




Feature selection

	

Implicit

	

Generally no




Typical result

	

Sparse model

	

More distributed weights

L1 vs. L2 penalty
L1 — Absolute
L2 — Squared

Concrete example (not from the episode): Imagine a model with five input features.

Weight

	

Original

	

After L1

	

After L2




w₁

	

4.00

	

2.80

	

2.90




w₂

	

0.30

	

0.00

	

0.15




w₃

	

0.10

	

0.00

	

0.04




w₄

	

2.00

	

1.20

	

1.40




w₅

	

0.05

	

0.00

	

0.02

These are illustrative values, not calculated training results.

The rule to remember: L1 encourages sparsity; L2 encourages smaller weights.

We will rehearse L2, dropout and early stopping during practice.

To review

Wednesday, 23 December 2026

One week from today

Overfitting: definition, training versus validation error, and practical examples.

Copy review reminder

I cannot schedule an automatic reminder from this temporary chat.

Practice session

Question 1 of 6

Overfitting

A machine learning model achieves 99% accuracy on its training data but only 65% on unseen data.

What is happening, and why?
