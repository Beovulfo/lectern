Quantum for beginners — Study session

Wednesday, 16 December 2026

Study plan

Superposition: Explain it intuitively, without mathematics, using everyday examples.

Entanglement: Explain why instantaneous quantum correlations cannot transmit information faster than light.

Decoherence: Reinforce your understanding and clarify its relationship with quantum computing.

The examples below are additional teaching material beyond the podcast transcript.

1. Superposition [0:00–2:30]

Imagine that you are designing a completely new type of computer.

A normal computer uses bits. Each bit is like a light switch: either ON or OFF.

A quantum computer uses qubits. A qubit can exist in a combination of both states before being measured.

Classical bit vs. qubit
Example 1: A spinning coin

Imagine tossing a coin into the air.

Heads represents 0.

Tails represents 1.

The spinning coin represents our analogy for superposition.

Catching the coin represents measurement.

Once you catch it, you obtain a single result.

However, there is an important difference: a spinning coin follows classical physics. A qubit exists in a genuine quantum combination of states, which allows effects that an ordinary coin cannot reproduce.

Example 2: Water waves

Imagine two waves travelling across a swimming pool. When they meet, they can reinforce or cancel each other.

Quantum states can do something similar. This is called quantum interference, and it is one of the reasons superposition is useful in quantum computing.

Try it yourself

The following simulator represents a simplified qubit measurement. Change the probability and measure the qubit several times.

Interactive qubit simulator

Probability of measuring 1

50%
0%
50%
100%

0: 50%

1: 50%

Measurement result
?
Not yet measured
Prepare and measure a qubit
Measurements
0
Zeros
0
Ones
0
Reset experiment
Each measurement uses a freshly prepared qubit. This simulation illustrates measurement probabilities, not the full quantum behaviour of a qubit.

Notice that a 50% probability does not guarantee exactly five zeros and five ones after ten measurements.

Remember: Superposition is a combination of possible quantum states, but measurement produces one definite outcome.

2. Entanglement [2:30–5:00]

Your confusion is entirely reasonable. How can two particles be instantaneously correlated without transmitting information faster than light?

The crucial difference is between correlation and communication.

Example 1: Earth and Mars

Imagine that you are on Earth and your friend is on Mars. Each of you has one qubit from an entangled pair prepared to produce matching results when measured in the same basis.

You measure your qubit and obtain 0. If your friend measures theirs in the same basis, they also obtain 0.

But you cannot decide whether your measurement produces 0 or 1.

Consequently, you cannot encode a message for your friend.

Example 2: Sending a secret message

Suppose you agree on the following communication protocol:

0 means YES.

1 means NO.

You want to send YES to Mars. Unfortunately, measuring your qubit might produce either result. You cannot force the outcome to be 0.

Your friend receives randomness, not your message.

Example 3: Two correlated sequences

Try measuring several entangled pairs in this simplified simulation.

Entanglement experiment

🌍 Earth

?
Your result

🔴 Mars

?
Friend's result
Measurement history (last 12 pairs)

Earth

No measurements yet

Mars

No measurements yet
Measure an entangled pair
Reset experiment
This models matching outcomes in one measurement basis, not all the properties of quantum entanglement.

Both sequences are identical, but neither person controls them. Furthermore, your friend cannot tell from their local measurements whether you have measured your qubits at all.

To verify the correlation, you must eventually compare your results through ordinary communication, which cannot travel faster than light.

This principle is formally known as the no-signalling theorem.

One nuance beyond the podcast: entanglement is more than ordinary shared randomness. Quantum correlations can violate Bell inequalities, something classical local hidden-variable models cannot reproduce.

Remember: Entanglement provides correlations, not a controllable communication channel.

3. Decoherence [5:00–7:30]

You indicated that you understood this topic, so there is no need to go into extensive detail.

Think of decoherence as the environment interfering with a delicate quantum state.

The main takeaway from the transcript is that heat, electromagnetic noise and other environmental interactions can disrupt the quantum properties required for computation.

One clarification beyond the transcript: not all quantum computers need cooling close to absolute zero. This is particularly important for superconducting quantum computers. Other technologies, such as trapped-ion and photonic quantum computers, have different environmental requirements.

Remember: Decoherence reduces our ability to exploit quantum states for computation.

Study summary

Concept

Mental model

Key takeaway

Superposition

Combining waves

Multiple quantum possibilities before measurement

Entanglement

Quantum correlations

Connected outcomes without message transmission

Decoherence

Environmental interference

Loss of useful quantum coherence

Practice session

You did not explicitly request a quiz or rehearsal, but since you found the first two concepts difficult, I suggest a short practice session of four questions, one at a time.

Question 1 of 4 · Superposition

Imagine a qubit prepared with a 70% probability of producing 0 and a 30% probability of producing 1.

Before measuring it, is it simply a classical bit whose value you do not know yet, or is it something fundamentally different?

Explain in your own words.

Submit answer

You can also answer by voice or directly in the chat. I'll give you feedback before moving to the next question.

