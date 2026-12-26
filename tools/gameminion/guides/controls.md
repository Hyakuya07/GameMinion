# Controls: comfortable on a laptop

Assume a flat keyboard, no mouse, and a trackpad that is useless in a fight. If it plays well there, it plays well anywhere.

## Recommended default for a top-down action RPG
Two complete layouts, both active at once, so nobody needs a menu to start playing:

| Action | Main (two hands apart) | Alternative (arrow keys) | Gamepad |
|---|---|---|---|
| Move | W A S D | Arrow keys | Left stick, D-pad |
| Attack | **J** | **X** | X / Square |
| Dodge | **Space** | **C** | B / Circle |
| Spell | **K** | **Z** | Y / Triangle |
| Interact | E | V | A / Cross |
| Pause | Escape | Escape | Start |

**Why this works**
- The attack is pressed most, so it sits under the strongest finger at rest: right index on J.
- The dodge is urgent, so it gets the thumb. The thumb never has to leave Space, and it can press while the index finger is attacking.
- The spell is one finger over, so no hand moves in a fight.
- The hands are apart, which avoids the cramp of putting everything on one side.

## Rules when choosing keys
- **Most-used action, best finger.** Rank actions by presses per minute, and by urgency.
- **No action should need a finger that is busy moving.** With WASD, avoid Q, E, R and F for anything used in a fight.
- **Avoid Ctrl, Alt, Fn and the Windows key.** Laptops move them around, and they trigger system shortcuts. Tapping **Shift** five times opens the Sticky Keys prompt in Windows.
- **Don't need more than three keys at once.** Many laptop keyboards drop some combinations of three or more; Up + Left + Space is a well-known offender. That is why the arrow layout dodges with C, not only Space.
- **Never require the trackpad.** Click and drag are too slow, and palms press it by accident.
- **Bind by position, not letter** (physical key codes), so the layout holds on AZERTY and QWERTZ keyboards.

## Make the game forgive the keyboard
A keyboard gives only eight directions and no pressure. Help in code:
- **Buffer** presses for about 0.15 s, and through the whole of an attack for the next strike.
- **Aim assist:** when an attack starts, turn towards a near enemy that is roughly ahead. If the player is holding a direction, respect it.
- **Hold to repeat** basic attacks.
- **Last key wins** when opposite directions are held.
- **Movement speed:** crossing the screen should take about 3-4 seconds. Slower feels like the controls are broken, whatever the keys.
- **Limits need a voice.** If a spell is limited by mana, choose a cost that divides the bar evenly, start recharging after a short pause, and answer a refused press at once: see get_guide('game-messages').
- Show the keys on screen at the start, and offer remapping before release.

## Test
Play a whole fight with each layout on a real laptop. Hold two directions and press every action. If your hand moves or you look down, change the layout.

Sources: a [Silksong controls guide](https://hone.gg/blog/best-keyboard-controls-for-hollow-knight-silksong/) lists the split WASD + J/Space/L layout and an arrows layout, but contradicts itself on whether split layouts suit laptops. That is why both are offered here. The finger, key-drop and speed advice is our own working guidance; keyboards differ, so test.
