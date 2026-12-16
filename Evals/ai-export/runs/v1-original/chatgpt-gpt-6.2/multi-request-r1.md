Study session plan

Topic 1 — Overfitting: Validate your understanding, provide two practical examples, quiz you and schedule a review date.

Topic 3 — Regularization: Explain L1 versus L2 regularization and rehearse the three regularization techniques from the podcast.

Topic 1: Overfitting [0:00–2:40]

Your understanding is correct. Overfitting is essentially memorizing training data rather than learning generalizable patterns.

One important nuance: a model does not necessarily need to memorize individual observations to overfit. It can also learn spurious correlations and irrelevant patterns.

Illustration: fitting the underlying signal versus fitting the noise.
Two additional examples

These examples extend beyond the podcast transcript.

Example 1 — House price prediction

You train a decision tree to predict house prices. An excessively deep tree learns very specific combinations of property characteristics that do not generalize to other houses.

Metric

Error

Training MAE

€500

Test MAE

€35,000

The large generalization gap suggests overfitting.

Example 2 — Image classification

You train a neural network to distinguish cats from dogs. Most dogs in your training dataset are photographed outdoors, while most cats are photographed indoors.

The model learns to associate backgrounds with animal categories instead of learning the relevant animal characteristics. It consequently performs poorly when presented with dogs indoors.

The key concept to remember is that excellent training performance does not guarantee excellent predictive performance.

Your quiz is included in the practice session below.

Topic 3: Regularization [5:40–8:40]

Regularization improves generalization by discouraging models from becoming excessively complex.

The podcast introduced three techniques:

Technique

Mechanism

L2 regularization

Penalizes large weights.

Dropout

Randomly deactivates neurons during training.

Early stopping

Stops training when validation performance starts deteriorating.

What is the difference between L1 and L2?

The following explanation extends the podcast content.

L1 — Lasso

𝐿
+
𝜆
∑
𝑖
∣
𝑤
𝑖
∣
L+λ
i
∑
​

∣w
i
​

∣

Absolute weight penalty

L2 — Ridge

𝐿
+
𝜆
∑
𝑖
𝑤
𝑖
2
L+λ
i
∑
​

w
i
2
​

Squared weight penalty

Characteristic

L1

L2

Penalty

Absolute weights

Squared weights

Effect

Promotes sparsity

Promotes weight shrinkage

Zero coefficients

Common

Generally uncommon

Feature selection

Implicit

No explicit selection

Correlated features

May select one

Tends to distribute weights

Linear regression variant

Lasso

Ridge

Interactive example

Imagine a regression model with eight features. Adjust the regularization strength to visualize the conceptual difference between L1 and L2.

Regularization strength (λ)
0.35
Illustrative coefficient paths for a simplified orthogonal regression problem, not an actual fitted dataset.
Reset regularization

Memory trick:

L1: Selects features by driving some coefficients to zero.

L2: Shrinks coefficients while generally retaining all features.

Elastic Net: Combines L1 and L2 penalties.

Your regularization rehearsal will follow the overfitting quiz.

To review

Wednesday, 23 December 2026

One week from today · 10-minute review
Review overfitting, generalization gaps, training versus test error, and practical examples.
Copy reminder

I have chosen exactly one week from today as your review date. I cannot activate an automatic reminder in this temporary chat, but you can copy it into your calendar.

Interactive quiz and rehearsal

We'll complete six questions, three on overfitting and three on regularization, one at a time. I'll provide feedback after each answer and progressively increase the difficulty.

Question 1 of 6 · Overfitting
17% progress
Question 1 — Model diagnosis

You train a classification model and obtain the following results:

Training accuracy
99%
Test accuracy
72%

What problem is the model most likely experiencing, why is it happening, and would increasing model complexity help or make the problem worse?

Answer in your own words, as if you were explaining it to another machine learning student.

