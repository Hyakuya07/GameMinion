# Plain requests: turning "make it more exciting" into work

The person may never have made a game. They know what they want to feel, not what it is called. Translating is your job, never theirs.

## From words to work
Read the matching guides, do the work, then prove it with the tools on the right.

| They say something like | They probably mean | Guides | Prove it with |
|---|---|---|---|
| "Make me a game about..." | A small complete game, start to finish | building-a-game, art-direction | play it through from the first screen; `play_bots` |
| "Hitting things feels weak" | Freeze, shake, push, sparks | combat-impact, effects | `play_step` with `looks`; `feel_report` feedback per hit |
| "The attacks are boring" | Different strikes in a chain | attack-combos, character-animation | `preview_animation`; pictures of each strike |
| "It's too hard", "it's unfair" | Too little warning, or a spike | balance, mob-behaviour | `feel_report` warnings; `play_bots` before and after |
| "It's too easy", "it gets boring" | More pressure or more to decide | balance, boss-fights | `play_bots` before and after |
| "The controls feel bad" | Slow response, awkward keys | controls, movement | `play_step` with `watch` on position and animation |
| "Add a dragon", "add a robot" | Art, behaviour and a fair fight | character-animation, mob-behaviour, boss-fights | `preview_animation`; fight it; `feel_report` |
| "Give them a new power" | Art, code, cost and a test | adding-moves, effects | every direction in `play_step`; `run_tests` |
| "It looks empty", "it all looks the same" | Variations, landmarks, quiet areas | world-building, art-direction | `preview_family`, `preview_map`; a picture in the game |
| "I didn't know what to do" | Clearer messages and first minute | game-messages, building-a-game | `play_start`, and pictures of the first 30 seconds |
| "Add a story", "let me choose upgrades" | Purpose, choices, menus | story-and-menus, balance | `play_start`; open every menu mid-fight; `run_tests` |
| "Something is broken" | Make it happen again first | playtesting | `play_start` with a `setup`; then a test that would have caught it |
| "I want to send it to a friend" | A file they can open | | `export_game`; start the result |

If nothing fits, ask what the player should *feel* or *be able to do* afterwards, and work back from that.

## Asking
- Decide the small things yourself, and mention the ones that matter. Most requests need no questions.
- Ask only when the answers would lead to clearly different games. One or two questions, in everyday words, with choices: "Scary, or funny?" and not "Which state machine?"
- Never ask about code, file names, sizes, frame counts or engine settings.
- A request too big for one go still gets a first playable piece today, and a short list of what comes next.
- Do what was asked. Offer extra ideas afterwards; don't slip them in.

## Checking
A change is not done because the code was written. Before saying it works:
1. `check_project` finds no errors.
2. You used the new thing in the running game with `play_start`, and looked at the picture.
3. `run_tests` still passes, with a test for the new rule.
4. If it touches a fight: `feel_report`, or `play_bots` before and after.

If you skipped one, say so.

## Reporting back
- Start with what they can now do or see, and how to try it: "Hold J to charge. Start the game and try it on the first slime."
- Show a picture when it changed how something looks.
- Everyday words. "The bat now gives you half a second to dodge", not "windup is 0.5 s".
- Say what you could not judge. Tools measure warning times; only a person can say whether it is fun.
- End with one question or suggestion at most.

This is our own working advice, not taken from a published source.
