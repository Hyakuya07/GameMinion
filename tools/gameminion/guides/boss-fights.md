# Boss fights: a lesson, then a test

A boss is not a mob with more health. It asks the player to use everything learned so far, against something that looks impossible and turns out to be fair.

## Shape of the fight
1. **Build-up.** A checkpoint and full health just before. Losing should cost the boss fight, not the last ten minutes.
2. **Introduction,** about 2 s: name, silhouette, health bar filling. Nobody can be hurt yet, on either side.
3. **First phase.** Shows each attack alone, slowly enough to learn.
4. **The turn,** at about half health: a roar, a pause, a visible change.
5. **Second phase.** The *same* attacks, combined, faster or doubled, plus at most one new one. Raising only health and damage is not a phase.
6. **The end.** Time stops for a moment, the boss comes apart, its helpers vanish, and the player gets a breath.

## Attacks
Give it three or four, each with a different answer:
- **Leap:** a shadow on the ground shows the landing. Answer: walk away, come back.
- **Fan of shots:** answer: stand in a gap, or roll through. A second volley can fill the first one's gaps.
- **Ground slam:** a ring spreads out. Only its edge hurts. Answer: roll through it towards the boss.
- **Falling rocks:** marks first, rocks later. Answer: keep moving.
- **Helpers:** weak and few, to break up the rhythm.

**Tells:** 0.5-0.8 s, longer than a mob's because the hit is bigger, and each with its own outline. Follow the player until the last moment, then commit. A glowing core or change of colour helps, but the pose must be enough.

**Order:** repeat a fixed pattern. Patterns can be learned; dice can't. Vary where things land, not what comes next.

**Openings:** after its biggest attack the boss is spent, for about 1 s, and looks it: lights out, slumped, dizzy. That is where the player's damage comes from, so without it the fight is only waiting.

## Rules
- **Light hits don't make it flinch.** Otherwise the player can lock it in place. Show the hit with a flash and the bar.
- **Touching it doesn't hurt.** Attacks do.
- **What is seen is what hurts.** Drive a ring's drawing from its real radius, and keep dangerous edges bright until they are gone.
- **Never hide the player.** Large sprites cover them: land slightly behind the player, and turn see-through when they stand behind.
- **Keep it in the arena.** Clamp its position, and let it ignore small obstacles, or it will jam on a rock.
- Boss attacks have their own colours and never look like the player's.

## Numbers to start from (player: about 3 damage a second when free to strike, 6 health)
First boss 40 health, final boss 85: roughly 30 s and 60 s for someone who knows the fight. Hits cost 1; the most obvious attack may cost 2.

## Building one
- Extend the mob script. A boss is a list of attack names for each phase, and one short coroutine for each attack: tell, act, recover.
- After every wait, check whether the boss has died.
- Wait on the boss's own signals, not on scene timers, so that removing it mid-attack is safe.
- Draw the body in separate parts (head, core, fists, crown). A few poses of each make many attacks.

## Test
Stand still: is every hit announced? Can each attack be dodged by walking or one roll? Remove the boss during an attack: any errors? Defeat it during its introduction and during its turn. Then run a simple bot through the whole game several times: if it falls to ordinary waves but never to the final boss, the boss is too soft.

Sources: Mike Stout on [boss structure](https://www.gamedeveloper.com/design/boss-battle-design-and-structure) (build-up, introduction, an easier phase that teaches, escalation; a boss needs defences against being locked in place) and [Boss phases](https://molbv.github.io/blog/2025-07-08-boss-phases.html) (every attack advertises itself; phases grow in density or speed, not randomness; after a failure the player should know why). Numbers are our own starting points.
