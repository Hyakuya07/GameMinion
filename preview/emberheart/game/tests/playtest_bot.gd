extends RefCounted
## A rough player for play_bots: talks, chooses at random, chases, strikes, casts, and rolls out of
## three tells in four. It tries a place again after a defeat, up to MOST_DEFEATS in a run.

const MOST_DEFEATS := 8

var _react := {}
var _wait := 0
var _frame := 0
var _detour := Vector2.ZERO
var _detour_left := 0


func stage(tree: SceneTree) -> String:
	var run = tree.root.get_node("Run")
	return "%02d %s" % [run.place, Library.PLACES[run.place].name]


func outcome(tree: SceneTree) -> String:
	var journey = tree.current_scene
	if not journey is Journey:
		return ""
	var run = tree.root.get_node("Run")
	if run.defeats >= MOST_DEFEATS:
		return "lost"
	return "won" if run.place == Library.last_place() and journey.messages._waiting else ""


func act(tree: SceneTree) -> Dictionary:
	_frame += 1
	_wait -= 1
	var journey = tree.current_scene
	if not journey is Journey:
		return _tap("attack")
	var screens: Screens = journey.screens
	if screens.satchel.visible:
		return _satchel(tree, screens.satchel)
	if screens.choice.visible:
		return _tap("move_right" if randf() < 0.6 else "attack")
	if screens.dialogue.visible or screens.menu.visible or journey.messages._waiting:
		return _tap("attack")
	var hero: Player = journey.player
	if tree.get_nodes_in_group("mobs").is_empty():
		return _travel(journey, hero)
	return _fight(tree, hero)


func _tap(action: String) -> Dictionary:
	return {"hold": [], "tap": [action] if _frame % 12 == 0 else []}


## Puts whatever is under the cursor somewhere at random, then leaves.
func _satchel(tree: SceneTree, satchel: Satchel) -> Dictionary:
	if _frame % 12:
		return {"hold": [], "tap": []}
	if satchel._open_for < 0.6:
		return {"hold": [], "tap": ["attack" if randf() < 0.5 else ["spell", "spell2"].pick_random()]}
	return {"hold": [], "tap": ["satchel"]}


func _travel(journey: Journey, hero: Player) -> Dictionary:
	var goal := hero.position
	for thing in journey._things:
		# Embers always; people and chests while something is still to be had there.
		if thing.verb == "" or thing.verb == "OPEN" or thing.node.has_node("Mark"):
			goal = thing.node.position + Vector2(0, 12 if thing.verb else 0)
			break
	if goal == hero.position and journey.step == Journey.Step.OPEN:
		goal = Journey.GATE + Vector2(20, 0)
	if journey._near and journey._near.verb and (journey._near.verb == "OPEN" or journey._near.node.has_node("Mark")):
		return _tap("interact")
	return {"hold": _toward(goal - hero.position if goal.distance_to(hero.position) > 4.0 else Vector2.ZERO, hero), "tap": []}


## Slides along things in the way.
func _toward(way: Vector2, hero: Player) -> Array:
	_detour_left -= 1
	if way and _detour_left < -20 and hero.get_real_velocity().length() < 15.0:
		_detour_left = randi_range(30, 110)
		_detour = way.orthogonal().normalized() * [-1.0, 1.0].pick_random() + way.normalized() * 0.2
	if _detour_left > 0:
		way = _detour
	return _keys(way.normalized())


func _keys(move: Vector2) -> Array:
	var hold := []
	for pair in [["move_left", move.x < -0.3], ["move_right", move.x > 0.3], ["move_up", move.y < -0.3], ["move_down", move.y > 0.3]]:
		if pair[1]:
			hold.append(pair[0])
	return hold


func _fight(tree: SceneTree, hero: Player) -> Dictionary:
	var run = tree.root.get_node("Run")
	var foe = null
	var best := 9999.0
	var danger := Vector2.ZERO
	for mob in tree.get_nodes_in_group("mobs"):
		var distance: float = mob.position.distance_to(hero.position)
		if distance < best:
			best = distance
			foe = mob
		if mob.sprite.animation.contains("windup") and mob.sprite.frame == 3 and distance < 130.0:
			if not _react.has(mob.get_instance_id()):
				_react[mob.get_instance_id()] = randf() < 0.75
			if _react[mob.get_instance_id()]:
				danger = (hero.position - mob.position).orthogonal().normalized()
		else:
			_react.erase(mob.get_instance_id())
	for hazard in tree.get_nodes_in_group("hazards"):
		if hazard is Node2D and hazard.position.distance_to(hero.position) < 34.0 and randf() < 0.12:
			if not ("burst_effect" in hazard) or hazard.collision_mask & 8:
				danger = (hero.position - hazard.position).orthogonal().normalized()
	var tap := []
	var move := Vector2.ZERO
	var to: Vector2 = foe.position - hero.position
	var reach := 40.0 if foe is Boss else 26.0
	if to.length() > reach:
		move = to.normalized()
	if danger and _wait <= 0:
		tap.append("roll")
		_wait = 40
	elif hero.health <= 2 and _frame % 30 == 0 and run.supplies[run.ready_supply]:
		tap.append("item")
	elif to.length() < reach + 8.0 and _frame % 8 == 0:
		tap.append("attack")
	elif _frame % 30 == 0:
		var spell := _pick_spell(run, hero, to.length())
		if spell:
			tap.append(spell)
	if _wait > 25 and danger:
		move = danger
	return {"hold": _toward(move, hero) if _wait <= 25 else _keys(move), "tap": tap}


## A person casts each spell roughly where it works.
func _pick_spell(run: Node, hero: Player, distance: float) -> String:
	for slot in run.slot_count:
		var id: String = run.slots[slot]
		if id == "" or hero.mana < Library.SPELLS[id].cost:
			continue
		if (id in ["fire", "spark"] and distance > 50.0) or (id == "gale" and distance < 90.0) or (id == "frost" and distance < 50.0) or (id == "ward" and not is_instance_valid(hero.ward)):
			return ["spell", "spell2", "spell3"][slot]
	return ""
