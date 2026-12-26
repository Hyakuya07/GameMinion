extends Boss
## Throws its fist, slams the ground and calls down rocks. Exhausted after each slam: the time to strike.

@export var shockwave: PackedScene
@export var rock: PackedScene


func _patterns() -> Array:
	return [["punch", "slam", "rocks", "slam"], ["punch", "punch", "slam", "rocks", "slam", "punch", "rocks"]]


func _attack_punch() -> void:
	await _tell("punch_windup")
	if state == State.DEAD:
		return
	Fx.shake(0.4)
	fire_fan(projectile, _aim, 1 if phase == 1 else 3, 50.0, Vector2(signf(_aim.x) * 24.0, -22.0))
	await _act("punch")


func _attack_slam() -> void:
	await _walk(1.4, 30.0)
	await _tell("windup")
	for blow in phase:
		if state == State.DEAD:
			return
		Fx.shake(0.9)
		var wave := shockwave.instantiate() as Shockwave
		wave.position = position
		get_parent().add_child(wave)
		await _act("strike")
	await _act("recover")


func _attack_rocks() -> void:
	await _tell("call_windup")
	var target := _target()
	if state == State.DEAD or not target:
		return
	Fx.shake(0.5)
	_play("call")
	# The first lands on the player's spot, the rest around it, one after another.
	for i in 5 if phase == 1 else 9:
		if not _target():
			break
		var fall := rock.instantiate() as Node2D
		var stray := Vector2.ZERO if i % 3 == 0 else Vector2.from_angle(randf() * TAU) * randf_range(26.0, 70.0)
		fall.position = (target.global_position + stray).clamp(Vector2(40, 40), Vector2(408, 270))
		get_parent().add_child(fall)
		await _wait(0.16)
	await _act("recover")
