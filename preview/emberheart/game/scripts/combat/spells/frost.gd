extends Node2D
## A ring of cold around the hero: hurts a little, slows a lot.

@export var reach := 66.0
@export var damage := 2
@export var chill := 3.5


func cast(hero: Player, _from: Vector2, _toward: Vector2) -> void:
	global_position = hero.global_position
	Fx.play("frost_ground", self, global_position, 0.0, 0, true)
	Fx.play("frost_ring", self, global_position, 0.0, 0, true)
	Fx.shake(0.6)
	hero.blast(reach, damage, chill)
	queue_free()
