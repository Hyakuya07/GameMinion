extends Area2D
## Fire's after-effect: burns what stands in it for a while, then fades as a scorch mark.

@export var burn_time := 2.2
@export var tick := 0.7
@export var damage := 1

var _next_tick := 0.35


func _physics_process(delta: float) -> void:
	burn_time -= delta
	_next_tick -= delta
	if _next_tick <= 0.0:
		_next_tick = tick
		for area in get_overlapping_areas():
			if area is Hurtbox:
				area.take_hit(Hit.new(damage, Vector2.ZERO, 0.0))
	if burn_time <= 0.0:
		Fx.play("scorch", self, global_position, 0.0, 0, true)
		queue_free()
