# Story, menus and saving: everything around the action

## Story that fits a small game
- One problem, one place to go, one change of understanding halfway, one ending. That is enough for fifteen minutes.
- Tie the story to what the player does. If they collect embers, the story is about the fire. Rewards and plot should be the same thing where possible.
- Say it in the world first (a dark lantern, a ruined wall), then in as few words as you can. Two or three lines at a time; let the player move between them.
- Give each speaker one want and one way of talking.
- Return to a known place after something changed, and show the change.

## Dialogue
- One button moves on. The first press finishes the line, the next goes forward. Text shows fast enough to be waited for: about 40-60 letters a second.
- Nothing can hurt the player while someone speaks.
- Check the longest line in the real box at the real size.

## Menus, choices and inventory
- Show the name, a picture, and what it does in one line. Say what is in use now, so a swap can be judged.
- Pausing must stop foes, projectiles, timers and tweens. Pause the scene tree and let only the menu keep running.
- **The button that closes a menu must not act in the game.** The same press may still be read as "just pressed" when play resumes. Wait two or three physics frames, or until the button is released, before the game reads input again. The same goes for the press that opened it.
- Don't accept a choice in the first 0.3 s: the player may still be hitting the attack button.
- Try opening it at bad moments: mid-attack, during a banner, on defeat.
- Everything must work with keyboard alone and gamepad alone.
- Textures loaded inside `_draw()` are freed before they show, and appear as white squares. Load them once and keep them.

## Saving
- Save at moments that are safe to return to, such as arriving somewhere, and tell the player.
- Save what the player *chose and reached*, not the state of every foe.
- Write names, not numbers that depend on list order, so later additions don't break old saves. Handle a missing or damaged file by starting afresh.
- "Continue" only appears when there is something to continue. "New game" asks before replacing it. Test: save, quit, continue.

## Several places
- Keep what lasts (health, spells, story progress) in one place outside the scenes, with one function that resets it.
- Moving on: fade, change, place the player, save. Turn off input meanwhile.
- After a defeat, restart the current place and keep what was earned.

Several of these points come from a playtest in which an agent built a complete game with these tools and met the problems itself. The rest is our own working advice.
