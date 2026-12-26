class_name Player
extends CharacterBody2D
## Top-down hero: walk, a three-strike sword chain, dodge roll and fire bolt.
## The animation is the clock: hits, invulnerability and casting follow sprite frames.

signal hit_landed(target: Node)
signal health_changed(health: int, max_health: int)
signal mana_changed(mana: float, max_mana: float)
## A spell was asked for without enough mana, or a supply without having one.
signal mana_short
signal supply_short
signal supply_used(id: String)
signal defeated

enum State { MOVE, ATTACK, ROLL, CAST, HURT, DEFEAT }

const FACING_VECTORS := {"down": Vector2.DOWN, "up": Vector2.UP, "left": Vector2.LEFT, "right": Vector2.RIGHT}
## Falling slash, rising backhand, then a committed thrust.
const STRIKES := [
	{"animation": "attack1_", "damage": 1, "force": 110.0, "lunge": 60.0, "reach": 17.0, "heavy": false},
	{"animation": "attack2_", "damage": 1, "force": 110.0, "lunge": 70.0, "reach": 17.0, "heavy": false},
	{"animation": "attack3_", "damage": 2, "force": 260.0, "lunge": 170.0, "reach": 24.0, "heavy": true},
]
const STRIKE_ACTIVE_FRAMES := [1, 2]
const STRIKE_CANCEL_FRAME := 3  ## From here a roll, spell or the next strike may follow.
const ROLL_SAFE_LAST_FRAME := 3
const ROLL_RISE_FRAME := 5
const CAST_RELEASE_FRAME := 1
const HOLD_TIME := 0.2  ## Longer than a tap: holding the button keeps the chain going.
const BODY_CENTRE := Vector2(0, -10)
const SPELL_ACTIONS: Array[StringName] = [&"spell", &"spell2", &"spell3"]
const CRESCENT := "res://scenes/combat/crescent.tscn"  ## Loaded when used: its script names this one.
const CINDERS := preload("res://scenes/combat/fire_patch.tscn")

@export var max_health := 6
@export_group("Walk")
@export_group("Walk")
@export var speed := 100.0
@export var acceleration := 1000.0
@export var friction := 800.0
## Ground speed at which the walk animation's stride looks right at normal playback.
@export var stride_speed := 54.0
@export_group("Attack")
@export var chain_grace := 0.35
## How near a mob must be for a strike to turn towards it when no direction is held.
@export var aim_assist_range := 44.0
@export_group("Roll")
@export var roll_distance := 62.0
@export_group("Spell")
@export var max_mana := 100.0
## Mana per second, after a short pause that follows each cast.
@export var mana_recharge := 10.0
@export var mana_pause := 0.8
@export_group("Hurt")
@export var safe_time := 0.9
@export_group("Input")
@export var buffer_time := 0.15

var state := State.MOVE
var facing := "down"
var health := 6
var mana := 100.0
## Set while talking or opening is possible: the attack button does that instead.
var hands_busy := false
var ward: Ward = null
var invulnerable: bool:
	get:
		return _safe_left > 0.0 or state == State.DEFEAT or (state == State.ROLL and sprite.frame <= ROLL_SAFE_LAST_FRAME)

var _buffered := &""
var _buffer_left := 0.0
var _attack_held := 0.0
var _deaf_left := 0.0
var _strike := 0
var _chain_left := 0.0
var _already_hit: Array[Node] = []
var _roll_direction := Vector2.DOWN
var _roll_elapsed := 0.0
var _roll_duration := 0.0
var _spell_wait := 0.0
var _spell := "fire"
var _base := {}
var _cinders := 0
var _mana_wait := 0.0
var _spell_released := false
var _crescent_thrown := false
var _safe_left := 0.0

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var hitbox: Area2D = $Hitbox
@onready var hurtbox: Hurtbox = $Hurtbox


func _ready() -> void:
	_base = {"health": max_health, "mana": max_mana, "flow": mana_recharge, "speed": speed, "roll": roll_distance}
	Run.changed.connect(refresh)
	refresh()
	health = max_health
	mana = max_mana
	add_to_group("player")
	sprite.animation_finished.connect(_on_animation_finished)
	hurtbox.hurt.connect(_on_hurt)


func _physics_process(delta: float) -> void:
	_spell_wait -= delta
	_safe_left -= delta
	sprite.visible = _safe_left <= 0.0 or state == State.HURT or fmod(_safe_left, 0.16) < 0.1
	_recharge(delta)
	_read_buttons(delta)
	match state:
		State.MOVE:
			_move(delta)
		State.ATTACK:
			_attack(delta)
		State.ROLL:
			_roll(delta)
		State.CAST:
			_cast(delta)
		State.HURT, State.DEFEAT:
			velocity = velocity.move_toward(Vector2.ZERO, friction * delta)
			move_and_slide()


