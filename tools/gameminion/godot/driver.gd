extends SceneTree
## Runs any game under remote control. Time stands still between commands, so an agent can think
## for as long as it likes. Started by playtest.py with: port, scene, seed, foe group, health property.

const TAP_FRAMES := 3
const HIT_WINDOW := 14  ## Frames after a hit in which its feedback is measured.

var frame := 0
var _peer := StreamPeerTCP.new()
var _inbox := ""
var _foes := "mobs"
var _health := "health"
var _step := {}
var _left := 0
var _rows: Array = []
var _shots: Array = []
var _held := {}      ## name -> true, while pressed by us
var _taps := {}      ## name -> frame at which to release
var _queue: Array = []  ## [name, pressed] waiting for a physics tick
var _queue_age := 0
var _compiled := {}
var _events: Array = []
var _known := {}     ## instance id -> what we last saw of a tracked node
var _hits: Array = []   ## hits on foes whose feedback is still being measured
var _texts := {}
var _last_press := -999
var _scene_path := ""
var _bot: Object
var _watched := false  ## The bot plays inside ordinary steps, so it can be looked at.
var _stages: Array = []
var _bot_hurts: Array = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	seed(int(args[2]))
	_foes = args[3]
	_health = args[4]
	_peer.connect_to_host("127.0.0.1", int(args[0]))
	root.set_flag(Window.FLAG_NO_FOCUS, true)
	change_scene_to_file.call_deferred(args[1])


func _physics_process(_delta: float) -> bool:
	_flush_input()
	return false


func _process(_delta: float) -> bool:
	frame += 1
	if frame < 4:
		return false  # Let the scene arrive.
	if _queue.size():
		_queue_age += 1
		if _queue_age > 20:  # A game stopped by time_scale has no physics ticks.
			_flush_input()
	_watch_world()
	if _bot and _watched:
		_press_for(_bot.act(self))
	elif _bot:
		_drive_bot()
	if _left > 0:
		_left -= 1
		_record()
		var met: bool = _step.until != "" and _is_true(_value(_step.until))
		if _left > 0 and not met:
			_release_taps()
			return false
		_left = 0
		_finish_step("until" if met else "mistake in until" if _step.has("broken") else "time")
	while _left == 0:
		var line := _read_line()
		if line == "":
			if _peer.get_status() == StreamPeerTCP.STATUS_ERROR or (_peer.get_status() == StreamPeerTCP.STATUS_NONE):
				return true
			OS.delay_msec(2)
			DisplayServer.process_events()
			continue
		var command: Dictionary = JSON.parse_string(line)
		match command.cmd:
			"step": _begin_step(command)
			"eval":
				var value = _run_code(command.code)
				_reply({"value": _plain(value, 0), "state": describe()})
			"look": _reply({"shots": [_shot(command.path)], "state": describe()})
			"bot": _begin_bot(command)
			_: return true
	return false


# --- Talking to the server ---------------------------------------------------

func _read_line() -> String:
	_peer.poll()
	if _peer.get_status() == StreamPeerTCP.STATUS_CONNECTED:
		var waiting := _peer.get_available_bytes()
		if waiting > 0:
			_inbox += _peer.get_utf8_string(waiting)
	var end := _inbox.find("\n")
	if end < 0:
		return ""
	var line := _inbox.left(end)
	_inbox = _inbox.substr(end + 1)
	return line


func _reply(data: Dictionary) -> void:
	data.frame = frame
	data.events = _events
	_events = []
	# ASCII only, so a character split between packets can't break the line.
	var text := ""
	for c in JSON.stringify(data):
		text += c if c.unicode_at(0) < 128 else ("\\u%04x" % c.unicode_at(0) if c.unicode_at(0) < 65536 else "?")
	_peer.put_data((text + "\n").to_ascii_buffer())


# --- Stepping ----------------------------------------------------------------

func _begin_step(command: Dictionary) -> void:
	_watched = command.get("bot", "") != ""
	if _watched and _bot == null:
		var script = load(command.bot)
		_bot = script.new() if script and script.can_instantiate() else null
	_step = command
	_left = maxi(int(command.frames), 1)
	_rows = []
	_shots = []
	var wanted := {}
	for name: String in command.hold:
		wanted[name] = true
	for name: String in _held.keys():
		if not wanted.has(name):
			_queue.append([name, false])
			_held.erase(name)
	for name: String in wanted:
		if not _held.has(name):
			_queue.append([name, true])
			_held[name] = true
	for name: String in command.tap:
		_queue.append([name, true])
		_taps[name] = frame + TAP_FRAMES
	_queue_age = 0


