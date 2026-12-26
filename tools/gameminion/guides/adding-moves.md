# Adding moves: how to give an existing character a new ability

There is deliberately no "make attack" tool. Any move (attack, dodge roll, jump, cast, block) is built from the same general pieces: poses, timing, a state in the character script, and a test. Use this to reason out the move you need.

## 1. Describe the move before drawing
Answer these in a sentence each:
- What does the player gain, and what does it cost them? A move without a cost replaces every other move.
- What are its phases? **Start-up -> active -> recovery** covers nearly everything.
- Which phase can be interrupted, and by what?
- What must a player be able to read from the silhouette alone?

## 2. Read what already exists
Look at the character with `preview_animation` and open its spec and its script. Reuse part names, proportions, facing logic and existing animations. Add to the character; don't restart it.

## 3. Draw key poses for every view
- Draw only the poses that tell the story. An attack needs wind-up, contact and follow-through. A roll needs a tuck, the turning ball and the rise.
- Add poses to existing parts (`poses`), and new parts as `hidden` so they appear only when a frame asks.
- More room needed? Enlarge `size` and set `origin`; nothing needs redrawing.
- **Each view is a different picture of the same action.** From the side a roll turns like a wheel. From the front you see hair, then back, then boots.
- **Depth:** when facing away, a weapon or smear in front of the character is *behind* them on screen (`underlay`, or a low `z`).
- **Handedness:** in the front view the character's right hand is on the left of the screen. If a weapon changes hands when they turn, draw the left view separately.
- Fast motion needs a smear (`overlay`), because the eye never sees the in-between.

## 4. Set the timing
Start with total length, then divide it.

| Move | Start-up | Active | Recovery |
|---|---|---|---|
| Light attack | 60-100 ms | 50 swing + 120-200 held contact | 100-200 ms |
| Heavy attack | 200-400 ms | 60 + 180-250 | 250-450 ms |
| Dodge roll | 0-50 ms | about half to two thirds of the move | the rest, vulnerable |

Players want short start-ups on their own moves. Enemies need long ones, so that players can react.

A basic attack is a chain of different strikes, not one repeated: see get_guide('attack-combos').

## 5. Write the behaviour
- Give the script a small set of states (move, attack, roll). Each state owns its movement, and one function changes state so clean-up is never missed.
- **Let the animation be the clock** for anything that must match the picture: switch the hitbox on and off by frame.
- Lock the facing direction when the move starts.
- **Buffer input**: remember a press for about 0.1-0.2 s, so one made slightly early still counts. Clear it when used, or it fires twice.
- Choose the key with get_guide('controls').
- **Cancel windows** make moves flow. Letting a roll interrupt an attack's recovery, but not its swing, is a good default.
- An attack should strike each target once per swing. Track who was hit.
- For a roll: move by a set distance, keep walls solid, start invulnerability at once and end it before the recovery. Always clear it on leaving the state.
- Put numbers a designer will tune in exported variables.

## 6. Prove it in the running game
Test every direction, not just one. Check that:
- the right animation plays, the hitbox is live only on its frames, and it points the right way;
- the state returns to normal, including when the move is interrupted or used against a wall;
- a held button, a mashed button and an early press all behave;
- it still reads at game size.

Then judge the feel with get_guide('combat-impact') and get_guide('movement').

Sources: roll figures follow the idea of a short start-up and longer recovery discussed in [how i-frames augment dodge rolls](https://critpoints.net/2017/07/25/how-iframes-augment-dodge-rolls/) (seen in summary: 13 of 25 frames invulnerable). Contact hold comes from [animation principles for pixel art](https://www.sprite-ai.art/guides/animation-principles). The rest is our own working guidance.
