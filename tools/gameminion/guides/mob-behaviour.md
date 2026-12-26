# Mob behaviour: how simple, mindless enemies should act

A basic mob isn't clever. It is a **moving question** the player learns to answer: "I'm about to lunge; where will you be?" Fun comes from being readable, not from being smart.

## The loop
**Wander -> notice -> approach -> wind up -> strike -> recover -> approach...** plus **hurt** and **dead**.

| State | What it does | What the player should see |
|---|---|---|
| Wander | Drifts, stops, drifts. Stays near home. | It's harmless for now. |
| Notice | A short pause, 0.2-0.4 s | It has seen me. |
| Approach | Heads for the player at below player speed | I can outrun it. |
| Wind up | **Stops. Changes shape.** 0.4-0.7 s | It's about to strike, *that way*. |
| Strike | Fast, committed, brief | I can sidestep it. |
| Recover | Stuck and helpless, 0.5-1 s | My turn! |
| Hurt | Knocked back, flashes, interrupted | My hit mattered. |
| Dead | Bursts, leaves something, gone | I won. |

## Rules that keep it fair
- **Lock the aim during the wind-up**, about 0.1-0.15 s before striking. An attack that tracks to the end can't be dodged.
- **Tell first, always.** Stronger attacks get longer, clearer tells: a pose that changes the outline, plus colour or a sound.
- **Touching isn't attacking.** Mobs that only hurt by contact feel cheap. Damage belongs to the strike.
- **Take turns.** Let only one or two strike at once while the rest hover or circle. Aim for an attack every 2-3 seconds from the group.
- **Don't strike from off-screen.** A mob out of view should walk back in; if it circles out there waiting its turn, it leaves the fight for good. When something solid is in the way, slide along it for about half a second instead of pushing at it.
- **Keep apart.** Mobs push gently away from each other, so they don't merge into one blob.
- **Give up.** Beyond a leash distance, go home and forget. Ignore the player until it is nearly home, or it will notice and give up again in a loop.
- **Start out of step.** Randomise timers a little so a group doesn't move in unison.
- After being hit, the player is briefly safe. A mob shouldn't be locked in place forever either: light mobs can be interrupted, heavy ones only by heavy hits.

## Making kinds of mob
Give each one job, and one difference you can see in its outline:
- **Lunger** (slime, wolf): waits, leaps in a line. Answer: sidestep, punish.
- **Spitter** (plant, archer): keeps its distance, slow shots. Answer: close in, or dodge through.
- **Swarmer** (bat, rat): weak, quick, in groups. Answer: wide swings.
- **Charger** (boar): long wind-up, long rush, dazed at walls. Answer: bait it.
- **Brute** (ogre): slow, huge tell, heavy hit. Answer: patience.

Mixing two kinds asks two questions at once, which is where fights become interesting. Introduce each kind alone first. A recolour may mark a tougher version of the same mob, never a different behaviour.

## Making a run harder
Raise the question, not only the numbers:
1. A new kind, met alone.
2. The same kind among familiar ones.
3. An elite: same body with a visible mark (horns, a crown) and one more trick, such as striking twice or firing three shots.
4. Later, small steps: slightly faster, shorter rests, one more attacker at a time.

Give heavy mobs a rule of their own: light hits don't stop them, a finisher does. Then the player has a reason to finish the combo. If the player gets faster or gains a limit such as mana, revisit every mob's speed and health.

## Building one
- One script with exported numbers and a small state machine; each mob is a scene with its own values and art. Don't write a new script for each until behaviour truly differs.
- Tie damage to strike frames.
- Reuse ready-made art with `import_sheet` if the licence allows it, then add parts so it belongs to your world.

## Starting numbers (player: 85 px/s, 6 health)
Lunger: 3 health, 30 px/s, notices at 90 px, strikes within 48 px, wind-up 0.5 s, recovery 0.8 s. Spitter: 2 health, 24 px/s, keeps 70-110 px away, wind-up 0.6 s, shot 75 px/s. Light sword hit: 1 damage; finisher: 2.

## Test
Stand still: do you get hit fairly? Sidestep late: does it miss? Attack during the wind-up: is it interrupted? Run away: does it give up? Put four together: can you still read them? Fight from the edges and corners of the real map, among obstacles: mobs get lost there, not in an empty test room. Defeat two at the same moment: does the next wave start only once?

Sources: Mike Stout on [telegraphing](https://gamedeveloper.com/design/enemy-attacks-and-telegraphing) (a delay before each attack makes damage fair) and Bart Vossen on [melee enemy design](https://gamedeveloper.com/design/enemy-design-and-enemy-ai-for-melee-combat-systems) (an attack every 2-3 s, not all at once, not from off-screen, clearer tells for stronger attacks). Other numbers are our own starting points.
