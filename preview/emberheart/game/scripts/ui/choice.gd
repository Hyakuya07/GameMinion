class_name Choice
extends Screen
## Up to three cards side by side; the player takes one.

const CARD := Vector2(102, 98)

var _kind := ""
var _ids: Array = []
var _title := ""
var _at := 0


## Await this. Returns the id taken.
func choose(title: String, kind: String, ids: Array) -> String:
	_title = title
	_kind = kind
	_ids = ids
	_at = 0
	deaf = 0.45
	Sfx.play("gain")
	open()
	await closed
	return _ids[_at]


func _tick(_delta: float) -> void:
	queue_redraw()


func _read() -> void:
	var way := step("move_left", "move_right")
	if way:
		_at = wrapi(_at + way, 0, _ids.size())
		Sfx.play("move")
	if confirmed():
		Sfx.play("confirm")
		close()


func _draw() -> void:
	if _ids.is_empty():
		return
	draw_rect(Rect2(0, 0, 320, 180), Color(0.06, 0.05, 0.16, 0.72))
	write(_title, Vector2(0, 14), Color.WHITE, 320, BANNER)
	var left := roundf((320 - _ids.size() * (CARD.x + 3) + 3) / 2.0)
	for i in _ids.size():
		var entry: Dictionary = Library.table(_kind)[_ids[i]]
		# Cards rise into place one after another.
		var rise := ease(clampf(_open_for * 5.0 - i * 0.4, 0.0, 1.0), 0.3)
		var at := Vector2(left + i * (CARD.x + 3), 44.0 + roundf((1.0 - rise) * 40.0) - (4.0 if i == _at else 0.0))
		draw_panel(Rect2(at, CARD), i == _at)
		draw_icon(_kind, _ids[i], at + Vector2(CARD.x / 2 - 16, 9), 2.0)
		write(entry.name, at + Vector2(0, 45), GOLD, CARD.x)
		var lines := "\n".join(wrap_text(entry.text.replace("\n", " "), CARD.x - 8))
		write(lines, at + Vector2(0, 58), Color.WHITE, CARD.x)
		if _kind == "spell":
			draw_cost(at + Vector2(CARD.x / 2, 84), entry.cost)
		elif _kind == "boon" and Run.boons.get(_ids[i], 0):
			write("OWNED: %d" % Run.boons[_ids[i]], at + Vector2(0, 83), PALE, CARD.x)
	if _open_for > deaf:
		write("%s: MOVE   %s: TAKE" % [Keys.label("move"), Keys.label("attack")], Vector2(0, 146), PALE, 320)


## One blue block for each mana segment the spell uses.
func draw_cost(centre: Vector2, cost: int) -> void:
	var count := cost / 25
	for i in count:
		var at := centre + Vector2(i * 12 - count * 6, 0)
		draw_rect(Rect2(at, Vector2(11, 6)), Color("1a1526"))
		draw_rect(Rect2(at + Vector2(1, 1), Vector2(9, 4)), Color("78a8d8"))
