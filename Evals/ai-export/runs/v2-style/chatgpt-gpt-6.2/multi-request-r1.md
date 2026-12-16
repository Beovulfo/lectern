Study plan

Overfitting: Check your understanding, give two examples, quiz you and schedule a review date.

Regularization: Explain L1 versus L2 and rehearse the different regularization techniques.

Topic 1: Overfitting [0:00–2:40]

Your understanding is correct. Overfitting is essentially memorizing training data rather than learning patterns that generalize. However, it does not necessarily involve literal memorization.

Two additional examples

House price prediction

A model learns insignificant details about individual houses instead of general relationships between price, size and location. It performs poorly on unseen properties.

Image classification

A model learns that dogs usually appear on grass because most training images have that background. It then struggles to recognize dogs indoors.

Generalizable pattern
Overfitted model

These examples go beyond the transcript.

How to recognize overfitting
Training error
Validation error

Training error continues decreasing while validation error starts increasing. The model is losing its ability to generalize.

Your quiz is coming at the end.

Topic 3: Regularization [5:40–8:40]

Regularization reduces overfitting by discouraging excessive model complexity.

L1 vs. L2 regularization

The following comparison extends the transcript.

Property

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

Can eliminate weights

Shrinks weights

Exactly zero weights

Common

Generally uncommon

Feature selection

Implicit

No

Result

Sparse model

Distributed weights

Illustrative effect on model weights
Five features, before and after regularization

No regularization

W1

0.90

W2

0.65

W3

0.30

W4

0.20

W5

0.10

L1 regularization

W1

0.65

W2

0.35

W3

0.00

W4

0.00

W5

0.00

L2 regularization

W1

0.60

W2

0.43

W3

0.20

W4

0.13

W5

0.06

Memory trick: L1 promotes sparsity. L2 promotes small weights.

Regularization techniques to remember

Technique

How it works

L1

Penalizes absolute weight values.

L2

Penalizes squared weight values.

Dropout

Randomly deactivates neurons during training.

Early stopping

Stops training when validation performance deteriorates.

We will rehearse these techniques after the overfitting quiz.

To review

Wednesday, 23 December 2026

Overfitting — one week from today

Review the training-validation error gap, generalization and practical examples of overfitting.

Copy reminder

I cannot activate automatic reminders in this temporary chat. You can request one in a regular chat.

Practice session
Question 1 of 6 · Overfitting
0% completed

A classification model achieves 99% training accuracy but only 72% validation accuracy.

What problem does this suggest, and why is high training accuracy alone insufficient to judge the model's quality?
