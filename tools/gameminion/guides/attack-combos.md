# Attack chains: never the same swing twice in a row

Repeating one swing looks robotic and gives the player nothing to read or learn. A basic attack should be a short **chain of different strikes**, each flowing out of the last. You choose the strikes; this explains how to make them work.

## Designing the chain
Three strikes is a good default: **light, light, heavy**. Two suits quick weapons, four or more suits flashy ones.

Make each strike differ in at least two of these, not just in speed:
- **Path:** down-slash, rising backhand, thrust, spin, overhead slam.
- **Body:** which way the shoulders turn, how far the character steps.
- **Shape of the smear:** wide arc, opposite arc, straight line, full ring.
- **Purpose:** quick, wide, long reach, big push.

**Flow:** start each strike where the last one ended. If the first ends low on the left, the second rises from the low left. This makes a chain look like one motion, and saves a wind-up.

**The finisher** has a longer wind-up, a bigger step, a longer held contact, more push and a longer recovery. It is the reward for committing, and the moment of risk.

Different weapons and characters need different chains. A hammer shouldn't move like a dagger.

## Timing
| | Wind-up | Swing | Contact | Follow + rest |
|---|---|---|---|---|
| 1 light | 60-80 ms | 40-50 | 90-120 | 140-180 |
| 2 light | 40-60 | 40-50 | 90-120 | 140-180 |
| 3 heavy | 120-180 | 40-50 | 160-220 | 220-320 |

## Making the chain feel good
- **Queue one press.** A press at any time during a strike should play the next one. Never require a precise rhythm for basic attacks.
- **Continue from the follow-through**, not after the full recovery. That is what makes it flow.
- **Allow a grace period** of about 0.3-0.4 s after a strike before the chain resets to the first.
- **Let the player turn** between strikes, but not during one.
- **Holding the button** may continue the chain. It saves fingers, especially on laptops.
- A dodge can break out during recovery, and resets the chain.
- Reset the "already hit" list for every strike.

## Drawing it
Name animations `attack1`, `attack2`, `attack3`. Reuse the arm and weapon parts with new poses. Check with `preview_animation` that the silhouettes of the contact frames differ at a glance, in every view.

## Test
Tap slowly, tap fast, hold, stop midway, turn midway, dodge midway. Confirm the order 1, 2, 3, 1 and that a pause returns to 1.

Sources: [combo notes by Natalie Agus](https://natalieagus.github.io/50033/resources/general/combo) (each step has its own window, early presses are buffered; its example window is 0.45-0.8 s of a 1 s clip). Three-strike light-light-heavy chains are a common convention. Timings are our own starting points.
