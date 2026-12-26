class_name Journey
extends Node2D
## The whole game after the title: walks through Library.PLACES, one map at a time.
## Each place runs talk, fights, an ember to shape, and then the way onward opens.

const SPAWNS := [Vector2(300, 90), Vector2(340, 215), Vector2(150, 75), Vector2(210, 235), Vector2(385, 130), Vector2(250, 60), Vector2(75, 110), Vector2(290, 250)]
const BOSS_SPAWN := Vector2(290, 150)
const SAFE_DISTANCE := 90.0
const START := Vector2(44, 156)
const GATE := Vector2(436, 184)
const VILLAGE_START := Vector2(152, 158)
## Light over the world. The interface keeps its own colours.
const LIGHT := {"oakhollow": Color(0.82, 0.82, 0.95), "hollow": Color(0.86, 0.9, 1.0), "ruins": Color(1.0, 0.9, 0.84)}
const HEART_CHANCE := 0.1
const SUPPLY_CHANCE := 0.06
const REACH := 26.0

enum Step { ARRIVE, FIGHT, PRIZE, OPEN, LEAVING, OVER }

var place: Dictionary
var fight := 0
var step := Step.ARRIVE

var _things: Array[Dictionary] = []  ## What can be talked to or opened: node, radius, verb, act.
var _near := {}
var _visit := 0  ## Goes up with every arrival, so a wait begun in an earlier one knows it is out of date.
var _busy := false  ## A menu or conversation belongs to the player right now.

@onready var world: Node2D = $World
@onready var player: Player = $World/Player
@onready var hud: Hud = $Hud
@onready var messages: Messages = $Messages
@onready var screens: Screens = $Screens
@onready var prompt: Label = $Prompt
@onready var light: CanvasModulate = $Light


func _ready() -> void:
	hud.watch(player)
	player.mana_short.connect(func() -> void:
		Sfx.play("refuse")
		messages.toast("NOT ENOUGH MANA"))
	player.supply_short.connect(func() -> void:
		Sfx.play("refuse")
		messages.toast("NO SUPPLIES LEFT"))
	player.supply_used.connect(func(id: String) -> void: messages.toast(Library.SUPPLIES[id].name))
	player.defeated.connect(_on_defeated)
	Fx.shake_strength = 1.0 if Run.shake_on else 0.0
	arrive(Run.place)


func _process(delta: float) -> void:
	if step != Step.OVER:
		Run.seconds += delta


func _physics_process(_delta: float) -> void:
	_find_near()
	if _busy or step in [Step.OVER, Step.LEAVING] or player.state == Player.State.DEFEAT:
		return
	if Input.is_action_just_pressed("pause"):
		_pause()
	elif Input.is_action_just_pressed("satchel"):
		_with_screen(screens.satchel.browse)
	elif _near and (Input.is_action_just_pressed("interact") or (player.hands_busy and Input.is_action_just_pressed("attack"))):
		_with_screen(_near.act)
	elif step == Step.OPEN and player.position.x > GATE.x - 14.0:
		leave()


# --- Places ------------------------------------------------------------------

func leave() -> void:
	step = Step.LEAVING
	player.set_physics_process(false)
	await screens.fade(1.0)
	arrive(Run.place + 1)


func arrive(index: int) -> void:
	_visit += 1
	var visit := _visit
	Run.place = index
	place = Library.PLACES[index]
	step = Step.ARRIVE
	_busy = true  # No menus while the screen is dark.
	fight = 0
	Run.save()
	_clear_world()
	var map := MapBuilder.new()
	map.map_file = "res://design/maps/%s.json" % place.map
	map.gates = [Vector2(0, START.y), Vector2(448, GATE.y)]
	world.add_child(map)
	var camera: Camera2D = $World/Player/Camera
	camera.limit_right = map.size.x
	camera.limit_bottom = map.size.y
	light.color = Color.WHITE
	for theme: String in LIGHT:
		if place.map.begins_with(theme):
			light.color = LIGHT[theme]
	$Snow.emitting = place.map.begins_with("hollow")
	$Snow.visible = $Snow.emitting
	player.position = START if place.has("fights") else VILLAGE_START
	player.facing = "right"
	player.revive()
	player.set_physics_process(true)
	camera.reset_smoothing()
	hud.place.text = place.name + ("\n" + place.part if place.has("part") else "")
	hud.hide_boss()
	hud.keys.visible = index <= 1
	if place.has("chest"):
		_add_chest(index)
	if place.map == "oakhollow":
		_add_village()
	if place.get("id", "") == "ending":
		_ending()
		return
	await screens.fade(0.0)
	if visit != _visit:
		return
	_busy = false
	if not place.has("fights"):
		await _village_talk()
		_open_way()
		return
	if not is_boss_place():  # A boss brings its own announcement.
		messages.banner(place.name, place.part)
		await _say_once(place.get("id", ""))
	await _wait(0.9)
	if visit == _visit and player.state != Player.State.DEFEAT:
		_start_fight()


