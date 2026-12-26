# Combat impact: making hits feel strong

A hit feels heavy when several small signals land on the **same frame**: the held contact pose, a brief freeze, a flash, a spark, a sound, and the target moving away.

## Order
Wind-up (promise) -> swing (fast) -> **contact (everything happens here)** -> recovery (cost).

## Ingredients
| Signal | Starting value | Notes |
|---|---|---|
| Hit-stop | 40-60 ms light, 80-120 ms heavy | Sources disagree on the range. Too long feels like lag. |
| Shake | small, up to about 0.12-0.2 s | Decay quickly. Square the strength so light hits stay subtle. |
| Flash | 1-3 frames, on the target only | `recolor` can draw it, or use a shader. |
| Knockback | away from the attacker, slowing fast | Scale by strength and target weight. |
| Spark | 3-5 frames at the contact point | Vary its shape and rotation. |
| Sound | on the contact frame | See the audio guide when available. |

## Choose; don't stack everything
Decide the hit's importance first: a light jab may need only a flash, a spark and a sound. Save long freezes and strong shake for heavy hits and finishers, or nothing will feel special. A miss should feel different from a hit.

## Godot notes
- Freezing with `Engine.time_scale` also slows timers. Create the timer that ends the freeze so that it ignores time scale.
- Overlapping freezes can restore speed too early or never. Keep one owner that tracks the latest end time, and restore on scene change.
- Pausing only attacker and target is gentler than freezing the world.
- Shake the camera's offset, not its position.

## Fairness and comfort
- Never let effects hide an enemy's wind-up.
- Offer settings to reduce shake and flashing. Keep flashes small and under three a second.

Sources: [Godot shake and hit-stop](https://dev.to/saltmire/godot-4-screen-shake-and-hit-stop-in-one-script-11eh) (60-120 ms, squared shake, real-time timer), [Juice that matters](https://molbv.github.io/blog/2025-06-24-juice-polish.html) (40-60 ms, shake up to 120 ms, never obscure hazards), [Xbox guideline 117](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/117) (option to turn shake off; seen in summary). Other values are our own.
