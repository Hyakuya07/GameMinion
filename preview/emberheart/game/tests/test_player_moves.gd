extends SceneTree
## Drives the real hero with real input actions.
## Run: godot --headless --path game --fixed-fps 60 --script res://tests/test_player_moves.gd

const DIRECTIONS := {"down": Vector2.DOWN, "up": Vector2.UP, "left": Vector2.LEFT, "right": Vector2.RIGHT}

var failures := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()
	# If a check errors out, fail instead of hanging. The whole run takes about 30 game seconds.
	create_timer(90.0).timeout.connect(func() -> void:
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


func spawn() -> CharacterBody2D:
	var hero: CharacterBody2D = load("res://scenes/hero.tscn").instantiate()
	root.add_child(hero)
	return hero


func face(hero: CharacterBody2D, facing: String) -> void:
	Input.action_press("move_" + facing)
	await ticks(4)
	Input.action_release("move_" + facing)
	await ticks(30)
	hero.position = Vector2.ZERO


func block(at: Vector2, body: CollisionObject2D, size: Vector2, layer: int) -> CollisionObject2D:
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = size
	body.add_child(shape)
	body.position = at
	body.collision_layer = layer
	root.add_child(body)
	return body


func _run() -> void:
	for facing: String in DIRECTIONS:
		var toward: Vector2 = DIRECTIONS[facing]
		var hero := spawn()
		await face(hero, facing)
		# Attack: strikes in front once, never behind, only on contact frames.
		var front := block(toward * 20 + Vector2(0, -8), Hurtbox.new(), Vector2(12, 12), 4)
		var behind := block(-toward * 26 + Vector2(0, -8), Hurtbox.new(), Vector2(12, 12), 4)
		var hits: Array = []
		var frames: Array = []
		hero.hit_landed.connect(func(t: Node) -> void:
			hits.append(t)
			frames.append(hero.sprite.frame))
		await tap("attack")
		check(hero.sprite.animation == "attack1_" + facing, facing + " attack animation")
		check(hits.is_empty(), facing + " attack must not hit during the wind-up")
		await ticks(90)
		check(hits == [front], "%s attack should hit the front target once, got %s" % [facing, hits])
		check(frames.size() == 1 and frames[0] in [1, 2], facing + " attack should land on a contact frame")
		check(hero.state == 0, facing + " attack should end in MOVE")
		front.free()
		behind.free()
		await ticks(30)
		# Roll: covers its distance, is safe early and vulnerable while rising.
		hero.position = Vector2.ZERO
		await tap("roll")
		check(hero.sprite.animation == "roll_" + facing and hero.invulnerable, facing + " roll should start safe")
		while hero.sprite.frame < 5 and hero.state == 2:
			await ticks(1)
		await ticks(1)
		check(hero.state == 2 and not hero.invulnerable, facing + " roll should be vulnerable while rising")
		await ticks(20)
		check(hero.state == 0 and not hero.invulnerable, facing + " roll should end in MOVE, vulnerable")
		var travelled: float = hero.position.dot(toward)
		check(absf(travelled - hero.roll_distance) < 5.0, "%s roll distance %.1f" % [facing, travelled])
		# A wall stops the roll without trapping the hero.
		hero.position = Vector2.ZERO
		var wall := block(toward * 30, StaticBody2D.new(), Vector2(40, 40), 1)
		await tap("roll")
		await ticks(40)
		check(hero.position.dot(toward) < 12.0 and hero.state == 0, facing + " roll should stop at a wall")
		wall.free()
		hero.free()

	var hero := spawn()
	await face(hero, "right")
	# A roll pressed during the swing waits; it must not cancel the hit.
	await tap("attack")
	await ticks(2)
	await tap("roll")
	check(hero.state == 1, "roll must not interrupt the swing")
	await ticks(16)
	check(hero.state == 2, "a queued roll should cancel the attack's recovery")
	await ticks(60)
	# The chain: each press plays a different strike, in order, and then starts again.
	var strikes: Array = []
	hero.sprite.animation_changed.connect(func() -> void:
		if hero.sprite.animation.begins_with("attack"): strikes.append(hero.sprite.animation.left(7)))
	for i in 4:
		await tap("attack")
		await ticks(26)
	check(strikes.slice(0, 3) == ["attack1", "attack2", "attack3"], "tapping should chain, got %s" % [strikes])
	await ticks(90)
	strikes.clear()
	await tap("attack")
	await ticks(60)
	await tap("attack")
	await ticks(60)
	check(strikes == ["attack1", "attack1"], "a pause should restart the chain, got %s" % [strikes])
	strikes.clear()
	Input.action_press("attack")
	await ticks(110)
	Input.action_release("attack")
	check(strikes.slice(0, 4) == ["attack1", "attack2", "attack3", "attack1"], "holding should keep chaining, got %s" % [strikes])
	await ticks(60)
	# The player may turn between strikes.
	hero.facing = "right"
	await tap("attack")
	Input.action_press("move_up")
	await tap("attack")
	await ticks(16)
	check(hero.sprite.animation == "attack2_up", "should turn between strikes, got " + hero.sprite.animation)
	Input.action_release("move_up")
	await ticks(60)
	# Diagonal roll is no longer than a straight one.
	hero.position = Vector2.ZERO
	Input.action_press("move_right")
	Input.action_press("move_down")
	await tap("roll")
	Input.action_release("move_right")
	Input.action_release("move_down")
	await ticks(40)
	check(absf(hero.position.length() - hero.roll_distance) < 7.0, "diagonal roll distance %.1f" % hero.position.length())
	hero.free()
	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
