extends Node
## Autoload "Keys": names of buttons, for whichever controls the player used last.

const NAMES := {
	"left": {"move": "WASD", "attack": "J", "spell": "K", "spell2": "L", "spell3": "I", "roll": "SPACE", "item": "U", "interact": "E", "satchel": "TAB", "pause": "ESC"},
	"arrows": {"move": "ARROWS", "attack": "X", "spell": "Z", "spell2": "V", "spell3": "B", "roll": "C", "item": "F", "interact": "ENTER", "satchel": "TAB", "pause": "ESC"},
	"pad": {"move": "STICK", "attack": "X", "spell": "Y", "spell2": "RB", "spell3": "LB", "roll": "B", "item": "RT", "interact": "A", "satchel": "BACK", "pause": "START"},
}
const LEFT_KEYS := [KEY_W, KEY_A, KEY_S, KEY_D, KEY_J, KEY_K, KEY_L, KEY_I, KEY_U, KEY_E]
const ARROW_KEYS := [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_X, KEY_Z, KEY_V, KEY_B, KEY_C, KEY_F]

signal changed

var layout := "left"


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS


func _input(event: InputEvent) -> void:
	var now := layout
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		now = "pad"
	elif event is InputEventKey and event.physical_keycode in LEFT_KEYS:
		now = "left"
	elif event is InputEventKey and event.physical_keycode in ARROW_KEYS:
		now = "arrows"
	if now != layout:
		layout = now
		changed.emit()


func label(action: String) -> String:
	return NAMES[layout][action]
