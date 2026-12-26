extends SceneTree
## Loads every script and scene of the project, so that broken ones report their errors.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var count := 0
	for path in _files("res://"):
		if load(path) == null:
			print("BROKEN ", path)
		count += 1
	print("LOADED ", count)
	quit()


func _files(folder: String) -> Array:
	var out := []
	for name in DirAccess.get_files_at(folder):
		if name.get_extension() in ["gd", "tscn", "tres", "gdshader"]:
			out.append(folder.path_join(name))
	for name in DirAccess.get_directories_at(folder):
		if not name.begins_with(".") and name != "addons":
			out += _files(folder.path_join(name))
	return out
