Study plan

Train, validation and test sets: Challenge your understanding of data leakage, model selection and unbiased generalization estimates.

Regularization: Test your understanding of L2 regularization, dropout and early stopping through mathematical reasoning and practical scenarios.

Topic 2: Train, validation and test sets

2:40–5:40

You requested a hard quiz because you are not entirely confident in your understanding.

I'll test whether you can apply these concepts beyond their textbook definitions, particularly when standard experimental procedures become unreliable.

The questions will cover:

Data leakage during model development.

Overfitting to the validation set.

Reliability of generalization estimates.

Experimental design under realistic constraints.

Some scenarios will extend beyond the podcast transcript to test deeper understanding.

Topic 3: Regularization

5:40–8:40

You requested particularly difficult questions. I'll focus on understanding the underlying mechanisms rather than memorizing definitions.

The questions will cover:

L2 regularization and its mathematical implications.

Dropout and its effects on neural networks.

Early stopping as implicit regularization.

The relationship between regularization, model complexity and generalization.

I'll also introduce mathematical and practical scenarios beyond the transcript.

Interactive assessment
Question 1 of 10
Very hard
When the validation set becomes unreliable
Topic 2 · Applied reasoning

You are developing a binary classification model using one million observations, divided into training, validation and test sets.

Over three months, your team conducts 2,000 experiments, repeatedly selecting architectures, features and hyperparameters based on the same validation set.

Your final model achieves the following results:

Training

0.98

Validation

0.94

Test

0.81

Evaluation metric: ROC-AUC

All three datasets were independently sampled from the same underlying population, and the test set was accessed only once.

Explain:

What mechanism could explain the substantial discrepancy between validation and test performance?

How can this happen if the model never directly trained on validation observations?

How would you redesign the experimental methodology to prevent this problem?

Can you modify the model after observing the test result and still use that same test set as an unbiased final evaluation?

Answer as though you were defending your experimental methodology before a panel of senior machine learning researchers.

I'll evaluate your conceptual accuracy, technical depth and practical reasoning before moving to the next question.
