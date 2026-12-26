extends SceneTree
## Tough mobs, bosses and mana.
## Run: godot --headless --path game --fixed-fps 60 --script res://tests/test_bosses.gd

const CENTRE := Vector2(200, 150)

var failures := 0
var checks := 0
var world: Node2D
var hero: CharacterBody2D


func _initialize() -> void:
	seed(9)
	_run.call_deferred()
	create_timer(300.0).timeout.connect(func() -> void:
		printerr("FAIL: test did not finish")
		quit(1))


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", what)


func ticks(count: int) -> void:
	for i in count:
		await physics_frame


func tap(action: String) -> void:
	Input.action_press(action)
	await ticks(2)
	Input.action_release(action)


func until(condition: Callable, limit: int) -> bool:
	for i in limit:
		if condition.call():
			return true
		await physics_frame
	return false


func reset() -> void:
	if world:
		world.free()
	Engine.time_scale = 1.0
	world = Node2D.new()
	root.add_child(world)
	hero = load("res://scenes/hero.tscn").instantiate()
	hero.position = CENTRE
	hero.facing = "right"
	world.add_child(hero)
	var camera := Camera2D.new()
	hero.add_child(camera)


func mob(kind: String, offset: Vector2) -> CharacterBody2D:
	var made: CharacterBody2D = load("res://scenes/mobs/%s.tscn" % kind).instantiate()
	made.position = CENTRE + offset
	made.notice_range = 1000.0
	made.leash = 1000.0
	world.add_child(made)
	return made


func hit(damage: int, heavy := false) -> RefCounted:
	return load("res://scripts/combat/hit.gd").new(damage, Vector2.RIGHT, 100.0, heavy)


func mobs_named(start: String) -> int:
	return world.get_children().filter(func(n: Node) -> bool: return n.name.begins_with(start)).size()


func count_of(script: String) -> int:
	return world.get_children().filter(func(n: Node) -> bool: return n.get_script() and n.get_script().resource_path.ends_with(script)).size()


func _run() -> void:
	await _mana()
	await _mobs()
	await _king()
	await _golem()
	print("%d checks, %d failures" % [checks, failures])
	world.free()
	Engine.time_scale = 1.0
	quit(1 if failures else 0)


func _mana() -> void:
	reset()
	var shorts := [0]
	hero.mana_short.connect(func() -> void: shorts[0] += 1)
	for i in 4:
		await tap("spell")
		await ticks(44)
	check(hero.mana < 25.0 and shorts[0] == 0, "four casts should empty the bar, mana %.0f" % hero.mana)
	await tap("spell")
	await ticks(4)
	check(hero.state != 3 and shorts[0] == 1, "a fifth cast should be refused, and say so once (%d)" % shorts[0])
	var before: float = hero.mana
	await ticks(180)
	check(hero.mana > before + 18.0, "mana should recharge, %.0f to %.0f" % [before, hero.mana])
	await ticks(660)
	check(hero.mana == hero.max_mana, "mana should fill up and stop, at %.0f" % hero.mana)


func _mobs() -> void:
	# Every kind warns for at least 0.35 s, then can hurt a player who stands still.
	for kind: String in ["bat", "boar", "slime_gold", "spitter_frost"]:
		reset()
		var foe := mob(kind, Vector2(70, 0))
		var warned := [0]
		var early := [false]
		await until(func() -> bool:
			if foe.state == 3: warned[0] += 1
			if hero.health < 6 and foe.state == 3 and warned[0] < 10: early[0] = true
			return hero.health < 6, 900)
		check(hero.health < 6, kind + " should hurt a standing player")
		check(warned[0] >= 21 and not early[0], "%s should warn first, %d ticks" % [kind, warned[0]])
	# The boar shrugs off light hits, but not a finisher.
	reset()
	var boar := mob("boar", Vector2(100, 0))
	await until(func() -> bool: return boar.state == 3, 600)
	boar.hurtbox.take_hit(hit(1))
	check(boar.state == 3 and boar.health == 5, "a light hit should not stop a boar")
	boar.hurtbox.take_hit(hit(2, true))
	check(boar.state == 6, "a heavy hit should stop a boar")
	# It commits to a line, so stepping aside works, and a wall stops it.
	reset()
	boar = mob("boar", Vector2(100, 0))
	var wall := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = Vector2(16, 200)
	wall.add_child(shape)
	wall.position = CENTRE + Vector2(-40, 0)
	world.add_child(wall)
	await until(func() -> bool: return boar.state == 4, 600)
	hero.position.y += 45.0
	check(await until(func() -> bool: return boar.state == 5, 50) and hero.health == 6, "a side-stepped boar should crash into the wall")
	# The gold slime strikes twice in a row.
	reset()
	var gold := mob("slime_gold", Vector2(40, 0))
	hero._safe_left = 100.0
	var strikes := [0, false]
	await until(func() -> bool:
		if gold.state == 4 and not strikes[1]: strikes[0] += 1
		strikes[1] = gold.state == 4
		return gold.state == 5, 600)
	check(strikes[0] == 2, "the gold slime should strike twice, struck %d" % strikes[0])
	# The frost spitter fires three at once.
	reset()
	mob("spitter_frost", Vector2(100, 0))
	check(await until(func() -> bool: return count_of("projectile.gd") == 3, 600), "the frost spitter should fire three shots")
	# A rock in the way doesn't hold a mob forever.
	reset()
	var stuck := mob("slime", Vector2(110, 0))
	var rock := StaticBody2D.new()
	shape = CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = Vector2(12, 40)
	rock.add_child(shape)
	rock.position = CENTRE + Vector2(70, 0)
	world.add_child(rock)
	check(await until(func() -> bool: return hero.health < 6, 1500), "a slime should get round a rock, at %s" % (stuck.position - CENTRE))


