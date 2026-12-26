class_name Wave
extends Area2D
## A wide front that passes through foes, striking each once. Used by Gale and the Crescent boon.

@export var speed := 190.0
@export var damage := 1
@export var force := 120.0
@export var lifetime := 0.55
@export var heavy := false
## Blows enemy shots away.
@export var sweeps := false

var direction := Vector2.RIGHT
var _struck: Array[Area2D] = []


func launch(from: Vector2, toward: Vector2) -> void:
	global_position = from
	direction = toward.normalized()
	rotation = direction.angle()


func cast(_hero: Player, from: Vector2, toward: Vector2) -> void:
	damage += int(Run.stat("cutting"))
	launch(from, toward)


func _physics_process(delta: float) -> void:
	position += direction * speed * delta
	lifetime -= delta
	modulate.a = clampf(lifetime * 6.0, 0.0, 1.0)
	for area in get_overlapping_areas():
		if area is Hurtbox and area not in _struck:
			_struck.append(area)
			var hit := Hit.new(damage, direction, force, heavy)
			area.take_hit(hit)
			Fx.impact(self, area.global_position, Hit.new(damage, direction, force))
	if sweeps:
		for shot in get_tree().get_nodes_in_group("hazards"):
			# Shots that can hurt the hero look for layer 4.
			if shot is Projectile and shot.collision_mask & 8 and shot.global_position.distance_to(global_position) < 26.0:
				shot._land()
	if lifetime <= 0.0:
		queue_free()
