extends SceneTree
## Mobs, spell, damage and impact effects.
## Run: godot --headless --path game --fixed-fps 60 --script res://tests/test_combat.gd

const CENTRE := Vector2(160, 90)

var failures := 0
var checks := 0
var world: Node2D
var hero: CharacterBody2D


func _initialize() -> void:
	seed(7)
	_run.call_deferred()
	create_timer(150.0).timeout.connect(func() -> void:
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
		await ticks(1)
	return false


func reset(facing := "right") -> void:
	if world:
		world.free()
	Engine.time_scale = 1.0
	world = Node2D.new()
	root.add_child(world)
	hero = load("res://scenes/hero.tscn").instantiate()
	hero.position = CENTRE
	hero.facing = facing
	world.add_child(hero)


func mob(kind: String, offset: Vector2) -> CharacterBody2D:
	var made: CharacterBody2D = load("res://scenes/mobs/%s.tscn" % kind).instantiate()
	made.position = CENTRE + offset
	world.add_child(made)
	return made


func _run() -> void:
	await _sword()
	await _slime()
	await _spitter()
	await _spell()
	await _crowd()
	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _sword() -> void:
	reset()
	var slime := mob("slime", Vector2(24, 0))
	await tap("attack")
	check(await until(func() -> bool: return slime.health == 2, 30), "a slash should deal 1 damage")
	check(Engine.time_scale < 1.0, "a hit should freeze briefly")
	check(slime.state == 6 and slime.velocity.x > 0.0, "the slime should be hurt and pushed away")
	check(await until(func() -> bool: return Engine.time_scale == 1.0, 30), "the freeze must end")
	# A strike interrupts a wind-up.
	reset()
	slime = mob("slime", Vector2(24, 0))
	slime._look(Vector2.LEFT)
	slime._enter(3)
	await tap("attack")
	await until(func() -> bool: return slime.health < 3, 30)
	check(slime.state == 6 and get_nodes_in_group("attacking").is_empty(), "a hit should interrupt the wind-up and free its turn")
	# With no direction held, the strike turns to a mob beside the hero.
	reset("right")
	slime = mob("slime", Vector2(4, 26))
	await tap("attack")
	check(hero.facing == "down", "aim assist should turn the hero, facing " + hero.facing)
	# Killing blow.
	reset()
	slime = mob("slime", Vector2(24, 0))
	slime.health = 1
	var died := [false]
	slime.died.connect(func() -> void: died[0] = true)
	await tap("attack")
	await ticks(90)
	check(died[0] and not is_instance_valid(slime), "a defeated slime should die and be removed")


func _slime() -> void:
	# Standing still in reach: warned first, then hit once.
	reset()
	var slime := mob("slime", Vector2(40, 0))
	var saw_windup := [0]
	var hurt_at_windup := false
	for i in 400:
		await ticks(1)
		if slime.state == 3:
			saw_windup[0] += 1
			hurt_at_windup = hurt_at_windup or hero.health < 6
		if hero.health < 6:
			break
	check(saw_windup[0] >= 24, "the wind-up should last at least 0.4 s, got %d ticks" % saw_windup[0])
	check(not hurt_at_windup, "a wind-up must not hurt")
	check(hero.health == 5, "standing still should cost 1 health, health is %d" % hero.health)
	check(hero.invulnerable, "the hero should be briefly safe after a hit")
	# A sidestep during the rear-up makes it miss.
	reset()
	slime = mob("slime", Vector2(40, 0))
	await until(func() -> bool: return slime.state == 3 and slime.sprite.frame == 3, 400)
	hero.position += Vector2(0, 34)
	await until(func() -> bool: return slime.state == 5, 60)
	check(hero.health == 6 and slime.state == 5, "a late sidestep should dodge the lunge")
	# Rolling through is safe.
	reset()
	slime = mob("slime", Vector2(40, 0))
	await until(func() -> bool: return slime.state == 4, 400)
	await tap("roll")
	await ticks(12)
	check(hero.health == 6, "rolling should pass through the lunge")
	# Far away, it never notices.
	reset()
	slime = mob("slime", Vector2(140, 60))
	await ticks(200)
	check(slime.state == 0, "a distant slime should keep wandering")
	# Led past its leash it walks home, instead of noticing the player again and again.
	reset()
	slime = mob("slime", Vector2(60, 0))
	slime._home = CENTRE + Vector2(200, 0)
	slime.leash = 130.0
	slime._enter(2)
	await ticks(120)
	check(slime.state == 0 and slime.position.x > CENTRE.x + 75.0, "a slime past its leash should go home, state %d at %.0f" % [slime.state, slime.position.x - CENTRE.x])


func _spitter() -> void:
	reset()
	var spitter := mob("spitter", Vector2(100, 0))
	check(await until(func() -> bool: return hero.health == 5, 600), "the spitter should hit a still target from afar")
	check(spitter.position.distance_to(hero.position) > 50.0, "the spitter should keep its distance")
	reset()
	spitter = mob("spitter", Vector2(30, 0))
	spitter._rest = 5.0
	await ticks(150)
	check(spitter.position.x > CENTRE.x + 45.0, "the spitter should back away, at %.0f" % (spitter.position.x - CENTRE.x))


func _spell() -> void:
	for facing: String in ["right", "left", "up", "down"]:
		reset(facing)
		var toward: Vector2 = hero.FACING_VECTORS[facing]
		var slime := mob("slime", toward * 60)
		slime.set_physics_process(false)
		await tap("spell")
		check(hero.state == 3, facing + " spell should start the cast")
		check(await until(func() -> bool: return slime.health == 1, 60), facing + " bolt should hit")
		# The after-effect burns whoever stays, then goes out.
		check(await until(func() -> bool: return slime.health <= 0, 120), facing + " burning ground should hurt")
		await ticks(200)
		check(world.get_children().filter(func(n: Node) -> bool: return n.name.begins_with("FirePatch")).is_empty(), facing + " fire should burn out")
	reset()
	var casts := [0]
	hero.sprite.animation_changed.connect(func() -> void:
		if hero.sprite.animation.begins_with("cast"): casts[0] += 1)
	for i in 6:
		await tap("spell")
		await ticks(3)
	check(casts[0] == 1, "the spell should have a cooldown, cast %d times" % casts[0])


func _crowd() -> void:
	reset()
	hero.max_health = 999
	hero.health = 999
	for i in 5:
		mob("slime", Vector2.from_angle(TAU * i / 5) * 50.0)
	var most := 0
	var attacks := 0
	var closest := INF
	var was := 0
	for i in 900:
		await ticks(1)
		var now := get_nodes_in_group("attacking").size()
		attacks += maxi(now - was, 0)
		was = now
		most = maxi(most, now)
	check(most <= 2, "at most two may attack at once, saw %d" % most)
	check(attacks >= 5, "a group should keep up the pressure, %d attacks in 15 s" % attacks)
	# Defeat and revival.
	hero._safe_left = 0.0
	hero.health = 1
	check(await until(func() -> bool: return hero.state == 5, 900), "the hero can be defeated")
	hero.revive()
	check(hero.state == 0 and hero.health == hero.max_health, "revive should restore the hero")
	world.free()
	Engine.time_scale = 1.0
