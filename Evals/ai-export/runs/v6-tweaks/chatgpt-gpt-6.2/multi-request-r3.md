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

2. Topic by topic
Overfitting

Your understanding is correct. Memorizing is a good way to think about overfitting. More precisely, the model learns the noise in the training data rather than the underlying pattern.

Illustration of overfitting (not from the episode).

Two additional examples:

House price prediction: A model memorizes individual property prices instead of learning the relationship between location, size and price. It performs poorly on new properties. (not from the episode)

Image classification: A model learns to recognize dogs because most dogs in its training dataset appear on grass. It struggles to recognize dogs indoors. (not from the episode)

Your quiz is coming in the practice section.

Regularization

Regularization fights overfitting by penalizing model complexity.

The episode covered L2, dropout and early stopping.

L1 vs. L2 regularization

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





Effect on weights

	

Can make them exactly zero

	

Pushes them towards zero




Feature selection

	

Encourages it

	

Generally retains features




Typical solution

	

Sparse

	

Distributed small weights

(not from the episode — except for the L2 squared penalty and its weight-shrinking effect.)

L1 vs. L2 penalties

L1: |w|

L2: w²

Penalty functions with λ = 1 (not from the episode).

Imagine a model with five features. After regularization, its weights might look like this:

L1 regularization

0.80

W1

0.00

W2

0.40

W3

0.00

W4

0.00

W5

L2 regularization

0.60

W1

0.15

W2

0.30

W3

0.10

W4

0.05

W5
Illustrative weights, not actual training results (not from the episode).

Remember: L1 encourages sparsity; L2 encourages small weights. (not from the episode)

Your regularization rehearsal is coming in the practice section.

3. To review

I cannot schedule a reminder in this temporary chat. I have used Thursday, 17 December 2026, as today's actual date.

Thursday, 24 December 2026

Overfitting — review in one week
Copy
Review the definition of overfitting and how to identify it from the error gap.
4. Request checklist

Check your understanding of overfitting

Done above

Provide two additional examples

Done above

Quiz on overfitting

Coming up

Add next week's review

Done above

Rehearse regularization

Coming up

Explain L1 vs. L2

Done above
5. Interactive practice
Question 1 of 6
Overfitting · Quiz

A model achieves a training error of 0.5% but an error of 25% on previously unseen data. (not from the episode — hypothetical scenario)

What does this gap suggest about what the model has learned?

Answer in your own words.
