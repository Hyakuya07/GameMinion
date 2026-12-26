class_name MapBuilder
extends Node2D
## Builds a playable level from a layout saved by the preview_map tool:
## ground, blended terrain, scenery with solid bases, and walls around the edge.

const TILE := 16

@export_file("*.json") var map_file := ""
## Where the road enters and leaves. Scenery is kept off these spots.
var gates: Array[Vector2] = []

var size := Vector2i.ZERO  ## In pixels.


func _ready() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(map_file))
	size = Vector2i(data.size[0], data.size[1]) * TILE
	var tileset_path := "res://assets/tiles/%s" % data.tileset
	var tiles: TileSet = load(tileset_path + ".tres")
	var coords: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(tileset_path + ".json"))
	_add_layer("Ground", data.ground, tiles, coords, Vector2.ZERO)
	for blend: String in data.blends:
		# Edge tiles sit on the corners between cells, half a tile up and left.
		_add_layer(blend.capitalize(), data.blends[blend], tiles, coords, Vector2(-TILE, -TILE) / 2.0)
	for object: Array in data.objects:
		if not _blocks_gate(Vector2(object[1], object[2])):
			_add_object(object[0], Vector2(object[1], object[2]), data.footprints.get(object[0]))
	_add_walls()


func _add_layer(layer_name: String, rows: Array, tiles: TileSet, coords: Dictionary, offset: Vector2) -> void:
	var layer := TileMapLayer.new()
	layer.name = layer_name
	layer.tile_set = tiles
	layer.position = offset
	layer.z_index = -10
	add_child(layer)
	for y in rows.size():
		for x: int in rows[y].size():
			var tile: String = rows[y][x]
			if tile:
				layer.set_cell(Vector2i(x, y), 0, Vector2i(coords[tile][0], coords[tile][1]))


func _add_object(sprite_name: String, at: Vector2, footprint: Variant) -> void:
	var sprite := Sprite2D.new()
	sprite.texture = load("res://assets/sprites/%s.png" % sprite_name)
	sprite.position = at
	sprite.offset = Vector2(0, -sprite.texture.get_height() / 2.0)
	add_sibling.call_deferred(sprite)  # Beside the characters, so they sort by depth together.
	if footprint:
		var extent := Vector2(footprint[0], footprint[1])
		var body := StaticBody2D.new()
		body.add_child(_box(extent, Vector2(0, -extent.y / 2.0)))
		sprite.add_child(body)


## Objects are drawn upwards from their base, so those just below a gate cover it too.
func _blocks_gate(at: Vector2) -> bool:
	return gates.any(func(gate: Vector2) -> bool: return absf(at.x - gate.x) < 44.0 and at.y > gate.y - 14.0 and at.y < gate.y + 42.0)


func _add_walls() -> void:
	var walls := StaticBody2D.new()
	walls.name = "Walls"
	var s := Vector2(size)
	walls.add_child(_box(Vector2(s.x + 64, 32), Vector2(s.x / 2, -16)))
	walls.add_child(_box(Vector2(s.x + 64, 32), Vector2(s.x / 2, s.y + 16)))
	walls.add_child(_box(Vector2(32, s.y), Vector2(-16, s.y / 2)))
	walls.add_child(_box(Vector2(32, s.y), Vector2(s.x + 16, s.y / 2)))
	add_child(walls)


func _box(extent: Vector2, at: Vector2) -> CollisionShape2D:
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = extent
	shape.position = at
	return shape
