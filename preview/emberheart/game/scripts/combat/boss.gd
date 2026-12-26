class_name Boss
extends Mob
## Shared by bosses: a repeating pattern of attacks, a second phase at half health, no flinching.
## Each boss lists its patterns and writes its attacks as small coroutines.

signal health_changed(health: int, max_health: int)
signal enraged
signal ticked

@export var title := "BOSS"
## Pause between attacks. Shorter in the second phase.
@export var breather := 0.7
## Where the boss may stand, so it can't leave the arena or block a corner.
@export var arena := Rect2(56, 70, 336, 186)

var phase := 1

var _step := 0
var _enrage_due := false


## The attack names for each phase, played in this order over and over. A fixed order can be learned.
func _patterns() -> Array:
	return [[], []]


func _ready() -> void:
	super()
	heavy = true
	collision_mask = 0
	sprite.frame = 0
	hurtbox.monitorable = false


## Called after the introduction, so nobody is hurt while reading a name.
func begin() -> void:
	hurtbox.monitorable = true
	_fight()


func _physics_process(delta: float) -> void:
	# Attacks are timed for fairness, so cold slows a boss's feet and tells, never its hazards.
	var pace := lerpf(1.0, _feel_cold(delta), 0.6)
	sprite.speed_scale = pace
	ticked.emit()
	velocity *= pace
	move_and_slide()
	velocity /= pace
	position = position.clamp(arena.position, arena.end)
	# Never hide the player: a boss turns see-through while they are behind it.
	var target := _target()
	var hides := target and target.position.y < position.y and absf(target.position.x - position.x) < 34.0 and position.y - target.position.y < 56.0
	sprite.self_modulate.a = move_toward(sprite.self_modulate.a, 0.5 if hides else 1.0, 5.0 * delta)


func _fight() -> void:
	while state != State.DEAD:
		if _enrage_due:
			_enrage_due = false
			await _roar()
		await _walk(breather)
		if state == State.DEAD:
			return
		if not _target():
			_play("idle")
			await _wait(0.2)
			continue
		var pattern: Array = _patterns()[phase - 1]
		await call("_attack_" + pattern[_step % pattern.size()])
		_step += 1


## Waits on the boss's own signal, so that nothing is left waiting if it is removed.
func _wait(seconds: float) -> void:
	while seconds > 0.0 and state != State.DEAD:
		await ticked
		seconds -= get_physics_process_delta_time()


func _act(animation: String) -> void:
	if state == State.DEAD:
		return
	_play(animation)
	while state != State.DEAD and sprite.is_playing():
		await ticked


## Shows the tell, following the player until its last frame and then committing.
func _tell(animation: String) -> void:
	velocity = Vector2.ZERO
	_face_player()
	if state != State.DEAD:
		_play(animation)
	while state != State.DEAD and sprite.is_playing():
		if sprite.frame < 3:
			_face_player()
		await ticked


func _walk(seconds: float, near := 34.0) -> void:
	while seconds > 0.0 and state != State.DEAD:
		var target := _target()
		var offset := target.global_position - global_position if target else Vector2.ZERO
		if offset.length() > near:
			_look(offset)
			velocity = offset.normalized() * speed
			_play("move")
		else:
			velocity = Vector2.ZERO
			_play("idle")
		await ticked
		seconds -= get_physics_process_delta_time()
	velocity = Vector2.ZERO


func _face_player() -> void:
	var target := _target()
	if target:
		_look(target.global_position - global_position)


func _roar() -> void:
	velocity = Vector2.ZERO
	hurtbox.set_deferred("monitorable", false)
	enraged.emit()
	_play("windup")
	for i in 4:
		Fx.shake(0.7)
		Fx.flash(sprite, 0.07)
		await _wait(0.25)
	hurtbox.set_deferred("monitorable", state != State.DEAD)
	_step = 0
	breather *= 0.6
	speed *= 1.3


func _on_hurt(hit: Hit) -> void:
	if state == State.DEAD:
		return
	_cold = maxf(_cold, hit.chill * 0.5)  # Too big to stay cold for long.
	health = maxi(health - hit.damage, 0)
	health_changed.emit(health, max_health)
	Fx.flash(sprite)
	if health == 0:
		velocity = Vector2.ZERO
		_enter(State.DEAD)
		Fx.freeze(0.3)
		Fx.shake(1.0)
		_burst_apart()
	elif phase == 1 and health <= max_health / 2.0:
		phase = 2
		_enrage_due = true


func _burst_apart() -> void:
	for i in 7:
		Fx.play(["heavy_impact", "poof", "hit_cross"].pick_random(), self, global_position + Vector2(randf_range(-26, 26), randf_range(-44, -4)))
		Fx.shake(0.5)
		for k in 12:
			await ticked


func _on_animation_finished() -> void:
	if state == State.DEAD:
		super()
