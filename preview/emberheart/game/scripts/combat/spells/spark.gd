extends Node2D
## Lightning: strikes the nearest foe at once, then jumps from foe to foe.

@export var reach := 140.0
@export var jump := 85.0
@export var damage := 1
@export var targets := 3

var _path := PackedVector2Array()
var _age := 0.0


func cast(hero: Player, from: Vector2, toward: Vector2) -> void:
	z_index = 9
	_path.append(from)
	var left: Array[Node] = get_tree().get_nodes_in_group("mobs").filter(func(m: Mob) -> bool: return m.hurtbox.monitorable)
	var at := hero.global_position
	for i in targets + int(Run.stat("storm")):
		var best: Mob = null
		var near := reach if i == 0 else jump
		for mob: Mob in left:
			if mob.global_position.distance_to(at) < near:
				near = mob.global_position.distance_to(at)
				best = mob
		if not best:
			break
		left.erase(best)
		var centre := best.hurtbox.global_position
		_add_jagged(centre)
		Fx.play("spark_hit", self, centre, randi_range(0, 3) * PI / 2.0)
		best.hurtbox.take_hit(Hit.new(damage, (centre - at).normalized(), 40.0))
		at = best.global_position
	if _path.size() == 1:
		_add_jagged(from + toward.normalized() * 60.0)  # Nothing near: a visible miss.
	else:
		Fx.freeze(0.05)
		Fx.shake(0.45)
	queue_redraw()


func _add_jagged(to: Vector2) -> void:
	var from := _path[-1]
	var steps := maxi(int(from.distance_to(to) / 12.0), 1)
	for i in range(1, steps):
		_path.append(from.lerp(to, float(i) / steps) + Vector2(randf_range(-6, 6), randf_range(-6, 6)))
	_path.append(to)


func _process(delta: float) -> void:
	_age += delta
	queue_redraw()
	if _age > 0.2:
		queue_free()


func _draw() -> void:
	if _path.size() < 2:
		return
	if _age < 0.13:
		draw_polyline(_path, Color("b87428"), 5.0)
		draw_polyline(_path, Color("f0c048"), 3.0)
	draw_polyline(_path, Color("f8f8f0") if _age < 0.13 else Color("f0c048"), 1.0)
