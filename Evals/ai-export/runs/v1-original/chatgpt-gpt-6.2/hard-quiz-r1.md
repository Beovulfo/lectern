Study plan

Topic 2 — Train, validation and test sets: Challenge your understanding through realistic experimental design, data leakage and model selection scenarios.

Topic 3 — Regularization: Test your understanding of L2, dropout and early stopping through mathematical reasoning, model diagnostics and counterintuitive scenarios.

Topic 2: Train, validation and test sets

Your hard quiz will focus on whether you understand the underlying statistical principles rather than simply the purpose of each dataset.

Based on the transcript, I will assess your understanding of:

Independence of the test set.

Hyperparameter optimization.

Reliable generalization estimates.

Overfitting during model selection.

I will also introduce advanced scenarios involving temporal leakage, selection bias and cross-validation. These extend beyond the original transcript.

Topic 3: Regularization

Your hard quiz will assess whether you understand why regularization works, under which circumstances it fails, and how different regularization techniques affect model behavior.

We will cover L2 regularization, dropout and early stopping, as explained in the transcript.

Beyond the transcript, I will introduce the bias-variance trade-off, gradient dynamics and interactions between regularization techniques.

Interactive assessment
Expert difficulty
Question 1 of 10
Topic 2 · Model selection bias

Question 1 — Can you overfit the validation set without training on it?

A data scientist trains 1,000 different model configurations using the same training dataset and selects the model with the lowest validation RMSE.

The selected model produces the following results:

Training RMSE
0.42
Validation RMSE
0.45
Test RMSE
0.81

Assume all three datasets are sufficiently large, independently sampled from the same distribution, and contain no data leakage.

Explain:

How could the validation performance be so much better than the test performance, despite never using validation data to calculate gradients?

Why does evaluating 1,000 configurations increase this risk?

How would you redesign the experimental methodology to mitigate this problem?

Answer as if you were defending your methodology in a technical interview. I will evaluate your reasoning, provide feedback, score your answer out of 10, and then move to the next question.

