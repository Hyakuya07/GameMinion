extends Node
## The steps of test_build.gd. Kept apart, because a script that names game classes can only load once the autoloads exist.

const CENTRE := Vector2(160, 90)

var failures := 0
var checks := 0
var world: Node2D
var hero: Player

@onready var tree := get_tree()


func _ready() -> void:
	seed(3)
	tree.create_timer(200.0).timeout.connect(func() -> void:
		printerr("FAIL: test did not finish")
		tree.quit(1))
	_run()


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", what)


func ticks(count: int) -> void:
	for i in count:
		await tree.physics_frame


func tap(action: String, wait := 40) -> void:
	Input.action_press(action)
	await ticks(2)
	Input.action_release(action)
	await ticks(wait)


## An empty field, a hero facing right, and only the things listed.
func reset(gains := {}) -> void:
	if world:
		world.free()
	Engine.time_scale = 1.0
	Run.reset()
	Run.spells = []
	Run.slots = ["", "", ""]
	for kind: String in gains:
		for id: String in gains[kind]:
			Run.gain(kind, id)
	world = Node2D.new()
	add_child(world)
	hero = load("res://scenes/hero.tscn").instantiate()
	hero.position = CENTRE
	hero.facing = "right"
	world.add_child(hero)
	await ticks(3)


## A mob that stands still and never attacks.
func dummy(offset: Vector2, health := 30, kind := "slime") -> Mob:
	var mob: Mob = load("res://scenes/mobs/%s.tscn" % kind).instantiate()
	mob.max_health = health
	mob.notice_range = 0.0
	mob.speed = 0.0
	mob.position = CENTRE + offset
	world.add_child(mob)
	return mob


func lost(mob: Mob) -> int:
	return mob.max_health - mob.health


func _run() -> void:
	await _spells()
	await _boons()
	await _charms()
	await _supplies()
	_bag()
	print("%d checks, %d failures" % [checks, failures])
	Engine.time_scale = 1.0
	tree.quit(1 if failures else 0)


func _spells() -> void:
	await reset({"spell": ["spark"]})
	var line := [dummy(Vector2(60, 0)), dummy(Vector2(110, 0)), dummy(Vector2(160, 0)), dummy(Vector2(210, 0))]
	await tap("spell")
	check(line.map(lost) == [1, 1, 1, 0], "spark should hit three foes, got %s" % [line.map(lost)])
	check(hero.mana < 80.0, "spark should cost mana")

	await reset({"spell": ["frost"]})
	var near := dummy(Vector2(-40, 0))
	var far := dummy(Vector2(120, 0))
	await tap("spell")
	check(lost(near) == 2 and near.is_cold() and near.sprite.speed_scale < 0.6, "frost should hurt and slow all around")
	check(lost(far) == 0 and not far.is_cold(), "frost should not reach far")
	await ticks(260)
	check(not near.is_cold() and near.sprite.speed_scale == 1.0, "the cold should pass")

	await reset({"spell": ["gale"]})
	near = dummy(Vector2(40, 0))
	var shot: Projectile = load("res://scenes/combat/spit.tscn").instantiate()
	world.add_child(shot)
	shot.launch(CENTRE + Vector2(110, -10), Vector2.LEFT)
	await tap("spell")
	check(lost(near) == 2 and near.position.x > CENTRE.x + 60.0, "gale should throw a foe back, now at %.0f" % (near.position.x - CENTRE.x))
	check(not is_instance_valid(shot) and hero.health == hero.max_health, "gale should sweep shots away")

	await reset({"spell": ["ward"]})
	await tap("spell")
	check(is_instance_valid(hero.ward), "ward should appear")
	hero._on_hurt(Hit.new(1, Vector2.LEFT, 90.0))
	check(hero.health == hero.max_health and not is_instance_valid(hero.ward), "ward should take one blow")
	hero._safe_left = 0.0
	hero._on_hurt(Hit.new(1, Vector2.LEFT, 90.0))
	check(hero.health == hero.max_health - 1, "the next blow should count")

	await reset({"spell": ["fire"]})
	Input.action_press("spell")
	await ticks(2)
	Input.action_release("spell")
	hero._on_hurt(Hit.new(1, Vector2.LEFT, 90.0))
	check(hero.mana >= 99.0, "a spell broken before it leaves the hand should give its mana back, has %.0f" % hero.mana)
	await ticks(60)
	await tap("spell2")
	check(hero.mana >= 99.0 and hero.state == Player.State.MOVE, "an empty slot should do nothing")


func _finisher(gains: Dictionary, offset := Vector2(24, 0)) -> Mob:
	await reset(gains)
	var mob := dummy(offset, 40, "boar")
	mob.set_physics_process(false)  # Stays put when struck.
	hero._strike = 2
	hero._chain_left = 1.0
	await tap("attack", 60)
	return mob