func _finish_step(reason: String) -> void:
	_reply({"stopped_by": reason, "watch": _rows, "shots": _shots, "state": describe()})


func _record() -> void:
	var done := int(_step.frames) - _left
	if _step.watch.size() and (done % maxi(int(_step.every), 1) == 0 or _left == 0):
		var row := {"t": snappedf(done / 60.0, 0.001)}
		for name: String in _step.watch:
			row[name] = _plain(_value(_step.watch[name]), 1)
		_rows.append(row)
	if done in _step.shots.map(func(n): return int(n)):
		_shots.append(_shot(_step.path % done))


func _shot(path: String) -> String:
	if DisplayServer.get_name() == "headless":
		return ""
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_png(path)
	return path


# --- Input -------------------------------------------------------------------

func _release_taps() -> void:
	for name: String in _taps.keys():
		if frame >= _taps[name]:
			_taps.erase(name)
			_queue.append([name, false])


func _flush_input() -> void:
	for item: Array in _queue:
		if item[1]:
			_last_press = frame
		var event := _event(item[0], item[1])
		if event:
			Input.parse_input_event(event)
	_queue = []
	Input.flush_buffered_events()


## An action name, a key name such as "Escape", or "click:x,y" in screen pixels.
func _event(name: String, pressed: bool) -> InputEvent:
	if name.begins_with("click:"):
		var click := InputEventMouseButton.new()
		var at := name.trim_prefix("click:").split_floats(",")
		click.position = Vector2(at[0], at[1])
		click.global_position = click.position
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		return click
	if InputMap.has_action(name):
		var action := InputEventAction.new()
		action.action = name
		action.pressed = pressed
		return action
	if OS.find_keycode_from_string(name) == KEY_NONE:
		if pressed:
			push_error("'%s' is neither an input action nor a key name." % name)
		return null
	var key := InputEventKey.new()
	key.keycode = OS.find_keycode_from_string(name)
	key.physical_keycode = key.keycode
	key.pressed = pressed
	return key


# --- Code from the agent -----------------------------------------------------

func _compile(body: String) -> Object:
	if not _compiled.has(body):
		var script := GDScript.new()
		script.source_code = "extends RefCounted\nfunc run(tree: SceneTree, scene, player):\n" + body.indent("\t") + "\n"
		_compiled[body] = script.new() if script.reload() == OK else null
	return _compiled[body]


func _call_compiled(body: String) -> Variant:
	var code := _compile(body)
	return code.run(self, current_scene, get_first_node_in_group("player")) if code else "DID NOT COMPILE: " + body


func _value(expression: String) -> Variant:
	return _call_compiled("return (" + expression + ")")


func _is_true(value: Variant) -> bool:
	if value is String and value.begins_with("DID NOT COMPILE"):
		_left = 0  # Stop at once, so the mistake is seen.
		_step.broken = true
		return false
	return true if value else false


func _run_code(code: String) -> Variant:
	if "\n" not in code.strip_edges() and _is_expression(code):
		return _call_compiled("return (" + code.strip_edges() + ")")
	return _call_compiled(code)


func _is_expression(code: String) -> bool:
	for word in ["return", "var ", "for ", "if ", "while ", "pass"]:
		if code.strip_edges().begins_with(word):
			return false
	return not RegEx.create_from_string("[^=!<>]=[^=]").search(code) and ";" not in code


# --- Reading the world -------------------------------------------------------

func _plain(value: Variant, depth: int) -> Variant:
	match typeof(value):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_STRING: return value
		TYPE_FLOAT: return snappedf(value, 0.001) if is_finite(value) else str(value)
		TYPE_VECTOR2, TYPE_VECTOR2I: return [snappedf(value.x, 0.1), snappedf(value.y, 0.1)]
		TYPE_ARRAY:
			return value.slice(0, 40).map(func(v): return _plain(v, depth + 1)) if depth < 4 else "..."
		TYPE_DICTIONARY:
			if depth >= 4:
				return "..."
			var out := {}
			for key in value.keys().slice(0, 40):
				out[str(key)] = _plain(value[key], depth + 1)
			return out
		TYPE_OBJECT:
			if not is_instance_valid(value):
				return null
			return "%s (%s)" % [value.name, value.get_class()] if value is Node else str(value)
	return str(value)


