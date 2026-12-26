class_name Mob
extends CharacterBody2D
## A simple, readable enemy: wander, notice, approach, wind up, strike, recover.
## Each kind is a scene with its own numbers and art.

signal died

enum State { WANDER, NOTICE, APPROACH, WINDUP, STRIKE, RECOVER, HURT, DEAD }
enum Attack { LUNGE, SPIT, CHARGE }

const COLD_PACE := 0.45
const COLD_TINT := Color(0.55, 0.8, 1.25)

## Shared by all mobs, so the player never faces a wall of simultaneous attacks.
static var max_attackers := 2

@export var attack := Attack.LUNGE
@export var max_health := 3
@export var damage := 1
## Heavy mobs shrug off light hits: only a finisher interrupts them.
@export var heavy := false
@export_group("Movement")
@export var speed := 34.0
@export var notice_range := 95.0
@export var leash := 170.0
## Sideways drift while approaching. Makes flyers harder to line up.
@export var weave := 0.0
## Backs off between attacks instead of circling.
@export var hit_and_run := false
@export_group("Attack")
@export var strike_range := 48.0
## Spitters back away when the player is nearer than this.
@export var keep_away := 0.0
@export var lunge_speed := 190.0
@export var rest_between_attacks := 0.9
@export var projectile: PackedScene
@export var shots := 1
@export var shot_spread_degrees := 40.0
## Strikes again straight after the first, this many times in all.
@export var strikes_in_a_row := 1
@export var charge_time := 0.95

var state := State.WANDER
var health := 3

var _home := Vector2.ZERO
var _wander := Vector2.ZERO
var _aim := Vector2.LEFT
var _timer := 0.0
var _rest := 0.0
var _struck := false
var _circling := 1.0
var _strikes_left := 0
var _age := 0.0
var _detour := -1.0
var _way_round := Vector2.ZERO
var _going_home := false  ## Gave up the chase: ignores the player until it is back.
var _cold := 0.0

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var bite: Area2D = $Bite


func _ready() -> void:
	health = max_health
	_home = global_position
	# Start out of step, so a group doesn't move in unison.
	_timer = randf_range(0.2, 1.5)
	_rest = randf_range(0.0, 0.6)
	_circling = [-1.0, 1.0].pick_random()
	add_to_group("mobs")
	hurtbox.hurt.connect(_on_hurt)
	sprite.animation_finished.connect(_on_animation_finished)
	_play("idle")
	sprite.frame = randi() % 4


func _physics_process(real_delta: float) -> void:
	var pace := _feel_cold(real_delta)
	var delta := real_delta * pace
	_timer -= delta
	_rest -= delta
	_age += delta
	var target := _target()
	match state:
		State.WANDER:
			_do_wander(delta, target)
		State.NOTICE:
			_steer(Vector2.ZERO, delta)
			if _timer <= 0.0:
				_enter(State.APPROACH)
		State.APPROACH:
			_do_approach(delta, target)
		State.WINDUP:
			_steer(Vector2.ZERO, delta)
			# Keep aiming until the rear-up, then commit: a late sidestep must work.
			if target and sprite.frame < 3:
				_look(target.global_position - global_position)
		State.STRIKE:
			if attack != Attack.SPIT:
				_do_bite()
			if attack == Attack.CHARGE:
				_do_charge()
		_:
			velocity = velocity.move_toward(Vector2.ZERO, 500.0 * delta)
	velocity *= pace
	move_and_slide()
	velocity /= pace


## Counts the chill down. Returns how fast this mob lives: 1 is normal.
func _feel_cold(delta: float) -> float:
	_cold -= delta
	var pace := COLD_PACE if is_cold() else 1.0
	sprite.speed_scale = pace
	sprite.modulate = COLD_TINT if is_cold() else Color.WHITE
	return pace


func is_cold() -> bool:
	return _cold > 0.0


func _enter(next: State) -> void:
	if next == State.WINDUP and state != State.STRIKE:
		_strikes_left = strikes_in_a_row
	state = next
	if next == State.WINDUP:
		add_to_group("attacking")
	elif next != State.STRIKE and is_in_group("attacking"):
		remove_from_group("attacking")
	match next:
		State.WANDER:
			_timer = 0.0
		State.NOTICE:
			_timer = randf_range(0.25, 0.45)
			_play("idle")
			Fx.play("alert", self, global_position + Vector2(0, -26))
		State.WINDUP:
			_play("windup")
		State.STRIKE:
			_struck = false
			_strikes_left -= 1
			_timer = charge_time
			_play("strike")
			if attack != Attack.SPIT:
				velocity = _aim * lunge_speed
				Fx.play("dust", self, global_position, 0.0, 0, true)
			else:
				_spit()
		State.RECOVER:
			_rest = rest_between_attacks * randf_range(0.8, 1.3)
			_play("recover")
		State.HURT:
			_play("hurt")
		State.DEAD:
			remove_from_group("mobs")
			hurtbox.set_deferred("monitorable", false)
			_play("defeat")


