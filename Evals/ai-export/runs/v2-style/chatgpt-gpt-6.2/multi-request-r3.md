Study plan

Overfitting: clarify your understanding, give two examples, quiz you and schedule a review date.

Regularization: explain L1 versus L2 and rehearse the different regularization techniques.

Topic 1: Overfitting [0:00–2:40]

Your understanding is correct. Overfitting is essentially memorizing training data rather than learning generalizable patterns. However, it doesn't necessarily require literal memorization.

Two additional examples

These examples go beyond the podcast transcript.

Example 1 — House price prediction

A model learns the peculiarities of individual houses rather than general relationships between price, size and location. It predicts training house prices accurately but performs poorly on unseen properties.

Example 2 — Polynomial regression

A high-degree polynomial fits every training observation, including random noise, but fails to capture the underlying relationship.

Training observations

Learns the pattern

Learns the noise

The key diagnostic is a large gap between low training error and high validation or test error.

Your quiz is coming at the end.

Topic 3: Regularization [5:40–8:40]

Regularization reduces overfitting by discouraging excessive model complexity.

The podcast introduced three techniques:

Technique

How it works

L2

Penalizes large weights.

Dropout

Randomly deactivates neurons during training.

Early stopping

Stops training when validation performance starts deteriorating.

L1 vs. L2 regularization

The following extends the podcast content.

L1 — Lasso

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

Encourages sparse weights. Some become exactly zero.

L2 — Ridge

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

Shrinks weights towards zero without generally making them exactly zero.

For example, imagine a model with five coefficients. After training with different regularization techniques, you might obtain:

Illustrative coefficient values

L1

w1

0.80

w2

0.00

w3

0.50

w4

0.00

w5

0.00

L2

w1

0.65

w2

0.12

w3

0.42

w4

0.08

w5

0.03

Remember:

L1 performs implicit feature selection.

L2 reduces the influence of features without necessarily removing them.

Both use a hyperparameter, λ, to control regularization strength.

Combining L1 and L2 is called Elastic Net.

We'll rehearse these concepts during the practice.

To review

Wednesday, 23 December 2026

Overfitting · 10-minute review
Copy
Review the training–validation error gap, memorization versus generalization, and practical examples.

I've chosen exactly one week from today. I cannot activate an automatic reminder in this temporary chat.

Interactive practice

Question 1 of 6

Overfitting

You train three classification models and obtain these results:

Model

Training accuracy

Validation accuracy

A

99%

71%

B

92%

90%

C

65%

63%

Which model is overfitting, which is likely underfitting, and which generalizes best? Explain why.
