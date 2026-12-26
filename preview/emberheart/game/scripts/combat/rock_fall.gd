extends Node2D
## A marked spot, then a rock. The mark is the fair warning; the rock is drawn only at the end.

@export var warning := 0.85
@export var fall_time := 0.28
@export var damage := 1
@export var radius := 15.0

var _time := 0.0

@onready var rock: Sprite2D = $Rock


func _ready() -> void:
	add_to_group("hazards")


func _physics_process(delta: float) -> void:
	_time += delta
	var left := warning - _time
	rock.visible = left < fall_time
	rock.position.y = -10.0 - 150.0 * maxf(left / fall_time, 0.0)
	if left > 0.0:
		return
	var player := get_tree().get_first_node_in_group("player") as Player
	if player:
		var offset := player.global_position - global_position
		if Vector2(offset.x, offset.y * 1.6).length() < radius:
			player.hurtbox.take_hit(Hit.new(damage, offset.normalized(), 120.0))
	Fx.play("rock_burst", self, global_position + Vector2(0, -8))
	Fx.shake(0.35)
	queue_free()
