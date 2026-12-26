class_name Hurtbox
extends Area2D
## The part of a character that can be hit. The owner decides what a hit does.

signal hurt(hit: Hit)


func take_hit(hit: Hit) -> void:
	hurt.emit(hit)