func _clear_world() -> void:
	messages.clear()
	_things.clear()
	_near = {}
	player.ward = null
	for child in world.get_children():
		if child != player:
			for group: String in ["mobs", "hazards", "attacking"]:
				child.remove_from_group(group)
			child.queue_free()


## A pause in game time: it stops with the game when a screen is open.
func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


# --- Fights ------------------------------------------------------------------

func is_boss_place() -> bool:
	return place.get("fights", [""])[0] in ["K", "G"]


func _start_fight() -> void:
	step = Step.FIGHT
	Mob.max_attackers = 2 if Run.place < 7 else 3
	if is_boss_place():
		_spawn_boss()
		return
	if fight > 0:
		messages.toast("MORE ARE COMING!")
	var spots := SPAWNS.duplicate()
	# Close enough to be seen, never on top of the player.
	spots.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		return _spawn_rank(a) < _spawn_rank(b))
	var letters: String = place.fights[fight]
	for i in letters.length():
		var mob: Mob = load(Library.MOBS[letters[i]]).instantiate()
		mob.position = _free_spot(spots[i % spots.size()])
		mob.notice_range = 1000.0
		mob.leash = 1000.0
		# The same mob grows a little bolder along the road.
		mob.speed *= 1.0 + Run.place * 0.02
		mob.rest_between_attacks *= 1.0 - Run.place * 0.025
		mob.died.connect(_on_mob_died.bind(mob))
		world.add_child(mob)
		Fx.play("poof", mob, mob.position + Vector2(0, -8))


func _spawn_rank(spot: Vector2) -> float:
	var distance := spot.distance_to(player.position)
	return distance if distance > SAFE_DISTANCE else distance + 1000.0


## The nearest spot without a rock, tree or pond in it.
func _free_spot(wanted: Vector2) -> Vector2:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = CircleShape2D.new()
	query.shape.radius = 12.0
	query.collision_mask = 1
	for ring in 5:
		for turn in 8:
			var spot := (wanted + Vector2.from_angle(turn * TAU / 8.0) * ring * 18.0).clamp(Vector2(40, 60), Vector2(408, 262))
			query.transform = Transform2D(0.0, spot + Vector2(0, -4))
			if get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty():
				return spot
	return wanted


func _spawn_boss() -> void:
	var visit := _visit
	var boss: Boss = load(Library.MOBS[place.fights[0]]).instantiate()
	boss.position = BOSS_SPAWN if player.position.distance_to(BOSS_SPAWN) > SAFE_DISTANCE else Vector2(120, 150)
	boss.died.connect(_on_mob_died.bind(boss))
	world.add_child(boss)
	await _say_once(place.get("id", ""))  # With the boss in view, before the bars close in.
	hud.show_boss(boss)
	Sfx.play("roar")
	await messages.boss_intro(boss.title, "THE LAST FIGHT" if place.prize == "end" else "BOSS")
	if visit == _visit and is_instance_valid(boss):
		boss.begin()