func _do_wander(delta: float, target: Node2D) -> void:
	if global_position.distance_to(_home) <= 40.0:
		_going_home = false
	if target and not _going_home and global_position.distance_to(target.global_position) < notice_range and _home.distance_to(target.global_position) < leash:
		_look(target.global_position - global_position)
		return _enter(State.NOTICE)
	if _timer <= 0.0:
		var from_home := _home - global_position
		if from_home.length() > 40.0:
			_wander = from_home.normalized()
		else:
			_wander = Vector2.from_angle(randf() * TAU) if randf() < 0.6 else Vector2.ZERO
		_timer = randf_range(0.7, 1.6)
	_steer(_wander * speed * 0.6, delta)
	if _wander:
		_look(_wander)
	_play("move" if _wander else "idle")


func _do_approach(delta: float, target: Node2D) -> void:
	if not target or _home.distance_to(global_position) > leash:
		_going_home = true
		return _enter(State.WANDER)
	var offset := target.global_position - global_position
	var distance := offset.length()
	if distance > notice_range * 1.8:
		return _enter(State.WANDER)
	_look(offset)
	var heading := offset.normalized()
	var may_attack := _rest <= 0.0 and get_tree().get_nodes_in_group("attacking").size() < max_attackers
	# Out of view it keeps coming closer, because it may only attack where the player can see it.
	if distance < strike_range and _on_screen():
		if may_attack:
			return _enter(State.WINDUP)
		# Waiting for a turn: circle instead of crowding, and turn back at obstacles.
		if is_on_wall() and _timer <= 0.0:
			_circling = -_circling
			_timer = 0.5
		heading = -heading if hit_and_run and distance < strike_range * 0.9 else heading.orthogonal() * _circling * 0.7
	if distance < keep_away and _on_screen():
		heading = -offset.normalized()
	# Something solid in the way: slip along it for a moment instead of pushing at it.
	if is_on_wall() and _detour <= -0.4:
		_detour = 0.6
		_way_round = get_wall_normal().orthogonal() * (1.0 if randf() < 0.5 else -1.0)
	_detour -= delta
	if _detour > 0.0:
		heading = _way_round
	heading += offset.normalized().orthogonal() * sin(_age * 5.0) * weave
	_steer((heading + _separation()).limit_length(1.0) * speed, delta)
	_play("move")


## Runs straight until time is up or something solid stops it.
func _do_charge() -> void:
	velocity = _aim * lunge_speed
	if is_on_wall():
		Fx.shake(0.6)
		Fx.play("dust", self, global_position + _aim * 14.0)
		_rest = 0.0
		_enter(State.RECOVER)
	elif _timer <= 0.0:
		_enter(State.RECOVER)


func _do_bite() -> void:
	if _struck:
		return
	for area in bite.get_overlapping_areas():
		if area is Hurtbox:
			_struck = true
			var hit := Hit.new(damage, _aim, 170.0 if attack == Attack.LUNGE else 260.0)
			hit.source = self
			area.take_hit(hit)


func _spit() -> void:
	fire_fan(projectile, _aim, shots, shot_spread_degrees, Vector2(signf(_aim.x) * 10.0, -9.0))


## An odd count aims one shot at the player; an even count leaves a gap there.
func fire_fan(scene: PackedScene, toward: Vector2, count: int, spread_degrees: float, from := Vector2.ZERO) -> void:
	for i in count:
		var share := (float(i) / (count - 1) - 0.5) if count > 1 else 0.0
		var shot := scene.instantiate() as Projectile
		shot.damage = damage
		get_parent().add_child(shot)
		shot.launch(global_position + from, toward.rotated(deg_to_rad(spread_degrees * share)))


func _on_animation_finished() -> void:
	match state:
		State.WINDUP:
			_enter(State.STRIKE)
		State.STRIKE:
			var target := _target()
			if _strikes_left > 0 and target:
				_look(target.global_position - global_position)
				_enter(State.WINDUP)
				sprite.frame = 2  # A short second tell: just the rear-up.
			else:
				_enter(State.RECOVER)
		State.RECOVER, State.HURT:
			_enter(State.APPROACH)
		State.DEAD:
			Fx.play("poof", self, global_position + Vector2(0, -8))
			died.emit()
			queue_free()


func _on_hurt(hit: Hit) -> void:
	if state == State.DEAD:
		return
	_cold = maxf(_cold, hit.chill)
	health -= hit.damage
	_going_home = false
	Fx.flash(sprite)
	if heavy and not hit.heavy and health > 0:
		return
	velocity = hit.direction * hit.force
	if hit.direction:
		_look(-hit.direction)
	_enter(State.HURT if health > 0 else State.DEAD)


func _steer(wanted: Vector2, delta: float) -> void:
	velocity = velocity.move_toward(wanted, 260.0 * delta)


func _separation() -> Vector2:
	var push := Vector2.ZERO
	for other: Node2D in get_tree().get_nodes_in_group("mobs"):
		var offset := global_position - other.global_position
		if other != self and offset.length() < 26.0:
			push += offset.normalized() * 0.8
	return push


func _look(direction: Vector2) -> void:
	if direction:
		_aim = direction.normalized()


func _play(animation: String) -> void:
	sprite.play(animation + ("_right" if _aim.x > 0.0 else "_left"))


func _target() -> Node2D:
	var player := get_tree().get_first_node_in_group("player") as Player
	return player if player and player.state != Player.State.DEFEAT else null


func _on_screen() -> bool:
	var spot := get_global_transform_with_canvas().origin
	return get_viewport_rect().grow(-8.0).has_point(spot)
