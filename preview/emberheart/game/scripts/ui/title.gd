extends Node2D
## The first screen: the dark village, the name of the game, and where to begin.

var _menu := Menu.new()
var _age := 0.0

@onready var layer: CanvasLayer = $Layer
@onready var name_label: Label = $Layer/Name


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS  # An open menu pauses the tree.
	_menu.title = ""
	_menu.process_mode = PROCESS_MODE_ALWAYS
	layer.add_child(_menu)
	var options := ["NEW GAME", "QUIT"]
	if Run.has_save():
		options.push_front("CONTINUE")
	while true:
		var pick: String = await _menu.pick(options)
		if pick == "QUIT":
			get_tree().quit()
			return
		if pick == "CONTINUE" and Run.load_save():
			break
		if pick == "NEW GAME" and Run.has_save() and await _menu.pick(["KEEP MY JOURNEY", "START OVER"]) != "START OVER":
			continue
		if pick == "NEW GAME":
			Run.reset()
			break
	get_tree().change_scene_to_file("res://scenes/journey.tscn")


func _process(delta: float) -> void:
	_age += delta
	name_label.position.y = 26.0 + roundf(sin(_age * 1.6) * 2.0)