func _on_mob_died(mob: Mob) -> void:
	Sfx.play("fall")
	if mob is Boss:
		hud.hide_boss()
		for other in get_tree().get_nodes_in_group("mobs") + get_tree().get_nodes_in_group("hazards"):
			if other is Node2D and other != mob:
				Fx.play("poof", other, other.position + Vector2(0, -8))
				other.remove_from_group("mobs")
				other.queue_free()
	else:
		_drop_from(mob)
	# Several mobs can fall together, so only the first report counts.
	if step != Step.FIGHT or not get_tree().get_nodes_in_group("mobs").is_empty() or player.state == Player.State.DEFEAT:
		return
	step = Step.PRIZE
	fight += 1
	var visit := _visit
	if fight < place.fights.size():
		await _wait(1.3)
		if visit == _visit and player.state != Player.State.DEFEAT:
			player.heal(1 + int(Run.stat("breath")))
			_start_fight()
	elif place.prize == "end":
		_free_bram(mob.position)
	else:
		_drop_ember(mob.position)


func _drop_from(mob: Mob) -> void:
	var roll := randf()
	var heart := HEART_CHANCE + Run.stat("luck")
	if roll > heart + SUPPLY_CHANCE:
		return
	var pickup := Pickup.new()
	if roll > heart:
		pickup.supply = ["honey", "dew", "flask"].pick_random()
	pickup.position = mob.position
	world.add_child.call_deferred(pickup)


# --- Rewards -----------------------------------------------------------------

func _drop_ember(at: Vector2) -> void:
	var ember := AnimatedSprite2D.new()
	ember.sprite_frames = load("res://assets/effects/ember.tres")
	ember.offset = Vector2(0, -12)
	ember.position = _free_spot(at)
	ember.play()
	world.add_child.call_deferred(ember)
	Sfx.play("gain")
	messages.toast("AN EMBER! TAKE IT", 3.0)
	_things.append({"node": ember, "radius": 16.0, "verb": "", "act": _take_ember.bind(ember)})


func _take_ember(ember: Node2D) -> void:
	_forget(ember)
	ember.queue_free()
	Fx.play("sparkle", player, player.global_position + Player.BODY_CENTRE)
	await _choose(place.prize, "A NEW SPELL WAKES" if place.prize == "spell" else "SHAPE THE EMBER")
	if place.get("id", "") == "king":
		await _say_once("king_won")
	_open_way()


func _choose(kind: String, title: String) -> void:
	var ids: Array = Run.offer(kind)
	if ids.is_empty():
		player.heal(player.max_health)
		return
	var id: String = await screens.choice.choose(title, kind, ids)
	Run.gain(kind, id)
	if kind == "boon" and Library.BOONS[id].stats.has("hearts"):
		player.heal(1)
	# With every slot taken, a new thing would sit unnoticed in the bag.
	if (kind == "spell" and id not in Run.slots) or (kind == "charm" and id not in Run.worn):
		await screens.satchel.browse(0 if kind == "spell" else 1)


func _add_chest(index: int) -> void:
	var key := "chest_%d" % index
	var chest := _add_prop("chest_open" if key in Run.gifts else "chest", Vector2(place.chest.at[0], place.chest.at[1]), Vector2(20, 8))
	if key not in Run.gifts:
		_things.append({"node": chest, "radius": REACH, "verb": "OPEN", "act": _open_chest.bind(chest, key)})


func _open_chest(chest: Sprite2D, key: String) -> void:
	_forget(chest)
	Run.gifts.append(key)
	chest.texture = load("res://assets/sprites/chest_open.png")
	Fx.play("sparkle", chest, chest.position + Vector2(0, -12))
	if place.chest.has("charm"):
		await _choose("charm", "INSIDE THE CHEST")
	else:
		var id: String = place.chest.supply
		Run.gain("supply", id)
		Sfx.play("gain")
		messages.toast("FOUND %s: PRESS %s TO USE" % [Library.SUPPLIES[id].name, Keys.label("item")], 2.5)


func _open_way() -> void:
	step = Step.OPEN
	if place.has("fights"):
		messages.toast("THE ROAD EAST IS OPEN", 2.5)
	var arrow := AnimatedSprite2D.new()
	arrow.sprite_frames = load("res://assets/effects/arrow_on.tres")
	arrow.position = GATE + Vector2(-20, -8)
	arrow.z_index = 8
	arrow.play()
	world.add_child(arrow)


# --- Talking -----------------------------------------------------------------