## Works out everything that boons and charms change.
func refresh() -> void:
	max_health = maxi(_base.health + int(Run.stat("hearts")), 2)
	max_mana = _base.mana + Run.stat("mana")
	mana_recharge = _base.flow * (1.0 + Run.stat("flow"))
	speed = _base.speed * (1.0 + Run.stat("speed"))
	roll_distance = _base.roll * (1.0 + Run.stat("roll"))
	health = mini(health, max_health)
	mana = minf(mana, max_mana)
	var wide := 1.0 + Run.stat("reach")
	($Hitbox/Shape as CollisionShape2D).scale = Vector2(wide, wide)
	health_changed.emit(health, max_health)
	mana_changed.emit(mana, max_mana)


## Ignore buttons briefly, so the press that closed a screen is not also an attack.
func hush(seconds := 0.25) -> void:
	_deaf_left = seconds
	_buffered = &""
	_attack_held = 0.0


func restore_mana(amount: float) -> void:
	mana = minf(mana + amount, max_mana)
	mana_changed.emit(mana, max_mana)


func revive() -> void:
	health = max_health
	mana = max_mana
	health_changed.emit(health, max_health)
	mana_changed.emit(mana, max_mana)
	_safe_left = safe_time
	velocity = Vector2.ZERO
	_deaf_left = 0.25  # The press that chose "retry" is not also an attack.
	_change_state(State.MOVE)


func heal(amount: int) -> void:
	health = mini(health + amount, max_health)
	health_changed.emit(health, max_health)


func _recharge(delta: float) -> void:
	_mana_wait -= delta
	if _mana_wait <= 0.0 and mana < max_mana and state != State.DEFEAT:
		mana = minf(mana + mana_recharge * delta, max_mana)
		mana_changed.emit(mana, max_mana)


# --- Input -------------------------------------------------------------------

## Remembers a press briefly, so one made slightly early still counts.
## During a strike it is kept until used: any press queues the next move.
func _read_buttons(delta: float) -> void:
	_deaf_left -= delta
	if _deaf_left > 0.0:
		_buffered = &""
		return
	if state != State.ATTACK:
		_buffer_left -= delta
	if _buffer_left <= 0.0:
		_buffered = &""
	_attack_held = _attack_held + delta if Input.is_action_pressed(&"attack") and not hands_busy else 0.0
	for action: StringName in [&"attack", &"spell", &"spell2", &"spell3", &"item", &"roll"]:
		if Input.is_action_just_pressed(action) and not (hands_busy and action == &"attack"):
			_buffered = action
			_buffer_left = buffer_time


func _take_buffered(action: StringName) -> bool:
	if _buffered != action:
		return false
	_buffered = &""
	return true


func _wants_attack() -> bool:
	return _take_buffered(&"attack") or (_buffered == &"" and _attack_held > HOLD_TIME)


func _input_direction() -> Vector2:
	return Input.get_vector("move_left", "move_right", "move_up", "move_down")


# --- States ------------------------------------------------------------------

func _change_state(next: State) -> void:
	state = next
	sprite.speed_scale = 1.0
	match next:
		State.MOVE:
			_chain_left = chain_grace
		State.ATTACK:
			_already_hit.clear()
			_aim()
			_crescent_thrown = false
			sprite.speed_scale = 1.0 + Run.stat("quick")
			Sfx.play("swing")
			hitbox.position = FACING_VECTORS[facing] * STRIKES[_strike].reach + Vector2(0, -8)
			sprite.play(STRIKES[_strike].animation + facing)
		State.ROLL:
			_strike = 0
			var direction := _input_direction()
			_roll_direction = direction.normalized() if direction else FACING_VECTORS[facing]
			_face(_roll_direction)
			_roll_elapsed = 0.0
			_cinders = 3 if Run.stat("cinder") else 0
			Sfx.play("roll")
			sprite.play("roll_" + facing)
			_roll_duration = _time_until_frame(ROLL_RISE_FRAME)
			Fx.play("dust", self, global_position, 0.0, 0, true)
		State.CAST:
			_strike = 0
			_aim()
			_spell_wait = Library.SPELLS[_spell].wait
			_pay(Library.SPELLS[_spell].cost)
			_mana_wait = mana_pause
			mana_changed.emit(mana, max_mana)
			_spell_released = false
			sprite.play("cast_" + facing)
			Fx.play(Library.SPELLS[_spell].gather, self, _hand_position())
		State.HURT:
			_strike = 0
			_buffered = &""
			sprite.play("hurt_" + facing)
		State.DEFEAT:
			sprite.play("defeat_" + facing)