## Public script variables with simple values: usually health, state, inventory and so on.
func _facts(node: Node) -> Dictionary:
	var out := {"name": String(node.name)}
	if node is Node2D:
		out.at = _plain(node.global_position, 0)
	for property in node.get_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not property.name.begins_with("_"):
			var value = node.get(property.name)
			if typeof(value) in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_STRING_NAME, TYPE_VECTOR2, TYPE_ARRAY, TYPE_DICTIONARY]:
				out[property.name] = _plain(value, 2)
	var sprite := _sprite(node)
	if sprite:
		out.animation = "%s:%d" % [sprite.animation, sprite.frame]
	return out


func describe() -> Dictionary:
	var state := {"scene": current_scene.scene_file_path if current_scene else "", "paused": paused, "text": _visible_text()}
	var player := get_first_node_in_group("player")
	if player:
		state.player = _facts(player)
	var foes := get_nodes_in_group(_foes)
	state.foe_count = foes.size()
	state.foes = foes.slice(0, 6).map(func(foe: Node) -> Dictionary:
		var short := {"name": String(foe.name), "at": _plain(foe.global_position, 0) if foe is Node2D else null, "health": _plain(foe.get(_health), 0)}
		var sprite := _sprite(foe)
		if sprite:
			short.animation = "%s:%d" % [sprite.animation, sprite.frame]
		return short)
	var focus := root.gui_get_focus_owner()
	if focus:
		state.focus = "%s %s" % [focus.name, focus.get("text") if "text" in focus else ""]
	return state


func _visible_text() -> Array:
	var out := []
	# Text painted with draw_string can't be found, so such a node may offer it: func screen_text() -> String
	for node in root.find_children("*", "CanvasItem", true, false):
		if node.has_method("screen_text") and node.is_visible_in_tree() and str(node.screen_text()) != "":
			out.append(str(node.screen_text()))
	for kind in ["Label", "RichTextLabel", "Button"]:
		for node in root.find_children("*", kind, true, false):
			if not node.is_visible_in_tree() or node.text.strip_edges() == "":
				continue
			var alpha := 1.0
			var at: Node = node
			while at is CanvasItem:
				alpha *= at.modulate.a
				at = at.get_parent()
			if alpha > 0.1 and out.size() < 60:
				out.append(node.text)
	return out


func _sprite(node: Node) -> AnimatedSprite2D:
	for child in node.get_children():
		if child is AnimatedSprite2D:
			return child
	return null


# --- Noticing what matters ---------------------------------------------------

func _event_now(kind: String, data := {}) -> void:
	data.kind = kind
	data.t = snappedf(frame / 60.0, 0.01)
	if _events.size() < 1500:
		_events.append(data)


func _watch_world() -> void:
	var path := current_scene.scene_file_path if current_scene else ""
	if path != _scene_path:
		_event_now("scene", {"path": path})
		_scene_path = path
	var player := get_first_node_in_group("player")
	var seen := {}
	for foe: Node in get_nodes_in_group(_foes):
		seen[foe.get_instance_id()] = true
		_watch_node(foe, false)
	if player:
		seen[player.get_instance_id()] = true
		_watch_node(player, true)
	for id: int in _known.keys():
		if not seen.has(id):
			if not _known[id].is_player:
				_event_now("foe_gone", {"who": _known[id].who})
			_known.erase(id)
	_measure_hits()
	if frame % 6 == 0:
		var now := {}
		for text: String in _visible_text():
			now[text] = true
			if not _texts.has(text) and text.length() > 1:
				_event_now("text", {"text": text.left(160)})
		_texts = now


