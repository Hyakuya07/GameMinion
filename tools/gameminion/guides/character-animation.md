# Character animation: views, poses and timing

## Views first
Movement needs a view for each direction faced: down, up and a side (mirrored for the other). Draw all views before animating so proportions agree. Heads, belts and feet should sit on the same rows in each view.

Draw a separate left view when mirroring would be wrong: a sword hand, a sash, a scar.

## Which animations?
Decide from the character's role.
- Everyone who moves: idle, walk.
- Fighters: also attack, hurt, defeat. Bosses need clear wind-ups.
- Shopkeepers and bystanders: idle, plus perhaps one gesture that shows personality.

## Method
1. Draw the key poses, the ones that tell the story. Check them alone.
2. Add in-betweens only where the motion is unclear.
3. Use the onion view to check arcs, then the sheet for consistency.
4. Fix timing last. Timing is the strongest tool in pixel art, where one pixel is the smallest move.

Work this way for bodies. Effects are often better drawn straight ahead, frame by frame.

## Starting values (ms per frame)
| Action | Frames | Timing |
|---|---|---|
| Idle | 2-4 | 300-500, with a 1 px shift |
| Walk | 4-8 | contact about 120, passing about 100 |
| Attack | 4-5 | wind-up 80, swing 50, **impact held 120-200**, follow-through 100, recovery 120 |
| Hurt | 2 | a sharp recoil of about 80, then a slower return |
| Defeat | 3+ | slow down towards the last frame, and hold it |

Even timing is the most common reason an animation feels lifeless.

## Walk
- Order: contact, passing, contact on the other leg, passing. Eight frames is smoothest, six is a good compromise, four keeps only the key poses.
- The body is lowest on contact and highest when the legs pass: 1 px is enough at this size.
- Opposite arm and leg move together.
- **Side view:** the legs scissor along x. Lifting them only along y looks like marching on the spot, so give the side view its own frames, and usually its own leg poses.
- **Front and back:** the forward foot is lower and the lifted foot is higher and shorter. A small sway helps.
- The planted foot shouldn't slide. Match walk speed to stride: pixels moved per second = stride length x steps per second.

## Attack
- Anticipation: move the opposite way first, even for one frame. It also lets players read enemy attacks.
- Make the swing fast, with a smear or arc drawn in the frame.
- Hold the impact. That is when the sound, flash and hit-stop belong.
- Follow-through: hair, cape and weapon arrive a frame late.
- Note the impact frame number: gameplay should deal damage on it.

## Common mistakes
Feet at different heights between frames; the head changing shape; limbs shorter in one view; the weapon swapping hands when turning; everything moving at once.

Sources: [animation principles for pixel art](https://www.sprite-ai.art/guides/animation-principles) (timings, anticipation, follow-through) and [Slynyrd's walk cycle](https://www.slynyrd.com/blog/2024/5/24/pixelblog-50-human-walk-cycle) (frame counts, contact/pass order, arm and leg opposition). Side and front view advice, hurt and defeat values are our own starting points.
