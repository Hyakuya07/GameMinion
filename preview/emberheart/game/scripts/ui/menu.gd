class_name Menu
extends Screen
## A short list of choices, used by the pause screen and the title.

var title := "PAUSED"
var _options: Array = []
var _at := 0
var _pick := ""


## Await this. Options are plain texts; returns the one chosen, or "" for the pause button.
func pick(options: Array, start := 0) -> String:
	_options = options
	_at = start
	open()
	await closed
	return _pick


func _tick(_delta: float) -> void:
	queue_redraw()


func _read() -> void:
	var way := step("move_up", "move_down")
	if way:
		_at = wrapi(_at + way, 0, _options.size())
		Sfx.play("move")
	if pressed("pause") and title:
		_pick = ""
		close()
	elif confirmed():
		_pick = _options[_at]
		Sfx.play("confirm")
		close()


func _draw() -> void:
	var height := _options.size() * 14.0 + (34.0 if title else 12.0)
	var box := Rect2(90 if title else 50, roundf(90 - height / 2.0) if title else 160 - height, 140, height)
	if title:
		draw_rect(Rect2(0, 0, 320, 180), Color(0.06, 0.05, 0.16, 0.6))
	draw_panel(box)
	var y := box.position.y + 7
	if title:
		write(title, Vector2(box.position.x, y - 2), Color.WHITE, box.size.x, BANNER)
		y += 21
	for i in _options.size():
		write(_options[i], Vector2(box.position.x, y), Color.WHITE if i == _at else DIM, box.size.x)
		if i == _at:
			write("+", Vector2(box.position.x + 8, y), GOLD)
		y += 14