func _boons() -> void:
	var plain := lost(await _finisher({}))
	check(plain == 2, "the third strike should hurt 2, got %d" % plain)
	check(lost(await _finisher({"boon": ["weight", "weight"]})) == 4, "two Heavy Hands should add 2")
	check(lost(await _finisher({}, Vector2(85, 0))) == 0 and lost(await _finisher({"boon": ["crescent"]}, Vector2(85, 0))) == 1, "Crescent should reach further than the sword")
	await _finisher({"boon": ["siphon"]})
	hero.mana = 40.0
	hero.mana_recharge = 0.0
	await tap("attack", 30)
	check(hero.mana == 45.0, "Siphon should give 5 mana for a hit, has %.0f" % hero.mana)
	await reset({"boon": ["heart", "well", "flow", "reach"]})
	check(hero.max_health == 7 and hero.max_mana == 125.0 and hero.mana_recharge == 15.0, "body boons should add up")
	await reset({"boon": ["cinder"]})
	await tap("roll", 20)
	check(world.get_children().filter(func(n: Node) -> bool: return "burn_time" in n).size() == 3, "Cinder Step should leave three fires")
	await reset({"spell": ["fire"], "boon": ["split"]})
	await tap("spell", 14)
	check(world.get_children().filter(func(n: Node) -> bool: return n is Projectile).size() == 3, "Split Flame should fly in three")
	await reset({"spell": ["frost"], "boon": ["shatter"]})
	var mob := dummy(Vector2(24, 0))
	mob.set_physics_process(false)
	mob._cold = 9.0
	await tap("attack")
	check(lost(mob) == 2, "Shatter should add 1 on cold foes, got %d" % lost(mob))
	await reset({"spell": ["ward"], "boon": ["bulwark"]})
	mob = dummy(Vector2(30, 0))
	await tap("spell")
	hero._on_hurt(Hit.new(1, Vector2.LEFT, 90.0))
	check(lost(mob) == 2, "Bulwark should burst")
	await reset({"boon": ["quick"]})
	Input.action_press("attack")
	await ticks(3)
	Input.action_release("attack")
	check(hero.sprite.speed_scale == 1.25, "Quick Wrist should speed the strike")


func _charms() -> void:
	await reset({"charm": ["thorn"]})
	var mob := dummy(Vector2(20, 0))
	var bite := Hit.new(1, Vector2.LEFT, 90.0)
	bite.source = mob
	hero._on_hurt(bite)
	check(lost(mob) == 2, "Thorn Band should answer a touch")
	await reset({"charm": ["heartwood"]})
	check(hero.max_health == 8 and hero.speed < 90.0, "Heartwood: more hearts, slower")
	await reset({"charm": ["fang"]})
	check(hero.max_health == 4 and hero.health == 4, "Glass Fang takes two hearts")
	Run.equip(Run.worn, 0, "")
	check(hero.max_health == 6 and hero.health == 4, "taking it off gives room, not healing")
	await reset({"spell": ["fire"], "charm": ["ink"]})
	hero.mana = 0.0
	await tap("spell")
	check(hero.health == 5, "Blood Ink should take a heart for a spell")
	hero.health = 1
	hero.mana = 0.0
	await tap("spell")
	check(hero.health == 1, "Blood Ink must never take the last heart")


func _supplies() -> void:
	await reset({"supply": ["flask"]})
	hero.health = 2
	await tap("item")
	check(hero.health == 5 and Run.supplies.honey == 0, "honey should heal 3")
	check(Run.ready_supply == "flask", "the next supply should be ready by itself")
	var mob := dummy(Vector2(40, 0))
	await tap("item")
	check(lost(mob) == 3, "the flask should burst")
	await tap("item")
	check(hero.state == Player.State.MOVE, "nothing left should be harmless")


func _bag() -> void:
	Run.reset()
	for id: String in Library.SPELLS:
		Run.gain("spell", id)
	check(Run.slots == ["fire", "spark", ""], "new spells should fill the free slots, got %s" % [Run.slots])
	Run.open_third_slot()
	check(Run.slots[2] != "" and Run.slots[2] not in Run.slots.slice(0, 2), "the third slot should take a waiting spell")
	Run.equip(Run.slots, 0, "spark")
	check(Run.slots.slice(0, 2) == ["spark", "fire"], "moving a spell onto another should swap them, got %s" % [Run.slots])
	check(Run.offer("spell").is_empty(), "known spells should not be offered again")
	for i in 300:
		for id: String in Run.offer("boon"):
			check(Run.can_gain("boon", id), id + " should not be offered")
			Run.gain("boon", id)
	check(Run.offer("boon").is_empty(), "boons should run out at their limits")
	Run.reset()
	check(not Run.can_gain("boon", "storm") and Run.can_gain("boon", "split"), "spell boons need their spell")
