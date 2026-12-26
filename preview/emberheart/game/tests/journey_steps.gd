extends Node
## The steps of test_journey.gd. Kept apart, because a script that names game classes can only load once the autoloads exist.

var failures := 0
var checks := 0
var run: Node

@onready var tree := get_tree()


func _ready() -> void:
	seed(5)
	tree.create_timer(900.0).timeout.connect(func() -> void:
		printerr("FAIL: test did not finish")
		tree.quit(1))
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", what)


func until(condition: Callable, limit := 900) -> bool:
	for i in limit:
		if condition.call():
			return true
		await tree.physics_frame
	return false


func ticks(count: int) -> void:
	for i in count:
		await tree.physics_frame


func press(action: String) -> void:
	Input.action_press(action)
	await ticks(3)
	Input.action_release(action)
	await ticks(3)


func journey() -> Journey:
	return tree.current_scene as Journey


func mobs() -> Array:
	return tree.get_nodes_in_group("mobs")


## Presses through any screens until play goes on.
func through_screens() -> void:
	await ticks(5)
	for i in 80:
		var screens := journey().screens
		if screens.satchel.visible:
			await ticks(20)
			await press("satchel")
		elif screens.dialogue.visible or screens.choice.visible:
			await ticks(30)
			await press("attack")
		elif not journey()._busy:
			return
		await ticks(4)


func _run() -> void:
	run = tree.root.get_node("Run")
	_check_content()
	tree.change_scene_to_file("res://scenes/title.tscn")
	await ticks(40)
	check(not run.has_save(), "a new player has no save")
	await press("attack")
	check(await until(func() -> bool: return journey() != null), "NEW GAME should start the journey")
	check(await until(func() -> bool: return journey().screens.dialogue.visible), "the story should open with a talk")
	await through_screens()
	check(await until(func() -> bool: return journey().step == Journey.Step.OPEN), "the way out of the village should open")
	check(run.has_save(), "arriving should save")
	await _pip()
	await _menus()
	for index in range(1, Library.PLACES.size() - 1):
		await _walk_out(index)
		if not Library.PLACES[index].has("fights"):
			check(await until(func() -> bool: return journey().screens.dialogue.visible), "Maren should speak halfway")
			await through_screens()
			check(await until(func() -> bool: return journey().step == Journey.Step.OPEN), "the second village should open")
			check(run.slot_count == 3, "the third spell slot should open halfway")
			continue
		if index == 3:
			await _defeat(index)
		await _clear_place(index)
	check(await until(func() -> bool: return run.place == Library.last_place(), 1500), "freeing Bram should lead home")
	check(await until(func() -> bool: return journey().screens.dialogue.visible, 1500), "the ending should speak")
	await through_screens_ending()
	check(await until(func() -> bool: return journey().messages._waiting, 1500), "the game should say it is cleared")
	check(not run.has_save(), "a finished journey should leave no save")
	await ticks(130)
	await press("attack")
	check(await until(func() -> bool: return tree.current_scene and tree.current_scene.name == "Title"), "the ending should return to the title")
	print("%d checks, %d failures" % [checks, failures])
	tree.paused = false
	Engine.time_scale = 1.0
	tree.quit(1 if failures else 0)


func through_screens_ending() -> void:
	for i in 60:
		if not journey().screens.dialogue.visible:
			return
		await ticks(12)
		await press("attack")


func _walk_out(index: int) -> void:
	var here := journey()
	here.player.position = Vector2(400, 184)
	Input.action_press("move_right")
	check(await until(func() -> bool: return run.place == index, 300), "walking east should lead to place %d, still at %d" % [index, run.place])
	Input.action_release("move_right")
	check(here.player.health == here.player.max_health, "arriving should heal")