func _find_near() -> void:
	_near = {}
	var best := 9999.0
	for thing in _things:
		var distance: float = thing.node.position.distance_to(player.position)
		if distance < thing.radius and distance < best:
			best = distance
			_near = thing
	var calm := get_tree().get_nodes_in_group("mobs").is_empty()
	player.hands_busy = not _near.is_empty() and calm
	prompt.visible = not _near.is_empty() and _near.verb != "" and not _busy
	if prompt.visible:
		prompt.text = "%s %s" % [Keys.label("attack" if calm else "interact"), _near.verb]
		prompt.position = _near.node.position + Vector2(-60, 3)
	# An ember needs no button.
	if _near and _near.verb == "" and not _busy and player.state in [Player.State.MOVE, Player.State.ROLL]:
		_with_screen(_near.act)


func _with_screen(act: Callable) -> void:
	_busy = true
	await act.call()
	await _release()


## The press that closed a screen is still new for a moment: let it pass, or it opens the next one.
func _release() -> void:
	player.hush()
	for i in 3:
		await get_tree().physics_frame
	_busy = false


func _forget(node: Node) -> void:
	_things = _things.filter(func(thing: Dictionary) -> bool: return thing.node != node)


func _say_once(id: String) -> void:
	if not Library.TALK.has(id) or "talk_" + id in Run.gifts:
		return
	Run.gifts.append("talk_" + id)
	await _with_screen(screens.dialogue.talk.bind(Library.TALK[id]))


# --- Oakhollow ---------------------------------------------------------------

func _add_village() -> void:
	var ending: bool = place.id == "ending"
	var maren := _add_person("maren", Vector2(180, 146))
	var pip := _add_person("pip", Vector2(330, 172))
	if ending:
		pip.position = Vector2(254, 158)
		return
	_things.append({"node": maren, "radius": REACH, "verb": "TALK", "act": func() -> void: await screens.dialogue.talk(Library.TALK["maren_" + place.id])})
	_things.append({"node": pip, "radius": REACH, "verb": "TALK", "act": _ask_pip.bind(pip)})
	if "pip_" + place.id not in Run.gifts:
		var mark := Label.new()
		mark.name = "Mark"
		mark.text = "!"
		mark.position = Vector2(-2, -44)
		mark.add_theme_font_override("font", Screen.BANNER)
		mark.add_theme_font_size_override("font_size", Screen.BANNER.fixed_size)
		pip.add_child(mark)


func _ask_pip(pip: Node2D) -> void:
	var gift := "pip_" + str(place.id)
	if gift in Run.gifts:
		await screens.dialogue.talk(Library.TALK.pip_done)
		return
	await screens.dialogue.talk(Library.TALK[gift])
	Run.gifts.append(gift)
	pip.get_node("Mark").queue_free()
	await _choose("charm", "PICK A CHARM")


func _village_talk() -> void:
	await _wait(0.4)
	if place.id == "home":
		await _say_once("opening")
	elif "talk_halfway" not in Run.gifts:
		await _say_once("halfway")
		Run.open_third_slot()
		messages.toast("THIRD SPELL SLOT OPEN: %s" % Keys.label("spell3"), 3.0)
		Sfx.play("gain")


func _add_person(who: String, at: Vector2) -> AnimatedSprite2D:
	var person := AnimatedSprite2D.new()
	person.sprite_frames = load("res://assets/characters/%s.tres" % who)
	person.position = at
	person.offset = Vector2(0, -14)
	person.play("idle_down")
	world.add_child(person)
	return person


func _add_prop(art: String, at: Vector2, solid: Vector2) -> Sprite2D:
	var prop := Sprite2D.new()
	prop.texture = load("res://assets/sprites/%s.png" % art)
	prop.position = at
	prop.offset = Vector2(0, -prop.texture.get_height() / 2.0)
	world.add_child(prop)
	if solid:
		var body := StaticBody2D.new()
		var shape := CollisionShape2D.new()
		shape.shape = RectangleShape2D.new()
		shape.shape.size = solid
		shape.position = Vector2(0, -solid.y / 2.0)
		body.add_child(shape)
		prop.add_child(body)
	return prop


# --- Endings -----------------------------------------------------------------

