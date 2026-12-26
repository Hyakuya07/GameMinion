class_name Screens
extends CanvasLayer
## Every screen that stops the game, and the fade between places.

var dialogue := DialogueBox.new()
var choice := Choice.new()
var satchel := Satchel.new()
var menu := Menu.new()
var _shade := ColorRect.new()


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	layer = 20
	_shade.color = Color("1a1526")
	_shade.size = Vector2(320, 180)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)
	for screen: Screen in [dialogue, choice, satchel, menu]:
		add_child(screen)


func fade(to: float, seconds := 0.35) -> void:
	var tween := create_tween()
	tween.tween_property(_shade, "color:a", to, seconds)
	await tween.finished
