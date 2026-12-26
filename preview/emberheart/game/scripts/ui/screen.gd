class_name Screen
extends Control
## Shared by every screen that stops the game: pausing, ignoring the button that opened it, and drawing panels and text.

const SMALL := preload("res://assets/fonts/pixel.fnt")
const BANNER := preload("res://assets/fonts/banner.fnt")
const PANEL := preload("res://assets/sprites/panel.png")
const PANEL_HOT := preload("res://assets/sprites/panel_hot.png")
const SLOT := preload("res://assets/sprites/slot.png")
const GOLD := Color("f0c048")
const PALE := Color("b8c8d0")
const DIM := Color("7c8aa4")

signal closed

## Buttons are ignored this long after opening, because the player may still be mashing.
var deaf := 0.25
var _open_for := 0.0


func _init() -> void:
	size = Vector2(320, 180)
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()


func open() -> void:
	_open_for = 0.0
	get_tree().paused = true
	show()
	queue_redraw()


func close() -> void:
	hide()
	get_tree().paused = false
	closed.emit()


func _process(delta: float) -> void:
	if not visible:
		return
	_open_for += delta / maxf(Engine.time_scale, 0.01)
	_tick(delta)
	if _open_for > deaf:
		_read()


## Override: animation.
func _tick(_delta: float) -> void:
	pass


## Override: buttons.
func _read() -> void:
	pass


func pressed(action: String) -> bool:
	return Input.is_action_just_pressed(action)


func confirmed() -> bool:
	return pressed("attack") or pressed("interact") or pressed("ui_accept")


## -1, 0 or 1 for a press along an axis.
func step(less: String, more: String) -> int:
	return int(pressed(more)) - int(pressed(less))


func draw_panel(box: Rect2, hot := false) -> void:
	var texture := PANEL_HOT if hot else PANEL
	var c := 4.0
	var t := 24.0
	var xs := [[box.position.x, 0.0, c, c], [box.position.x + c, c, box.size.x - 2 * c, t - 2 * c], [box.end.x - c, t - c, c, c]]
	var ys := [[box.position.y, 0.0, c, c], [box.position.y + c, c, box.size.y - 2 * c, t - 2 * c], [box.end.y - c, t - c, c, c]]
	for x: Array in xs:
		for y: Array in ys:
			draw_texture_rect_region(texture, Rect2(x[0], y[0], x[2], y[2]), Rect2(x[1], y[1], x[3], y[3]))


## Text starting at a top left corner, or centred in `width`. Returns the height used.
func write(text: String, at: Vector2, color := Color.WHITE, width := 0.0, font: FontFile = SMALL) -> float:
	var line := 11.0 if font == SMALL else 20.0
	var y := at.y
	for part in text.split("\n"):
		var x := at.x
		if width:
			x += roundf((width - text_width(part, font)) / 2.0)
		draw_string(font, Vector2(x, y + font.get_ascent(font.fixed_size)), part, HORIZONTAL_ALIGNMENT_LEFT, -1, font.fixed_size, color)
		y += line
	return y - at.y


static func text_width(text: String, font: FontFile = SMALL) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font.fixed_size).x


static func wrap_text(text: String, width: float) -> PackedStringArray:
	var lines := PackedStringArray()
	var line := ""
	for word in text.split(" "):
		var longer := word if line.is_empty() else line + " " + word
		if text_width(longer) > width and not line.is_empty():
			lines.append(line)
			line = word
		else:
			line = longer
	lines.append(line)
	return lines


func draw_icon(kind: String, id: String, at: Vector2, scale_by := 1.0, tint := Color.WHITE) -> void:
	draw_texture_rect(Library.icon(kind, id), Rect2(at, Vector2(16, 16) * scale_by), false, tint)
