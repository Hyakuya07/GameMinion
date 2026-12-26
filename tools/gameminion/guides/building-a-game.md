# Building a game: from a prompt to something worth playing

## 1. Decide before building
Write a one-page design in `game/design/` first. It keeps a long build consistent.
- **The fantasy** in one sentence: who the player is and what they get to feel.
- **The core loop**: what they do every 30 seconds, every 5 minutes, and across the whole game. Each loop should feed the next one.
- **The ending**: what finishing looks like. A small game with an ending beats a large one without.
- **What it is not.** List what you are leaving out.

Everything added later should make the core loop deeper or give it a reason. If it does neither, leave it out.

## 2. Learn what is already there
Read the scripts, look at `get_style` and play the game with `play_start` before changing it. Extend systems that work. Run `run_tests` first, so you know what was already broken.

## 3. Build thin slices
A slice is one complete piece a player could notice: one upgrade that can be earned, seen, chosen and felt. Not "all the data classes".

For each slice:
1. Make it work with the simplest version of every part: code, art, text.
2. `check_project`. Fix every error and warning before going on.
3. **Play it** with `play_start` and `play_step`. Look at the pictures as a player would.
4. Write a test for the rule it adds. Then `run_tests`.
5. Improve what looked or felt wrong. Then commit, if the project uses version control.

Build the riskiest slice first. Leave polish that depends on other parts for later.

## 4. Keep it easy to change
- Content is data: one entry or resource per item, spell, line of dialogue or wave. Adding the tenth should need no new code.
- State that outlives a scene lives in one place, and has one function that resets it.
- Screens that stop the game must also stop its timers, and must swallow the button that closed them.
- Keep numbers in one visible spot, so that balancing is editing a table.

## 5. Finish
Play from the first screen to the ending without shortcuts. Then check the parts people forget:
- losing, retrying and starting again (does everything reset?);
- opening every menu at an awkward moment: during an attack, a banner, a defeat;
- the first minute for someone who has read nothing;
- text that is too long for its box, at the real screen size;
- keyboard and gamepad both reach everything.

Say honestly what you checked, what you did not, and what is still rough.

This guide is our own working advice, not taken from a published source.
