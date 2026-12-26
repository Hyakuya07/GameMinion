extends Boss
## Leaps on the player and spits. At half health it leaps three times and calls slimes.

const MAX_HELPERS := 3

@export var shockwave: PackedScene
@export var helper: PackedScene
@export var leap_time := 0.62
@export var leap_height := 64.0

@onready var shadow: Sprite2D = $Shadow
@onready var _rest_offset := sprite.offset


func _patterns() -> Array:
	return [["leap", "spit", "leap", "leap", "spit"], ["leap", "leap", "leap", "spit", "call", "leap", "spit"]]


func _attack_leap() -> void:
	await _tell("windup")
	var target := _target()
	if state == State.DEAD or not target:
		return
	# The shadow heads for where the player stood when it jumped, so moving away always works.
	var from := position
	var to := (target.global_position + Vector2(0, -8)).clamp(arena.position, arena.end)
	hurtbox.monitorable = false
	shadow.show()
	z_index = 5
	_play("leap")
	var time := 0.0
	while time < leap_time:
		await ticked
		time += get_physics_process_delta_time()
		var way := minf(time / leap_time, 1.0)
		position = from.lerp(to, way)
		sprite.offset = (_rest_offset + Vector2(0, -sin(way * PI) * leap_height)).round()
	sprite.offset = _rest_offset
	z_index = 0
	shadow.hide()
	hurtbox.monitorable = true
	Fx.shake(0.8)
	var wave := shockwave.instantiate() as Shockwave
	wave.position = position
	get_parent().add_child(wave)
	await _act("strike")
	if phase == 1:
		await _act("recover")


func _attack_spit() -> void:
	for volley in phase:
		await _tell("spit_windup")
		if state == State.DEAD:
			return
		# The second volley fills the gaps left by the first.
		fire_fan(projectile, _aim, 5 + volley, 80.0, Vector2(signf(_aim.x) * 16.0, -14.0))
		Fx.shake(0.3)
		await _act("spit")
	await _act("recover")


func _attack_call() -> void:
	if get_tree().get_nodes_in_group("mobs").size() > MAX_HELPERS:
		return
	await _tell("spit_windup")
	if state == State.DEAD:
		return
	for side: float in [-1.0, 1.0]:
		var slime := helper.instantiate() as Mob
		slime.position = (position + Vector2(side * 46.0, 6.0)).clamp(arena.position, arena.end)
		slime.notice_range = 1000.0
		slime.leash = 1000.0
		slime.max_health = 1
		get_parent().add_child(slime)
		Fx.play("poof", slime, slime.global_position + Vector2(0, -8))
	await _act("spit")
