# Effects: impact frames, spells and what they leave behind

## Three beats
- **Start** (1 frame): small, bright, sharp.
- **Peak** (1-2 frames): largest and simplest. Nearly a solid shape.
- **Fade** (2-4 frames): thinner, darker, broken into dots. Never end at full size.

Draw effects straight ahead, frame by frame, at 30-60 ms each. Use `create_effect` with burst, ring and dots, then make them your own.

## Impact frames
An impact frame is one drawing held at the moment of contact while the game briefly stops. To build one, on the same frame:
1. the attacker is in the held contact pose;
2. the target turns solid white, or a dark-and-light swap for the heaviest hits;
3. a spark appears **where they touch**, turned to match the strike;
4. the game freezes, then everything moves at once.

Light hits: small spark, short freeze. Finishers: large burst plus a ground ring, longer freeze, shake. Full-screen flashes are for once-a-fight moments only.

## Spells have six stages
Skip one only on purpose:
1. **Gather:** light or particles drawn inward. This is the tell.
2. **Release:** a flash at the hand, and a small push backwards.
3. **Travel:** a looping body with a trail. The trail shows speed and direction.
4. **Impact:** the biggest moment.
5. **After-effect:** what the element leaves. Fire: embers and a scorch mark. Ice: frost and slowed enemies. Lightning: jumping sparks. Poison: bubbles. Heal: rising motes.
6. **Return:** the ground fades back to normal over a second or two.

The after-effect is what makes a spell feel like an element and not just a coloured ball. If it hurts or slows, show its edges clearly.

## Small effects that add life
Dust on a dodge and on quick turns, a landing puff, leaves from struck bushes, a poof and droplets when a mob dies.

## Restraint
- Rank events and give the largest effects to the rarest.
- Vary what is seen often: two or three versions, random quarter turns and flips.
- Keep colours by owner: the player's effects warm or white, enemy danger in another colour kept for danger.
- Draw ground effects (rings, scorch) below characters, sparks above.
- Remove effects when finished, and cap how many exist.
- Respect the shake and flash settings. Keep flashes small and below three a second.

Sources: [animation principles for pixel art](https://www.sprite-ai.art/guides/animation-principles) (effects drawn straight ahead, impact held longer) and [Juice that matters](https://molbv.github.io/blog/2025-06-24-juice-polish.html) (fast-fading particles, never hide hazards). The spell stages and the rest are our own working guidance.
