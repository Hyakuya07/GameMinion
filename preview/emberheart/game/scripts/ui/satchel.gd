class_name Satchel
extends Screen
## What Wren carries. Spells go into the button slots, two charms can be worn, one supply is ready.

const ROWS := ["spell", "charm", "supply", "boon"]
const TITLES := {"spell": "SPELLS", "charm": "CHARMS", "supply": "SUPPLIES", "boon": "BOONS"}
const SPELL_ACTIONS := ["spell", "spell2", "spell3"]
const LEFT := 78.0
const GAP := 22.0

var _row := 0
var _column := 0


## Await this.
func browse(row := 0) -> void:
	_row = row
	_column = maxi(_items(row).size() - 1, 0) if row == 0 else 0
	open()
	await closed


func _items(row: int) -> Array:
	match ROWS[row]:
		"spell":
			return Run.spells
		"charm":
			return Run.charms
		"supply":
			return Library.SUPPLIES.keys()
	return Run.boons.keys()


func _read() -> void:
	if pressed("satchel") or pressed("pause") or pressed("roll"):
		Sfx.play("move")
		close()
		return
	var down := step("move_up", "move_down")
	var right := step("move_left", "move_right")
	if down or right:
		Sfx.play("move")
		_row = wrapi(_row + down, 0, ROWS.size())
		_column = clampi(_column + right, 0, maxi(_items(_row).size() - 1, 0))
	var items := _items(_row)
	if not items.is_empty():
		var id: String = items[_column]
		if ROWS[_row] == "spell":
			for slot in Run.slot_count:
				if pressed(SPELL_ACTIONS[slot]):
					_use(func() -> void: Run.equip(Run.slots, slot, id))
		if confirmed():
			_choose(ROWS[_row], id)
	queue_redraw()


## The plain confirm button also reaches everything, one step at a time.
func _choose(kind: String, id: String) -> void:
	match kind:
		"spell":
			var slot := wrapi(Run.slots.find(id) + 1, 0, Run.slot_count)
			_use(func() -> void: Run.equip(Run.slots, slot, id))
		"charm":
			if id in Run.worn:
				_use(func() -> void: Run.equip(Run.worn, Run.worn.find(id), ""))
			else:
				var free := maxi(Run.worn.find(""), 0)
				_use(func() -> void: Run.equip(Run.worn, free, id))
		"supply":
			if Run.supplies[id]:
				_use(func() -> void:
					Run.ready_supply = id
					Run.changed.emit())
			else:
				Sfx.play("refuse")


func _use(change: Callable) -> void:
	change.call()
	Sfx.play("confirm")


func _draw() -> void:
	draw_rect(Rect2(0, 0, 320, 180), Color(0.06, 0.05, 0.16, 0.6))
	draw_panel(Rect2(8, 6, 304, 168))
	write("SATCHEL", Vector2(8, 10), Color.WHITE, 304, BANNER)
	for row in ROWS.size():
		var kind: String = ROWS[row]
		var y := 34.0 + row * 23.0
		write(TITLES[kind], Vector2(18, y + 5), Color.WHITE if row == _row else DIM)
		var items := _items(row)
		if items.is_empty():
			write("NONE YET", Vector2(LEFT, y + 5), DIM)
		for i in items.size():
			var at := Vector2(LEFT + i * (GAP if kind != "boon" else minf(GAP, 200.0 / items.size())), y)
			_draw_item(kind, items[i], at, row == _row and i == _column)
	draw_line(Vector2(16, 128.5), Vector2(304, 128.5), Color("b87428"))
	var chosen := _items(_row)
	if chosen.is_empty():
		write({"charm": "CHARMS LIE IN CHESTS ALONG THE ROAD.", "boon": "EMBERS BECOME BOONS WHEN A PLACE IS SAFE."}.get(ROWS[_row], ""), Vector2(18, 132), PALE)
		return
	var entry: Dictionary = Library.table(ROWS[_row])[chosen[_column]]
	write(entry.name, Vector2(18, 132), GOLD)
	write(entry.text.replace("\n", " "), Vector2(18, 144))
	write(_help(chosen[_column]), Vector2(18, 157), PALE)


func _draw_item(kind: String, id: String, at: Vector2, hot: bool) -> void:
	draw_texture(SLOT, at)
	if hot:
		draw_rect(Rect2(at + Vector2(0.5, 0.5), Vector2(19, 19)), Color.WHITE, false, 1.0)
		draw_rect(Rect2(at + Vector2(1.5, 1.5), Vector2(17, 17)), GOLD, false, 1.0)
	var count: int = Run.supplies[id] if kind == "supply" else Run.boons.get(id, 1) if kind == "boon" else 1
	draw_icon(kind, id, at + Vector2(2, 2), 1.0, Color.WHITE if count else Color(1, 1, 1, 0.3))
	var mark := ""
	match kind:
		"spell":
			var slot := Run.slots.find(id)
			mark = Keys.label(SPELL_ACTIONS[slot]) if slot >= 0 else ""
		"charm":
			mark = "ON" if id in Run.worn else ""
		"supply":
			mark = str(count) if count else ""
			if id == Run.ready_supply and count:
				draw_rect(Rect2(at + Vector2(3, 20), Vector2(14, 2)), GOLD)
		"boon":
			mark = str(count) if count > 1 else ""
	write(mark, at + Vector2(21 - text_width(mark), 11), GOLD)


func _help(id: String) -> String:
	match ROWS[_row]:
		"spell":
			var names := []
			for slot in Run.slot_count:
				names.append(Keys.label(SPELL_ACTIONS[slot]))
			return "PRESS %s TO PUT IT ON THAT BUTTON" % " OR ".join(names)
		"charm":
			return "%s: %s   (TWO AT ONCE)" % [Keys.label("attack"), "TAKE OFF" if id in Run.worn else "WEAR"]
		"supply":
			return "%s: MAKE READY   USE IT WITH %s" % [Keys.label("attack"), Keys.label("item")]
	return "ALWAYS ACTIVE"
