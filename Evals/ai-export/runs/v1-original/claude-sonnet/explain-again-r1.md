## Plan

- **Superposition:** explain it again in plain, twelve-year-old language, with new examples.
- **Entanglement:** explain why it can't send messages faster than light, with more examples.
- **Decoherence:** you said it made sense, so I'll just give a one-line check.

You didn't ask for a quiz, a rehearsal or a reminder, so there is no "To review" list and no practice round at the end.

## Superposition

**The big idea:** a normal bit is like a light switch, either off (0) or on (1). A qubit, until you look at it, is more like a *recipe for a coin flip* than a coin that has already landed.

**Example 1: the spinning coin.** Spin a coin on a table. While it spins, it isn't really heads or tails. It's in between. When you slap your hand on it, it becomes heads or tails, and the spinning is over. A qubit is similar. While nobody measures it, it's "spinning" between 0 and 1. Measuring is the slap, and you get one plain answer.

**Example 2: a weighted spinner.** Picture a board-game spinner where 0 takes up a big slice and 1 a small slice. The qubit's "amplitudes" are numbers that set how big each slice is. Square each amplitude and you get the chance of that result. For example, amplitudes of 0.6 and 0.8 give 0.6 × 0.6 = 0.36 (36%) for 0, and 0.8 × 0.8 = 0.64 (64%) for 1. Together that's 100%.

**Example 3: a video game save that gets deleted.** Imagine a game character who is "a bit at the left door and a bit at the right door" until you check. The moment you check, the game picks one door and forgets the other. That is "the superposition is gone": you can't go back and see the in-between state.

**One warning (my addition, not from the episode):** the spinning coin is only a picture. A spinning coin is secretly heads or tails the whole time and you just can't see it. A qubit really isn't either one until it's measured. But for a first pass, "spinning coin, then slap" is a good way to remember it.

**In one sentence:** a qubit holds a mix of 0 and 1 described by two numbers. Measuring it forces a single answer, with chances set by those numbers squared.

## Entanglement

**Your question:** if measuring one qubit instantly tells me what the other one will show, even far away, why isn't that faster-than-light messaging?

**Short answer:** because you can't *choose* what you get, and the other person can't tell anything happened.

**How it works:**
- Each person's own results look like pure random noise: 0, 1, 1, 0, 0, 1...
- You only see the connection when the two of you compare notes. And comparing notes means sending a normal message (phone, email), which is slower than light.
- So no information crosses the gap. The link shows up only afterwards, when you put both lists side by side.

**Example 1: two coins that always match.** Say you and a friend each get a coin that always lands the same as the other's, but each coin on its own is a fair 50/50 flip. You flip yours in London, and it's heads. You now *know* your friend's is heads. But you couldn't make it heads, and your friend just sees a normal random coin. They have no idea you flipped anything. Only when you phone each other do you notice the match.

**Example 2: trying to send "YES".** You want to send your friend the message "YES". With entanglement you can't force your qubit to give 1, because the result is random. So you can't push the answer you want into their result. A message needs you to control what the other side sees, and you don't.

**Example 3: two secret random-number books.** Imagine you each have a notebook of random-looking numbers, and the two notebooks turn out to be perfectly matched (or perfectly opposite). Reading yours tells you nothing a stranger could use, and tells your friend nothing, until you compare. The match is real, but you can only check it with a normal message.

**Caveat (my addition, not from the episode):** the "matching gloves in two boxes" picture is tempting, but it's not quite right. With gloves, the answer was fixed from the start. Experiments show that entangled qubits behave in a way that no pre-set answers can explain. The "no faster-than-light message" rule still holds, though.

## Decoherence

Good, glad that one clicked. In one line: a qubit is so delicate that heat, stray fields or vibration "peek" at it, which ruins its superposition. That's why quantum computers are cooled close to absolute zero and use error correction.
