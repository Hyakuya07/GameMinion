extends SceneTree
## Plays the whole journey: title, both villages, every fight, choices, defeat, saving and the ending.
## Run: godot --headless --path game --fixed-fps 60 --script res://tests/test_journey.gd


func _initialize() -> void:
	_begin.call_deferred()


func _begin() -> void:
	root.add_child(load("res://tests/journey_steps.gd").new())
