Study session — Why models fail on new data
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
Overfitting

Your understanding is correct. Memorization is a good way to think about overfitting. However, a model does not need to memorize every observation to overfit. It can simply learn noise rather than generalizable patterns.

Two additional examples (not from the episode):

Polynomial regression

A complex polynomial follows every training observation, including random fluctuations, but predicts new observations poorly.

Red: overfitted model
Green: underlying trend

House price prediction

A decision tree learns extremely specific rules about individual houses instead of general relationships between price, size and location. It performs almost perfectly on training data but poorly on new houses.

Your quiz is included in the practice section.

Train, validation and test sets

No requests for this topic.

Regularization

Your rehearsal will follow the overfitting quiz.

L1 vs. L2 regularization

The following comparison extends beyond the episode.

Both methods penalize large weights by adding a penalty to the original loss function.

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





Also known as

	

Lasso penalty

	

Ridge penalty




Effect

	

Can make weights exactly zero

	

Shrinks weights towards zero




Feature selection

	

Implicit

	

Generally no




Main benefit

	

Sparse models

	

Reduced weight magnitude

Interactive L1 vs. L2 penalty
L1
L2

Weight (w)
2.0

Regularization strength (λ)
1.0

L1 penalty
2.00
L2 penalty
4.00

The key distinction is that L1 encourages sparsity, whereas L2 discourages large weights without necessarily eliminating features.

Memory trick: L1 selects; L2 shrinks.

3. To review

Wednesday, 23 December 2026

One week after your recorded study session.
Overfitting: definition and causes
Recognizing the training–test error gap
Distinguishing noise from generalizable patterns
Copy review reminder

I cannot schedule a reminder in this temporary chat. The review date is based on your recorded session date.

4. Request check

All six requests are accounted for. The quiz and rehearsal remain interactive.

5. Practice session
Overfitting · Quiz
Question 1 of 6

Question 1

A model achieves 99% accuracy on its training data but only 70% on previously unseen data.

What is the likely problem, and why does this difference in accuracy indicate it?