## The guardian does not die: the fire leaves him and he sits up, cooled.
func _free_bram(at: Vector2) -> void:
	_add_bram(at)
	await _wait(1.4)
	await _say_once("bram_won")
	leave()


func _add_bram(at: Vector2) -> AnimatedSprite2D:
	var bram := AnimatedSprite2D.new()
	bram.sprite_frames = load("res://assets/characters/bram.tres")
	bram.position = at
	bram.offset = Vector2(0, -42)
	bram.play("idle_left")
	world.add_child.call_deferred(bram)
	return bram


func _ending() -> void:
	_busy = true
	_add_bram(Vector2(300, 184))
	light.color = Color(0.5, 0.5, 0.74)  # Night, so that the lanterns matter.
	player.position = Vector2(216, 178)
	player.facing = "up"
	player.set_physics_process(false)
	player.sprite.play("idle_up")
	($World/Player/Camera as Camera2D).reset_smoothing()
	hud.hide()
	await screens.fade(0.0)
	await _wait(0.8)
	await _say_once("ending")
	await _wait(0.4)
	# The great lantern first, then one for every door.
	_light_lantern("lantern_dark_lit", Vector2(216, 151))
	for at: Vector2 in [Vector2(118, 108), Vector2(278, 100), Vector2(172, 240), Vector2(336, 246), Vector2(150, 196), Vector2(284, 196)]:
		await _wait(0.45)
		_light_lantern("lantern_small", at)
	await _wait(1.6)
	step = Step.OVER
	Run.erase_save()
	messages.game_cleared("TIME %d:%02d   DEFEATS %d\nTHE EMBERHEART BURNS IN EVERY WINDOW" % [int(Run.seconds) / 60, int(Run.seconds) % 60, Run.defeats], "PRESS %s" % Keys.label("attack"))
	await messages.confirmed
	get_tree().change_scene_to_file("res://scenes/title.tscn")


func _light_lantern(art: String, at: Vector2) -> void:
	var lantern := _add_prop(art, at, Vector2.ZERO)
	var glow := PointLight2D.new()
	glow.texture = _glow_texture()
	glow.color = Color("f0c048")
	glow.energy = 0.7
	glow.position = Vector2(0, -18)
	glow.texture_scale = 2.0 if art == "lantern_dark_lit" else 1.0
	lantern.add_child(glow)
	Fx.play("sparkle", lantern, at + Vector2(0, -18))
	Fx.flash(lantern, 0.12)
	Sfx.play("heal")


## A round light in three steps, to suit the pixel art.
func _glow_texture() -> GradientTexture2D:
	var shades := Gradient.new()
	shades.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	shades.offsets = PackedFloat32Array([0.0, 0.35, 0.65, 0.98])
	shades.colors = PackedColorArray([Color(0.8, 0.8, 0.8), Color(0.5, 0.5, 0.5), Color(0.25, 0.25, 0.25), Color(0, 0, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = shades
	texture.width = 96
	texture.height = 96
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


func _on_defeated() -> void:
	var visit := _visit
	step = Step.OVER
	Run.defeats += 1
	messages.game_over("%s %s" % [place.name, place.get("part", "")], "PRESS %s TO TRY THIS PLACE AGAIN" % Keys.label("attack"))
	await messages.confirmed
	if visit == _visit:
		arrive(Run.place)


func _pause() -> void:
	_busy = true
	var at := 0
	while true:
		var options := ["CONTINUE", "SATCHEL", "SHAKE: " + ("ON" if Run.shake_on else "OFF"), "SOUND: " + ("ON" if Run.sound_on else "OFF"), "QUIT TO TITLE"]
		var pick: String = await screens.menu.pick(options, at)
		at = maxi(options.find(pick), 0)
		if at == 1:
			await screens.satchel.browse()
			break
		elif at == 2:
			Run.shake_on = not Run.shake_on
			Fx.shake_strength = 1.0 if Run.shake_on else 0.0
		elif at == 3:
			Run.sound_on = not Run.sound_on
		elif at == 4:
			get_tree().change_scene_to_file("res://scenes/title.tscn")
			return
		else:
			break
	await _release()
