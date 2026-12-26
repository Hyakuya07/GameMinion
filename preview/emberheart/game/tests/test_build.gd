extends SceneTree
## Every spell, boon, charm and supply does what its card says.
## Run: godot --headless --path game --fixed-fps 60 --script res://tests/test_build.gd


func _initialize() -> void:
	_begin.call_deferred()


func _begin() -> void:
	root.add_child(load("res://tests/build_steps.gd").new())
