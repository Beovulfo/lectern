ChatGPT said:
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

2. Topic review
Overfitting

Your interpretation is correct: overfitting is essentially memorizing rather than generalizing. More precisely, the model learns noise and training-specific patterns that do not generalize to unseen data.

Two examples (not from the episode):

House price prediction: A model learns insignificant characteristics of individual houses. It predicts training prices extremely well but performs poorly on new properties.

Image classification: A model learns to recognize dogs based on the background of training photographs rather than the animals themselves. It fails when dogs appear in unfamiliar environments.

Recognizing overfitting
Training error
Validation error
Illustrative learning curves (not from the episode).

Your quiz is included in today's practice.

Train, validation and test sets

No requests for this topic.

Regularization

Your rehearsal will cover L2 regularization, dropout and early stopping.

What is the difference between L1 and L2?

L1 was not covered in the episode. The following comparison contains additional material.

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

	

Encourages sparse weights

	

Encourages small weights




Zero weights

	

Often exactly zero

	

Typically nonzero




Feature selection

	

Implicit

	

Generally retains features




Main benefit

	

Sparsity

	

Stable weight shrinkage

How regularization affects weights
Illustrative example using five model coefficients

Without regularization

L1 regularization

L2 regularization

The key distinction to remember:

L1: encourages some weights to disappear.

L2: encourages weights to become smaller.

Both penalize model complexity and help combat overfitting.

3. To review

I cannot schedule an automatic reminder in this temporary chat. I have interpreted next week as seven days from today.

Wednesday, 23 December 2026

Overfitting

Review memorization versus generalization, training versus validation error, and practical examples of overfitting.

Copy review reminder
4. Request check

Overfitting understanding checked

Two additional examples provided

L1 vs. L2 explained

Review date recorded

Overfitting quiz — 3 questions

Regularization rehearsal — 3 questions

5. Practice session
Question 1 of 6 · Overfitting
17%

A model achieves 99% accuracy on its training data but only 65% on unseen data.

What is happening, and why is the training accuracy misleading?
