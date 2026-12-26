class_name Ward
extends Node2D
## A bubble that takes one blow for the hero, then bursts.

@export var lifetime := 10.0

var _hero: Player


func cast(hero: Player, _from: Vector2, _toward: Vector2) -> void:
	if is_instance_valid(hero.ward):
		hero.ward.queue_free()
	_hero = hero
	hero.ward = self
	z_index = 4
	_follow()


func shatter() -> void:
	_hero.ward = null
	Fx.play("ward_break", _hero, _hero.global_position + Player.BODY_CENTRE)
	Fx.freeze(0.06)
	Fx.shake(0.5)
	Sfx.play("break")
	if Run.stat("bulwark"):
		_hero.blast(50.0, 2)
	queue_free()


func _physics_process(delta: float) -> void:
	lifetime -= delta
	# Blinks before it ends, so losing it is never a surprise.
	visible = lifetime > 2.0 or fmod(lifetime, 0.3) < 0.18
	_follow()
	if lifetime <= 0.0:
		_hero.ward = null
		queue_free()


func _follow() -> void:
	global_position = _hero.global_position + Player.BODY_CENTRE
