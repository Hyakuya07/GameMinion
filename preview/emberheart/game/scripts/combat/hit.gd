class_name Hit
extends RefCounted
## One blow: what it does and which way it pushes.

var damage := 1
var direction := Vector2.ZERO
var force := 90.0
var heavy := false
## Seconds the target is slowed for.
var chill := 0.0
## The mob that touched the player, for charms that answer back.
var source: Node = null


func _init(p_damage: int, p_direction: Vector2, p_force: float, p_heavy := false, p_chill := 0.0) -> void:
	damage = p_damage
	direction = p_direction
	force = p_force
	heavy = p_heavy
	chill = p_chill