func _clear_place(index: int) -> void:
	var place: Dictionary = Library.PLACES[index]
	var here := journey()
	for fight in place.fights.size():
		var letters: String = place.fights[fight]
		await until(func() -> bool:
			if here.screens.dialogue.visible: return true
			return here.step == Journey.Step.FIGHT and here.fight == fight and mobs().size() == letters.length())
		await through_screens()
		check(await until(func() -> bool: return here.step == Journey.Step.FIGHT and here.fight == fight and mobs().size() == letters.length()), "place %d fight %d should bring %s, has %d" % [index, fight, letters, mobs().size()])
		here.player._safe_left = 9999.0
		if here.is_boss_place():
			check(here.hud.boss.visible, "a boss shows its health")
			check(await until(func() -> bool: return mobs()[0].hurtbox.monitorable, 400), "the boss should start")
		var inside := Rect2(20, 20, 408, 270)
		for mob: Mob in mobs():
			check(inside.has_point(mob.position), "%s should appear inside" % mob.name)
			var space := here.get_world_2d().direct_space_state
			var query := PhysicsPointQueryParameters2D.new()
			query.position = mob.position + Vector2(0, -4)
			query.collision_mask = 1
			check(mob is Boss or space.intersect_point(query).is_empty(), "place %d: %s is stuck in scenery at %s" % [index, mob.name, mob.position])
		for mob in mobs():
			mob._on_hurt(Hit.new(999, Vector2.RIGHT, 100.0, true))
	if place.prize == "end":
		await until(func() -> bool: return here.screens.dialogue.visible)
		await through_screens_ending()
		return
	check(await until(func() -> bool: return here._things.any(func(t: Dictionary) -> bool: return t.verb == "")), "place %d should leave an ember" % index)
	var had: int = run.spells.size() + _count_boons()
	here.player.position = here._things.filter(func(t: Dictionary) -> bool: return t.verb == "")[0].node.position
	check(await until(func() -> bool: return here.screens.choice.visible, 60), "the ember should offer a choice")
	check(here.screens.choice._ids.size() >= 2, "a choice needs options, has %s" % [here.screens.choice._ids])
	await through_screens()
	check(run.spells.size() + _count_boons() == had + 1, "place %d should give exactly one thing" % index)
	check(await until(func() -> bool: return here.step == Journey.Step.OPEN), "place %d should open the way on" % index)


func _count_boons() -> int:
	return run.boons.values().reduce(func(a: int, b: int) -> int: return a + b, 0)


func _pip() -> void:
	journey().player.position = Vector2(330, 184)
	await ticks(5)
	check(journey().prompt.visible, "standing by Pip should offer to talk")
	await press("attack")
	check(journey().player.state == Player.State.MOVE, "talking must not swing the sword")
	await through_screens()
	check(run.charms.size() == 1 and run.worn[0] == run.charms[0], "Pip should give one charm, worn at once: %s" % [run.charms])
	journey().player.position = Vector2(330, 184)
	await press("attack")
	await through_screens()
	check(run.charms.size() == 1, "Pip should give only one charm")


func _menus() -> void:
	var here := journey()
	here.player.position = Vector2(250, 160)
	await press("satchel")
	check(here.screens.satchel.visible and tree.paused, "the satchel should open and stop the game")
	await ticks(20)
	await press("satchel")
	await ticks(10)
	check(not here.screens.satchel.visible and not tree.paused, "the same button should close it, once")
	await press("pause")
	check(here.screens.menu.visible, "pause should open")
	await ticks(20)
	await press("pause")
	await ticks(10)
	check(not here.screens.menu.visible and not tree.paused, "pause should close, once")


func _defeat(index: int) -> void:
	var here := journey()
	var charms: Array = run.charms.duplicate()
	var boons: Dictionary = run.boons.duplicate()
	await until(func() -> bool: return mobs().size() > 0)
	here.player._safe_left = 0.0
	here.player._on_hurt(Hit.new(99, Vector2.LEFT, 90.0))
	check(await until(func() -> bool: return here.messages._waiting, 400), "defeat should show GAME OVER")
	await ticks(100)
	await press("attack")
	await ticks(5)
	check(run.place == index and here.player.health == here.player.max_health, "defeat should return to the same place with full health")
	check(run.boons == boons and run.charms == charms and run.defeats == 1, "defeat should take nothing away")
	var saved: Dictionary = run.boons.duplicate()
	run.reset()
	check(run.load_save() and run.place == index and run.boons == saved, "the save should bring the journey back")


## Every table entry must be drawable, castable and short enough for its box.
func _check_content() -> void:
	for kind: String in ["spell", "boon", "charm", "supply"]:
		for id: String in Library.table(kind):
			var entry: Dictionary = Library.table(kind)[id]
			check(Library.icon(kind, id) != null, "%s %s needs an icon" % [kind, id])
			check(Screen.text_width(entry.name) <= Choice.CARD.x - 6, entry.name + " is too long for a card")
			var lines := Screen.wrap_text(entry.text.replace("\n", " "), Choice.CARD.x - 8)
			check(lines.size() <= (2 if kind in ["spell", "boon"] else 3), "%s: text needs %d lines" % [entry.name, lines.size()])
			check(Screen.text_width(entry.text.replace("\n", " ")) <= 288, entry.name + ": text too long for the satchel")
	for id: String in Library.SPELLS:
		check(ResourceLoader.exists(Library.SPELLS[id].scene) and int(Library.SPELLS[id].cost) % 25 == 0, id + " needs a scene and a whole cost")
	for id: String in Library.TALK:
		for line: Array in Library.TALK[id]:
			check(DialogueBox.FACES.has(line[0]), "%s has no face" % line[0])
			check(Screen.wrap_text(line[1], DialogueBox.BOX.size.x - 66).size() <= 3, "too long to show: " + line[1])
	for place: Dictionary in Library.PLACES:
		check(FileAccess.file_exists("res://design/maps/%s.json" % place.map), "no map for " + place.name)