## Starts a buffered action if there is one. Returns whether it did.
func _try_escape_actions() -> bool:
	if _take_buffered(&"roll"):
		_change_state(State.ROLL)
		return true
	if _take_buffered(&"item"):
		_use_supply()
		return false
	if _spell_wait > 0.0:
		return false
	for slot in Run.slot_count:
		if not Run.slots[slot] or not _take_buffered(SPELL_ACTIONS[slot]):
			continue
		if not can_pay(Library.SPELLS[Run.slots[slot]].cost):
			mana_short.emit()  # Say why nothing happened, or the button feels broken.
			return false
		_spell = Run.slots[slot]
		_change_state(State.CAST)
		return true
	return false


## Blood Ink lets a heart stand in for mana, but never the last one.
func can_pay(cost: float) -> bool:
	return mana >= cost or (Run.stat("ink") > 0.0 and health > 1)


func _pay(cost: float) -> void:
	if mana >= cost:
		mana -= cost
	else:
		health -= 1
		health_changed.emit(health, max_health)


func _use_supply() -> void:
	var id: String = Run.take_supply()
	match id:
		"":
			supply_short.emit()
			return
		"honey":
			heal(3)
			Fx.play("sparkle", self, global_position + BODY_CENTRE)
		"dew":
			restore_mana(max_mana)
			Fx.play("frost_gather", self, global_position + BODY_CENTRE)
		"flask":
			Fx.play("fire_burst", self, global_position + BODY_CENTRE)
			Fx.shake(0.8)
			Sfx.play("heavy")
			blast(60.0, 3)
	if id != "flask":
		Sfx.play("heal")
	supply_used.emit(id)


## Hurts everything around the hero.
func blast(reach: float, damage: int, chill := 0.0) -> void:
	for mob: Mob in get_tree().get_nodes_in_group("mobs"):
		var offset := mob.global_position - global_position
		if Vector2(offset.x, offset.y * 1.5).length() <= reach and mob.hurtbox.monitorable:
			mob.hurtbox.take_hit(Hit.new(damage, offset.normalized(), 200.0, true, chill))


func _move(delta: float) -> void:
	_chain_left -= delta
	if _chain_left <= 0.0:
		_strike = 0
	if _try_escape_actions():
		return
	var direction := _input_direction()
	_face(direction)
	if _wants_attack():
		return _change_state(State.ATTACK)
	var rate := friction if direction.is_zero_approx() else acceleration
	velocity = velocity.move_toward(direction * speed, rate * delta)
	move_and_slide()
	var ground_speed := get_real_velocity().length()
	var walking := not direction.is_zero_approx() and ground_speed > 5.0
	sprite.speed_scale = maxf(ground_speed / stride_speed, 0.6) if walking else 1.0
	sprite.play(("walk_" if walking else "idle_") + facing)


func _attack(delta: float) -> void:
	var strike: Dictionary = STRIKES[_strike]
	if sprite.frame >= STRIKE_CANCEL_FRAME:
		if _try_escape_actions():
			return
		# The finisher must play out: that is its cost.
		if not strike.heavy and _wants_attack():
			_strike += 1
			return _change_state(State.ATTACK)
	if sprite.frame == STRIKE_ACTIVE_FRAMES[0]:
		velocity = FACING_VECTORS[facing] * strike.lunge
	else:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)
	move_and_slide()
	if sprite.frame in STRIKE_ACTIVE_FRAMES:
		if strike.heavy and not _crescent_thrown and Run.stat("crescent"):
			_crescent_thrown = true
			var wave := (load(CRESCENT) as PackedScene).instantiate() as Wave
			get_parent().add_child(wave)
			wave.launch(_hand_position(), FACING_VECTORS[facing])
		for area in hitbox.get_overlapping_areas():
			if area is Hurtbox and area not in _already_hit:
				_already_hit.append(area)
				var hit := Hit.new(_strike_damage(strike, area.get_parent()), FACING_VECTORS[facing], strike.force, strike.heavy)
				area.take_hit(hit)
				Fx.impact(self, area.global_position.lerp(hitbox.global_position, 0.4), hit)
				if Run.stat("siphon"):
					restore_mana(Run.stat("siphon"))
				Sfx.play("heavy" if hit.heavy else "hit")
				hit_landed.emit(area)


func _strike_damage(strike: Dictionary, target: Node) -> int:
	var damage: int = strike.damage + int(Run.stat("sword"))
	if strike.heavy:
		damage += int(Run.stat("finisher"))
	if target is Mob and target.is_cold():
		damage += int(Run.stat("shatter"))
	return damage


