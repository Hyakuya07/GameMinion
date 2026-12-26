# Game messages: how the game should speak to the player

A message is an interruption. Spend as little attention as the news deserves, and say it when the player can afford to look.

## Choose the strength first
| Strength | For | Stops play? | Where | How long |
|---|---|---|---|---|
| **HUD change** | health, mana, counters | never | a fixed corner | always there |
| **Toast** | "Not enough mana", "Saved" | no | low, off centre of the action | about 1 s |
| **Banner** | "Wave 7", "Checkpoint" | no | upper third, across the screen | 1-1.5 s |
| **Introduction** | a boss's name | holds the enemy, not the player | dark bars and a large name | about 2 s |
| **Ending** | GAME OVER, GAME CLEARED | yes | centre, world darkened | until a button is pressed |

If everything is a banner, nothing is. Most events need only the HUD, a sound or an animation.

## Rules
- **Never cover the player or an enemy that is about to strike.** Look at a screenshot from the middle of a fight to check.
- **Few words.** Two to four for a banner. Put the detail in a smaller second line.
- **Move in fast, stand still, leave fast.** Text can only be read while it is still: about 0.2 s in, the hold, 0.2 s out.
- **One at a time.** A new banner replaces the old one, and a repeated toast restarts instead of stacking.
- **Answer refused buttons.** If a spell fails, shake the mana bar and say why. Silence feels like a broken key.
- **Anything a player must know stays until dismissed,** or can be seen again. Some people read slowly or were busy surviving.
- **Not by colour alone.** Red means danger only together with a word, shape or sound.

## Lettering
- Make fonts with `create_font`: draw one small font, then derive title lettering with `from_font` and a `style`. The engine's smooth default font looks foreign over pixel art.
- Outline every letter that sits on the world. Use a font at exactly the size the export reports.
- Give moods their own lettering: cool white for news, hot red for defeat, gold for victory.
- Size: at 320x180, a 7-pixel capital fills 42 pixels of a 1080p screen, which is comfortable. Don't go smaller.
- To animate a title, give each letter its own label. Move in whole pixels.

## GAME OVER
Defeat should land hard, then get out of the way:
1. Let the character's fall play out.
2. Darken the world towards red in about 0.3 s, so attention has one place to go.
3. Slam the letters down one at a time, 0.07 s apart, each with a small shake.
4. One flash and one big shake as the last one lands. Then stillness.
5. One line on how far they got, then the retry button and **where they will restart**.

Ignore buttons for the first 0.9 s, because the player is still mashing attack; after that accept the press at once, even if the prompt isn't showing yet. The press that retries must not also swing the sword. Return to a recent checkpoint, and always put one at a boss.

## GAME CLEARED
The opposite in every way: gold, rising, bouncing, and it keeps moving. Pause for a beat after the last enemy falls, so the victory belongs to the player before the screen takes over. Letters spring up in turn and sway, confetti falls. Show what they did (time, defeats) and offer another go.

## Bars
- Mark the meaning on the bar: divide mana into one segment for each cast, a boss's health at the point where it changes.
- Let lost boss health linger in another colour for about 0.3 s, so each hit's worth can be seen.
- Fill a new bar from empty as part of the entrance.

## Building it in Godot
- One scene on its own CanvasLayer, above the HUD, with one method for each strength. Game code says *what* happened and never moves labels itself.
- Shake that layer's `offset` for impact; shaking the camera doesn't move the interface.
- Godot AI's `build_layout` accepts font and texture paths but may silently drop them. Set those with `node_set_property` afterwards, then take a screenshot.

## Test
Trigger a banner in the middle of a fight. Mash attack while dying: do you skip the screen, or swing on return? Can someone else read each message aloud before it leaves?

Sources: [IGDA accessibility group](https://igda-gasig.org/?p=1413) (don't limit reading time where you can avoid it; let players change or review timed messages) and [Xbox guideline 101](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/101) (at least 26 px text at 1080p on a console, 18 px on PC). The timings and sequences are our own, from building and watching these screens.
