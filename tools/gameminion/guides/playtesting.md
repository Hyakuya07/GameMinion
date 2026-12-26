# Playtesting: judging a game by playing it

Tests prove that rules work. Playing shows whether they make a good game. Do both.

## Play with your own hands
`play_start` freezes the game between commands, so you can think as long as you like. That also makes you far better than a person. Play honestly:
- Decide from what is on **screen**, not from the state data. If you needed the data to understand something, so will the player, and they don't have it.
- Allow for reaction time: after a surprise, let 0.25-0.3 s pass before responding.
- Play badly too: stand still, mash buttons, walk into walls, ignore the instructions.

Use `looks` to see an attack frame by frame, `watch` to see a value change, and `until` to jump to the interesting moment.

## Questions worth asking
| Ask | Look at |
|---|---|
| Do I know what to do now? | A picture of the first seconds, with fresh eyes |
| Could I have avoided that? | `feel_report`: warning before damage |
| Did my action feel like it did something? | `feel_report`: feedback per hit |
| Was I choosing, or just waiting? | The longest quiet stretch; how often one option is always best |
| Do I want one more go? | What the player has gained since the last defeat |

## Reading `feel_report`
- **Warning before damage** runs from the start of a foe's move to the hit. Under about 0.25 s nobody can react. For ordinary mobs 0.4-0.6 s is comfortable; bosses, 0.5-0.8 s.
- It is measured from animations: a foe that leaves a looping animation has begun a move. For projectiles and hazards, judge by looking.
- **Feedback** should grow with the weight of the hit. The same numbers everywhere mean nothing stands out.
- A quiet stretch is good after a boss and bad in the middle of a fight.

Tell the tools how your game is named in `design/playtest.json` if the defaults don't fit: `{"foes": "mobs", "health": "health", "bot": "res://tests/playtest_bot.gd"}`. The player must be in the group `player`.

## Writing a test
`run_tests` starts each `tests/test_*.gd` as the program itself, before autoloads exist. A test that names a class using an autoload then fails with "Identifier not found". Keep the test file small and load the real steps once the game is up:
```gdscript
# tests/test_shop.gd
extends SceneTree
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var steps = load("res://tests/shop_steps.gd").new()  # This one may name any class.
	quit(1 if await steps.run(self) > 0 else 0)
```

## Text the tools can't see
Labels, buttons and rich text are reported by `play_step`. Text painted with `draw_string` is not, unless its node has `func screen_text() -> String`.

## Writing a bot
A bot plays badly but tirelessly. It needs three functions:
```gdscript
extends RefCounted

## Which part of the game this is. Results are grouped by it.
func stage(tree: SceneTree) -> String:
	return "wave %d" % tree.current_scene.wave

## "" while playing, then "won", "lost" or another word that says how the run ended.
func outcome(tree: SceneTree) -> String:
	return "lost" if tree.get_first_node_in_group("player").health <= 0 else ""

## Called every frame. Returns the buttons to hold and to tap.
func act(tree: SceneTree) -> Dictionary:
	return {"hold": ["move_right"], "tap": ["attack"]}
```
- Give it human limits: miss some tells on purpose, wait before reacting.
- It must handle everything that stops play: menus, choices, dialogue, game over. A bot stuck in a menu looks like a hard level.
- **Update it whenever the game changes.** When a result surprises you, `play_start` with that seed and `setup`, then `play_step` with `bot: true` and look.
- Different bots, or a random choice between options, show whether one build is far stronger than the others.

## Changing something
1. Run `play_bots` with a label, such as `before`.
2. Change **one** thing.
3. Run again with `compare_to="before"`, the same setup and the same number of runs (8 or more).
4. Believe large differences. Small ones are luck.

A bot's numbers only compare with the same bot's. Never report them as how hard the game is for people, and ask a person to play before calling it done.

Sources: the reaction-time figure is the usual rule of thumb of about 250 ms for a simple visual reaction; the rest is our own working guidance.