func _watch_node(node: Node, is_player: bool) -> void:
	var id := node.get_instance_id()
	var health = node.get(_health)
	var sprite := _sprite(node)
	if not _known.has(id):
		_known[id] = {"who": node.scene_file_path.get_file().get_basename() if node.scene_file_path else String(node.name), "is_player": is_player, "health": health, "animation": "", "committed": -1}
		if not is_player:
			_event_now("foe_new", {"who": _known[id].who})
	var was: Dictionary = _known[id]
	if sprite and sprite.sprite_frames and sprite.animation != was.animation:
		# Idle and walk loop. Leaving them for a one-shot animation is how a move announces itself.
		var loops := sprite.sprite_frames.has_animation(sprite.animation) and sprite.sprite_frames.get_animation_loop(sprite.animation)
		if loops:
			was.committed = -1
		elif was.committed < 0:
			was.committed = frame
			was.move = String(sprite.animation)
		was.animation = sprite.animation
	if health == null or was.health == null:
		return
	var limit = node.get("max_" + _health)
	if limit != was.get("limit"):
		was.health = minf(was.health, limit) if limit != null else was.health  # A lower maximum is not a hit.
		was.limit = limit
	if health < was.health:
		if is_player:
			_event_now("player_hurt", {"lost": was.health - health, "health": health, "attackers": _attackers(node)})
		else:
			_event_now("foe_hurt", {"who": was.who, "lost": was.health - health, "health": health})
			var camera := root.get_camera_2d()
			_hits.append({"event": _events[-1], "node": weakref(node), "from": node.global_position if node is Node2D else Vector2.ZERO, "start": frame,
				"slow": 0, "shake": 0.0, "push": 0.0, "nodes": get_node_count(), "effects": 0, "offset": camera.offset if camera else Vector2.ZERO})
	was.health = health


## Foes in the middle of a move, nearest first, with how long ago each move began.
func _attackers(player: Node) -> Array:
	var out := []
	for foe: Node in get_nodes_in_group(_foes):
		var was: Dictionary = _known.get(foe.get_instance_id(), {})
		if was.get("committed", -1) >= 0 and foe is Node2D and player is Node2D:
			out.append({"who": was.who, "move": was.move, "warning": snappedf((frame - was.committed) / 60.0, 0.01), "distance": roundi(foe.global_position.distance_to(player.global_position))})
	out.sort_custom(func(a, b): return a.distance < b.distance)
	return out.slice(0, 3)


func _measure_hits() -> void:
	var camera := root.get_camera_2d()
	for hit: Dictionary in _hits.duplicate():
		if Engine.time_scale < 0.9:
			hit.slow += 1
		if camera:
			hit.shake = maxf(hit.shake, camera.offset.distance_to(hit.offset))
		var node = hit.node.get_ref()
		if node is Node2D:
			hit.push = maxf(hit.push, node.global_position.distance_to(hit.from))
		hit.effects = maxi(hit.effects, get_node_count() - hit.nodes)
		if frame - hit.start >= HIT_WINDOW:
			# The event was already sent if a step ended meanwhile, so report on its own.
			_event_now("hit_feedback", {"who": hit.event.who, "lost": hit.event.lost, "freeze_ms": roundi(hit.slow * 1000.0 / 60.0), "shake_px": snappedf(hit.shake, 0.1), "push_px": snappedf(hit.push, 0.1), "new_nodes": hit.effects})
			_hits.erase(hit)


# --- Bots --------------------------------------------------------------------

func _begin_bot(command: Dictionary) -> void:
	var script = load(command.script)
	if script == null or not script.can_instantiate():
		_reply({"error": "Could not load " + command.script})
		return
	_bot = script.new()
	_stages = []
	_step = {"frames": int(command.frames), "until": "", "watch": {}, "every": 1, "shots": [], "hold": [], "tap": []}
	_left = int(command.frames)
	_events = []


func _drive_bot() -> void:
	var stage := str(_bot.stage(self))
	if _stages.is_empty() or _stages[-1].stage != stage:
		_stages.append({"stage": stage, "start": frame, "lost": 0.0})
	_stages[-1].seconds = snappedf((frame - _stages[-1].start) / 60.0, 0.1)
	for event: Dictionary in _events:
		if event.kind == "player_hurt":
			_stages[-1].lost += event.lost
			_bot_hurts.append(event)
	_events = []
	var outcome := str(_bot.outcome(self))
	if outcome != "" or _left <= 1:
		_bot = null
		_left = 0
		_reply({"outcome": outcome if outcome else "out of time", "stages": _stages, "hurts": _bot_hurts, "state": describe()})
		return
	_press_for(_bot.act(self))


func _press_for(act: Dictionary) -> void:
	for name: String in _held.keys():
		if name not in act.get("hold", []):
			_queue.append([name, false])
			_held.erase(name)
	for name: String in act.get("hold", []):
		if not _held.has(name):
			_queue.append([name, true])
			_held[name] = true
	for name: String in act.get("tap", []):
		if not _taps.has(name):
			_queue.append([name, true])
			_taps[name] = frame + TAP_FRAMES
