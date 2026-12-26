class_name Pickup
extends Node2D
## Something a foe left behind: a heart, or a supply. Taken by walking over it.

const STAYS := 12.0

var supply := ""  ## Empty means a heart.
var _age := 0.0
var _sprite := Sprite2D.new()


func _ready() -> void:
	_sprite.texture = Library.icon("supply", supply) if supply else preload("res://assets/sprites/heart.png")
	add_child(_sprite)
	add_to_group("pickups")


func _physics_process(delta: float) -> void:
	_age += delta
	# Pops up where the foe fell, then hovers.
	_sprite.position.y = -8.0 + roundf(sin(_age * 4.0) * 1.5) - 14.0 * sin(minf(_age / 0.35, 1.0) * PI)
	visible = _age < STAYS - 3.0 or fmod(_age, 0.3) < 0.18
	var player := get_tree().get_first_node_in_group("player") as Player
	if _age > 0.35 and player and player.state != Player.State.DEFEAT and position.distance_to(player.position) < 16.0:
		if supply and Run.can_gain("supply", supply):
			Run.gain("supply", supply)
		elif not supply and player.health < player.max_health:
			player.heal(1)
		else:
			return
		Sfx.play("heal")
		Fx.play("sparkle", self, global_position + Vector2(0, -8))
		queue_free()
	elif _age > STAYS:
		queue_free()