func _king() -> void:
	reset()
	var king := mob("slime_king", Vector2(90, 0))
	await ticks(60)
	king.hurtbox.take_hit(hit(1))
	check(hero.health == 6 and king.state != 7, "a boss should wait for its introduction")
	king.health = king.max_health
	king.begin()
	check(await until(func() -> bool: return king.shadow.visible, 300), "the king should leap")
	check(not king.hurtbox.monitorable, "a leaping king can't be hit")
	hero.position += Vector2(0, 80)  # Clear of the landing.
	check(await until(func() -> bool: return count_of("shockwave.gd") == 1, 60), "landing should send a shockwave")
	await ticks(40)
	check(hero.health == 6, "walking away should dodge the leap")
	hero._safe_left = 0.0
	check(await until(func() -> bool: return hero.health < 6, 1500), "standing still should get hurt")
	# Phase two at half health, with helpers.
	hero._safe_left = 9999.0
	var raged := [0]
	king.enraged.connect(func() -> void: raged[0] += 1)
	king._on_hurt(hit(king.health - 20))
	check(king.phase == 2 and king.state != 6, "half health should start phase two, without flinching")
	check(await until(func() -> bool: return get_nodes_in_group("mobs").size() >= 3, 2400), "the king should call slimes")
	check(raged[0] == 1, "it should rage once, raged %d" % raged[0])
	var died := [0]
	king.died.connect(func() -> void: died[0] += 1)
	king._on_hurt(hit(999, true))
	await ticks(200)
	check(mobs_named("SlimeKing") == 0, "a defeated king should leave")
	check(died[0] == 1, "it should die once, died %d" % died[0])


func _golem() -> void:
	reset()
	var golem := mob("golem", Vector2(90, 0))
	golem.begin()
	check(await until(func() -> bool: return count_of("projectile.gd") == 1, 300), "the golem should throw its fist")
	check(await until(func() -> bool: return count_of("shockwave.gd") >= 1, 900), "the golem should slam")
	check(await until(func() -> bool: return count_of("rock_fall.gd") >= 3, 900), "the golem should call rocks")
	# Rocks mark their spot long enough to walk clear of it.
	reset()
	var fall: Node2D = load("res://scenes/combat/rock_fall.tscn").instantiate()
	fall.position = CENTRE
	world.add_child(fall)
	Input.action_press("move_right")
	await ticks(70)
	Input.action_release("move_right")
	check(hero.health == 6 and not is_instance_valid(fall), "walking should be enough to dodge a rock")
	fall = load("res://scenes/combat/rock_fall.tscn").instantiate()
	fall.position = hero.position
	world.add_child(fall)
	await ticks(70)
	check(hero.health == 5, "a rock should hurt whoever stays")
	# Only the ring's edge hurts, and a roll passes through it.
	reset()
	hero.position = CENTRE
	var wave: Node2D = load("res://scenes/combat/shockwave.tscn").instantiate()
	wave.position = CENTRE + Vector2(-44, 0)
	world.add_child(wave)
	await until(func() -> bool: return wave._radius > 30.0, 60)
	Input.action_press("move_left")
	await tap("roll")
	Input.action_release("move_left")
	await ticks(40)
	check(hero.health == 6, "rolling should pass through a shockwave")
	# Removing a boss mid-fight leaves nothing behind.
	reset()
	golem = mob("golem", Vector2(90, 0))
	golem.begin()
	await ticks(50)
	golem.queue_free()
	await ticks(30)
	check(get_nodes_in_group("mobs").is_empty(), "a boss can be removed during its attack")
