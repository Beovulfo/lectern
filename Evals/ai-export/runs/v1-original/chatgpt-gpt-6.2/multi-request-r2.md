Study session — Machine Learning Basics

Wednesday, 16 December 2026

Today's plan

Overfitting: Validate your understanding, provide two examples, quiz you and schedule a review for next week.

Regularization: Explain L1 versus L2 and rehearse the three regularization techniques from the podcast.

Topic 1: Overfitting [0:00–2:40]

Your interpretation is correct: overfitting is essentially memorizing rather than generalizing.

However, there is a subtle distinction: a model does not necessarily need to memorize individual observations to overfit. It can also learn spurious correlations or patterns that do not generalize to unseen data.

Two additional examples
Example 1 — Polynomial regression

A high-degree polynomial fits every training observation almost perfectly, including random fluctuations. A simpler model captures the underlying relationship and may predict unseen observations more accurately.

Example 2 — Image classification
Training image
Unseen image

Imagine training a cow recognition model where every cow appears on grass. The model learns to associate grass with cows rather than learning the animal's physical characteristics.

When presented with a cow on a beach, the model fails to recognize it.

How to identify overfitting
Training vs. validation error
Training error
Validation error

The key takeaway from the transcript is the generalization gap: low training error combined with substantially higher error on unseen data.

The examples and graphs above are supplementary material to the podcast.

Your quiz is included in the practice session at the end.

Topic 3: Regularization [5:40–8:40]

Regularization aims to improve generalization by constraining the model's ability to learn unnecessarily complex relationships.

The podcast introduced three techniques:

Technique

Mechanism

Effect

L2 regularization

Penalizes squared weights

Encourages smaller weights

Dropout

Randomly deactivates neurons during training

Reduces dependence on particular neurons

Early stopping

Stops training around the minimum validation error

Prevents excessive learning of training noise

What is the difference between L1 and L2?

This is additional material not covered in the transcript.

Both techniques modify the loss function by introducing a penalty controlled by a hyperparameter,
𝜆
λ.

L1 regularization
Lasso in linear regression
𝜆
∑
𝑖
∣
𝑤
𝑖
∣
λ
i
∑
​

∣w
i
​

∣

Encourages sparsity. Some weights can become exactly zero.

L2 regularization
Ridge in linear regression
𝜆
∑
𝑖
𝑤
𝑖
2
λ
i
∑
​

w
i
2
​

Encourages weight shrinkage. Weights generally remain nonzero.

Interactive example

Imagine a regression model with eight features. Adjust the regularization strength to see an illustrative comparison of how their coefficients change.

Regularization strength (λ)
0.50
None
Medium
High
L1
3 of 8 coefficients equal to zero
L2
0 of 8 coefficients equal to zero
Simplified analytical illustration using orthonormal features, not a fitted real-world model.
Reset regularization
When would you use each?

Situation

Technique

Many potentially irrelevant features

L1

Embedded feature selection

L1

Many useful but correlated features

L2

Sparse, interpretable coefficients

L1

Combining sparsity and shrinkage

Elastic Net (L1 + L2)

Memory trick: L1 promotes elimination; L2 promotes shrinkage.

We will rehearse L1, L2, dropout and early stopping during the practice session.

To review

Wednesday, 23 December 2026

Review overfitting — 10 minutes

Definition, generalization gap, training versus validation error, and two practical examples of overfitting.

Copy reminder

I have chosen next Wednesday, exactly one week from today. I cannot activate an automatic reminder in this temporary chat, but you can copy the reminder or request it in a regular chat.

Interactive quiz and rehearsal

We'll complete six questions, three per topic, progressing from conceptual understanding to practical application. I'll provide feedback after each answer before moving to the next question.

Question 1 of 6
Overfitting
Diagnose the model

You train two classification models on the same dataset.

Metric

Model A

Model B

Training accuracy

99%

91%

Validation accuracy

76%

89%

Which model is overfitting more, which would you prefer to deploy, and why?

Explain your reasoning rather than simply choosing a model.

Answer in your own words, and I'll assess your understanding before moving to question 2.
