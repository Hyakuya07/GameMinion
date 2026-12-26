class_name DialogueBox
extends Screen
## Conversation at the bottom of the screen. Every line waits for a button.

const BOX := Rect2(3, 121, 314, 57)
const LETTERS_A_SECOND := 55.0
## Where to find each speaker's face: texture, then the part of it to show.
const FACES := {
	"WREN": ["res://assets/characters/hero.png", Rect2(20, 16, 24, 20)],
	"MAREN": ["res://assets/characters/maren.png", Rect2(4, 2, 24, 20)],
	"PIP": ["res://assets/characters/pip.png", Rect2(4, 6, 24, 20)],
	"BRAM": ["res://assets/characters/golem.png", Rect2(30, 13, 36, 30)],
}

var _lines: Array = []
var _index := 0
var _shown := 0.0
var _wrapped := PackedStringArray()


## Await this. `lines` holds [who, text] pairs.
func talk(lines: Array) -> void:
	_lines = lines
	_index = 0
	_start_line()
	open()
	await closed


func _start_line() -> void:
	_shown = 0.0
	_wrapped = wrap_text(_lines[_index][1], BOX.size.x - 66)


func _length() -> int:
	return "".join(_wrapped).length()


func _tick(delta: float) -> void:
	var before := int(_shown)
	_shown += LETTERS_A_SECOND * delta
	if int(_shown / 3.0) != int(before / 3.0) and before < _length():
		Sfx.play("talk")
	queue_redraw()


func _read() -> void:
	if not confirmed():
		return
	if _shown < _length():
		_shown = _length()
		return
	_index += 1
	if _index >= _lines.size():
		close()
	else:
		_start_line()


func _draw() -> void:
	if _lines.is_empty() or _index >= _lines.size():
		return
	var who: String = _lines[_index][0]
	draw_panel(BOX)
	var face: Array = FACES[who]
	if who == "BRAM" and "talk_bram_won" in Run.gifts:
		face = ["res://assets/characters/bram.png", face[1]]  # The fire has left him.
	draw_texture_rect_region(Library.picture(face[0]), Rect2(BOX.position + Vector2(6, 7), Vector2(48, 40)), face[1])
	write(who, BOX.position + Vector2(58, 5), GOLD)
	var left := int(_shown)
	for i in _wrapped.size():
		write(_wrapped[i].left(maxi(left, 0)), BOX.position + Vector2(58, 17 + i * 11))
		left -= _wrapped[i].length()
	if _shown >= _length() and fmod(_open_for, 0.8) < 0.5:
		var hint := Keys.label("attack")
		write(hint, BOX.end - Vector2(text_width(hint) + 7, 15), GOLD)
