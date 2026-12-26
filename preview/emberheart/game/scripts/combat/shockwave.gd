class_name Shockwave
extends Node2D
## A ring that spreads along the ground. Only its edge hurts, so a roll goes through it.

const SQUASH := 0.5  ## The ring is drawn flat on the ground, so distance is measured the same way.
const EDGE := 7.0

@export var speed := 130.0
@export var reach := 66.0
@export var damage := 1

var _radius := 6.0
var _struck := false

@onready var sprite: AnimatedSprite2D = $Sprite


func _ready() -> void:
	add_to_group("hazards")


func _physics_process(delta: float) -> void:
	_radius += speed * delta
	if _radius >= reach:
		queue_free()
		return
	# The drawing follows the real radius, so what is seen is what hurts.
	sprite.frame = int(_radius / reach * sprite.sprite_frames.get_frame_count("default"))
	var player := get_tree().get_first_node_in_group("player") as Player
	if _struck or not player or player.invulnerable:
		return
	var offset := player.global_position - global_position
	if absf(Vector2(offset.x, offset.y / SQUASH).length() - _radius) < EDGE:
		_struck = true
		player.hurtbox.take_hit(Hit.new(damage, offset.normalized(), 190.0))
