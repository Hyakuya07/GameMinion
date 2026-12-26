extends Node
## Autoload "Fx": hit-stop, screen shake, flashes and one-shot effects.
## A single owner means overlapping freezes can't leave the game stuck in slow motion.

const FLASH := preload("res://shaders/flash.gdshader")
const MAX_EFFECTS := 60
const FREEZE_SCALE := 0.05
const MAX_SHAKE_PIXELS := 5.0
const SHAKE_DECAY := 4.0

## Comfort settings, 0 to 1. A settings menu can change these.
var shake_strength := 1.0
var flash_strength := 1.0

var _freeze_left := 0.0
var _delta_scale := 1.0
var _trauma := 0.0
var _live := 0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	# This frame's delta was measured before any freeze that began during it.
	var real_delta := delta / _delta_scale
	if _freeze_left > 0.0:
		_freeze_left -= real_delta
		if _freeze_left <= 0.0:
			Engine.time_scale = 1.0
	_delta_scale = Engine.time_scale
	var camera := get_viewport().get_camera_2d()
	if _trauma > 0.0:
		_trauma = maxf(_trauma - SHAKE_DECAY * real_delta, 0.0)
		if camera:
			# Squared, so light hits barely register and heavy ones kick.
			var reach := _trauma * _trauma * MAX_SHAKE_PIXELS * shake_strength
			camera.offset = Vector2(randf_range(-reach, reach), randf_range(-reach, reach)).round()


func freeze(seconds: float) -> void:
	_freeze_left = maxf(_freeze_left, seconds)
	Engine.time_scale = FREEZE_SCALE


func shake(amount: float) -> void:
	_trauma = minf(maxf(_trauma, amount), 1.0)


func flash(sprite: CanvasItem, seconds := 0.09) -> void:
	if not sprite.material:
		sprite.material = ShaderMaterial.new()
		sprite.material.shader = FLASH
	sprite.material.set_shader_parameter("amount", flash_strength)
	var tween := sprite.create_tween()
	tween.tween_interval(seconds)
	tween.tween_callback(func() -> void: sprite.material.set_shader_parameter("amount", 0.0))


## Plays an effect once beside `near`, then removes it. `skip` starts at a later frame, so that a
## frozen impact shows the peak of the spark and not its first dot.
func play(effect: String, near: Node2D, at: Vector2, angle := 0.0, skip := 0, on_ground := false) -> void:
	if _live >= MAX_EFFECTS:
		return
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = load("res://assets/effects/%s.tres" % effect)
	sprite.rotation = angle
	sprite.z_index = -1 if on_ground else 10
	near.get_parent().add_child(sprite)
	sprite.global_position = at
	sprite.play()
	sprite.frame = skip
	_live += 1
	sprite.tree_exited.connect(func() -> void: _live -= 1)
	sprite.animation_finished.connect(sprite.queue_free)


## Everything that should happen on the frame a blow lands.
func impact(target: Node2D, at: Vector2, hit: Hit) -> void:
	# Quarter turns keep the pixels crisp while making repeated sparks differ.
	var turn := randi_range(0, 3) * PI / 2.0
	if hit.heavy:
		play("heavy_impact", target, at, turn, 1)
		freeze(0.1)
		shake(0.9)
	else:
		play(["hit_spark", "hit_cross"].pick_random(), target, at, turn, 1)
		freeze(0.05)
		shake(0.45)
