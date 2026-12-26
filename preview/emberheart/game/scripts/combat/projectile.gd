class_name Projectile
extends Area2D
## A travelling shot with a trail. Used by the hero's fire bolt and the spitter's glob.

@export var speed := 170.0
@export var damage := 1
@export var force := 70.0
@export var lifetime := 1.4
@export var burst_effect := "fire_burst"
@export var turns_to_face := true
## Left on the ground where it lands, such as a burning patch.
@export var after_effect: PackedScene

var direction := Vector2.RIGHT
var _spent := false


func launch(from: Vector2, toward: Vector2) -> void:
	global_position = from
	direction = toward.normalized()
	if turns_to_face:
		rotation = direction.angle()


func _ready() -> void:
	add_to_group("hazards")
	area_entered.connect(_on_area_entered)
	body_entered.connect(func(_body: Node2D) -> void: _land())


func _physics_process(delta: float) -> void:
	position += direction * speed * delta
	lifetime -= delta
	if lifetime <= 0.0:
		_land()


func _on_area_entered(area: Area2D) -> void:
	if area is Hurtbox and not _spent:
		area.take_hit(Hit.new(damage, direction, force))
		_land()


func _land() -> void:
	if _spent:
		return
	_spent = true
	Fx.play(burst_effect, self, global_position)
	if after_effect:
		var left := after_effect.instantiate() as Node2D
		left.position = position
		get_parent().add_child.call_deferred(left)
	queue_free()


## As a spell: one bolt, or three with Split Flame. The outer two leave no fire.
func cast(hero: Player, from: Vector2, toward: Vector2) -> void:
	launch(from, toward)
	if not Run.stat("split"):
		return
	for side: float in [-1.0, 1.0]:
		var twin := (load(scene_file_path) as PackedScene).instantiate() as Projectile
		twin.after_effect = null
		hero.get_parent().add_child(twin)
		twin.launch(from, toward.rotated(deg_to_rad(22.0) * side))
