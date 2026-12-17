1. Your requests

Time

	

Topic

	

Request




2:40

	

Overfitting

	

Check your understanding of memorization.




2:40

	

Overfitting

	

Give two additional examples.




2:40

	

Overfitting

	

Quiz you.




2:40

	

Overfitting

	

Review next week.




8:40

	

Regularization

	

Rehearse the topic.




8:40

	

Regularization

	

Explain the difference between L1 and L2.

2. Topic explanations
Overfitting

Your understanding is correct. Overfitting is essentially memorizing training data rather than learning patterns that generalize to unseen data.

Two additional examples:

House price prediction: A model learns irrelevant details about individual houses instead of general relationships between size, location and price. It predicts training prices accurately but performs poorly on new properties. (not from the episode)

Image classification: A model learns that dogs appear on green backgrounds because most training pictures of dogs contain grass. It then struggles to recognize dogs indoors. (not from the episode)

The key indicator is low training error and significantly higher error on unseen data.

Your quiz is included in the practice below.

Regularization

L1 and L2 both penalize model complexity, but they apply different mathematical penalties.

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

Absolute weight penalty.

(not from the episode)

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


Squared weight penalty.

Illustration of the penalty functions (not from the episode).

Property

	

L1

	

L2




Weight reduction

	

Can produce exact zeros

	

Pushes weights towards zero




Feature selection

	

Implicit

	

Generally retains features




Result

	

Sparse model

	

Smaller weights




Penalty for weight = 3

	

3λ

	

9λ

The comparison above contains additional information (not from the episode).

Remember: L1 can eliminate weights; L2 shrinks them. (not from the episode)

Your rehearsal will cover the three techniques presented in the episode: L2, dropout and early stopping.

3. To review

I cannot schedule an actual reminder from this temporary chat.

Wednesday, 23 December 2026

Overfitting · Weekly review
Copy
Review memorization versus generalization, the error gap and practical examples.

I used next Wednesday, one week after your stated study session date.

4. Completion check

Overfitting understanding — done

Two additional examples — done

Overfitting quiz — coming up

Weekly review — listed, not scheduled

Regularization rehearsal — coming up

L1 vs L2 explanation — done

5. Interactive practice
Question 1 of 6
Overfitting · Quiz

A model achieves a training error of 1% but an error of 25% on unseen data. (not from the episode)

What does this error gap suggest about what the model has learned?

Answer in your own words.