func _roll(delta: float) -> void:
	if _roll_elapsed < _roll_duration:
		# Fast at first, easing to 40%. Dividing by the average (0.7) keeps the total distance exact.
		var ease_out := 1.0 - 0.6 * (_roll_elapsed + delta * 0.5) / _roll_duration
		velocity = _roll_direction * roll_distance / _roll_duration * ease_out / 0.7
		_roll_elapsed += delta
		if _cinders and _roll_elapsed > _roll_duration * (3 - _cinders) / 3.0:
			_cinders -= 1
			var patch := CINDERS.instantiate() as Node2D
			patch.burn_time = 1.3
			patch.position = position
			get_parent().add_child(patch)
	else:
		velocity = Vector2.ZERO  # Feet planted while rising, so roll_distance is the true distance.
	move_and_slide()


func _cast(delta: float) -> void:
	if sprite.frame >= CAST_RELEASE_FRAME and not _spell_released:
		_spell_released = true
		var magic: Node2D = load(Library.SPELLS[_spell].scene).instantiate()
		get_parent().add_child(magic)
		magic.cast(self, _hand_position(), _spell_direction())
		Sfx.play(_spell)
		velocity = -FACING_VECTORS[facing] * 50.0
		Fx.shake(0.3)
	velocity = velocity.move_toward(Vector2.ZERO, friction * 0.5 * delta)
	move_and_slide()


func _on_animation_finished() -> void:
	match state:
		State.ATTACK:
			_strike = (_strike + 1) % STRIKES.size()
			_change_state(State.MOVE)
		State.ROLL, State.CAST, State.HURT:
			_change_state(State.MOVE)
		State.DEFEAT:
			defeated.emit()


func _on_hurt(hit: Hit) -> void:
	if invulnerable:
		return
	if is_instance_valid(ward):
		ward.shatter()
		_safe_left = safe_time * 0.7
		return
	if hit.source is Mob and Run.stat("thorns"):
		(hit.source as Mob).hurtbox.take_hit(Hit.new(int(Run.stat("thorns")), -hit.direction, 120.0, true))
	health = maxi(health - hit.damage, 0)
	health_changed.emit(health, max_health)
	velocity = hit.direction * hit.force
	_safe_left = safe_time
	if state == State.CAST and not _spell_released:
		restore_mana(Library.SPELLS[_spell].cost)  # Losing the spell and its mana to one blow is too much.
	Fx.freeze(0.07)
	Fx.shake(0.7)
	Sfx.play("hurt")
	_change_state(State.HURT if health > 0 else State.DEFEAT)


# --- Aiming ------------------------------------------------------------------

## Faces the held direction or, if none is held, a near mob that is roughly ahead.
func _aim() -> void:
	var direction := _input_direction()
	if direction:
		return _face(direction)
	var mob := _nearest_mob(aim_assist_range)
	if mob:
		_face(mob.global_position - global_position)


func _nearest_mob(within: float) -> Node2D:
	var best: Node2D = null
	for mob: Node2D in get_tree().get_nodes_in_group("mobs"):
		var offset := mob.global_position - global_position
		if offset.length() < within and offset.normalized().dot(FACING_VECTORS[facing]) > -0.2:
			best = mob
			within = offset.length()
	return best


## Spells bend towards a mob in front, since four directions alone would mostly miss.
func _spell_direction() -> Vector2:
	var ahead: Vector2 = FACING_VECTORS[facing]
	var mob := _nearest_mob(150.0)
	if mob:
		var offset := mob.global_position + BODY_CENTRE - _hand_position()
		if absf(ahead.angle_to(offset)) < deg_to_rad(40.0):
			return offset.normalized()
	return ahead


func _hand_position() -> Vector2:
	return global_position + BODY_CENTRE + FACING_VECTORS[facing] * 12.0


func _time_until_frame(last: int) -> float:
	var frames := sprite.sprite_frames
	var total := 0.0
	for i in last:
		total += frames.get_frame_duration(sprite.animation, i)
	return total / frames.get_animation_speed(sprite.animation)


func _face(direction: Vector2) -> void:
	if direction.is_zero_approx():
		return
	# On a diagonal, keep the current facing if it still fits, so the hero doesn't flicker.
	var fits: bool = direction.dot(FACING_VECTORS[facing]) > 0.1
	if fits and absf(absf(direction.x) - absf(direction.y)) < 0.3:
		return
	if absf(direction.x) > absf(direction.y):
		facing = "right" if direction.x > 0.0 else "left"
	else:
		facing = "down" if direction.y > 0.0 else "up"
