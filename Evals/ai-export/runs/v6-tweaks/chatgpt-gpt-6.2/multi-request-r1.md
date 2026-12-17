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

	

Explain L1 versus L2

2. Topic-by-topic review
Topic 1 — Overfitting

Your understanding is correct. Overfitting is essentially memorizing training data rather than learning generalizable patterns. The key symptom is the gap between training error and unseen data error.

Two additional examples:

House price prediction: A model learns the exact prices of training properties but produces inaccurate predictions for new properties. (not from the episode)

Image classification: A model learns to recognize dogs based on their backgrounds rather than their physical characteristics. It fails when dogs appear in unfamiliar environments. (not from the episode)

Your quiz will follow at the end.

Topic 2 — Train, validation and test sets

No requests recorded. Skipped.

Topic 3 — Regularization

Regularization fights overfitting by discouraging excessive model complexity.

L1 versus L2 regularization

Both introduce a penalty into the loss function, but they calculate it differently.

L1 regularization

𝐿
′
=
𝐿
+
𝜆
∑
𝑖
∣
𝑤
𝑖
∣
L
′
=L+λ
i
∑
	​

∣w
i
	​

∣

Uses absolute weight values.

(not from the episode)
L2 regularization

𝐿
′
=
𝐿
+
𝜆
∑
𝑖
𝑤
𝑖
2
L
′
=L+λ
i
∑
	​

w
i
2
	​


Uses squared weight values.

Characteristic

	

L1

	

L2




Penalty

	

Absolute

	

Squared




Weight reduction

	

Can reach exactly zero

	

Towards zero




Feature selection

	

Implicit

	

Generally no




Regression name

	

Lasso

	

Ridge

(not from the episode)

Imagine a model with four feature weights:

Original weights
W1

4

W2

2

W3

0.8

W4

0.3

With L1

W1

2.8

W2

0.9

W3

0.0

W4

0.0

With L2

W1

2.5

W2

1.3

W3

0.5

W4

0.2

Illustrative weights, not calculated from an actual model. (not from the episode)

Remember: L1 promotes sparsity, whereas L2 promotes smaller weights. (not from the episode)

Your rehearsal will cover L2, dropout and early stopping, as explained in the episode.

3. To review

Wednesday, 23 December 2026

One week after your recorded study session

Overfitting

Definition and causes.

Training versus unseen data error.

Recognizing overfitting in practice.

Copy review reminder

I used 16 December as your study-session date. I cannot schedule reminders in this temporary chat.

4. Request checklist

Check understanding of overfitting — Done

Two additional examples — Done

Review next week — Done

Explain L1 versus L2 — Done

Overfitting quiz — Coming up

Regularization rehearsal — Coming up

5. Interactive practice

Episode: Why models fail on new data

Six questions: three on overfitting and three on regularization.

Question 1 of 6 · Overfitting
0% completed

A model achieves 1% training error but 25% error on unseen data. (not from the episode)

What does this gap suggest about what the model has learned?
