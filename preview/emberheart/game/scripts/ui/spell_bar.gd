class_name SpellBar
extends Control
## The spells and the supply under each button. Dark when they can't be used now.

const SLOT := preload("res://assets/sprites/slot.png")

var player: Player


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not player:
		return
	for slot in Run.slot_count:
		var id: String = Run.slots[slot]
		var ready := id != "" and player._spell_wait <= 0.0 and player.can_pay(Library.SPELLS[id].cost)
		_draw_slot(Vector2(5 + slot * 22, 0), "spell", id, Keys.label(Satchel.SPELL_ACTIONS[slot]), ready)
	var count: int = Run.supplies[Run.ready_supply]
	var at := Vector2(295, 0)
	_draw_slot(at, "supply", Run.ready_supply if count else "", Keys.label("item"), true)
	if count > 1:
		_write(str(count), at + Vector2(14, 11))


func _draw_slot(at: Vector2, kind: String, id: String, key: String, ready: bool) -> void:
	draw_texture(SLOT, at)
	if id:
		draw_texture(Library.icon(kind, id), at + Vector2(2, 2), Color.WHITE if ready else Color(0.35, 0.35, 0.5))
	_write(key, at + Vector2(10 - Screen.text_width(key) / 2.0, -9))


func _write(text: String, at: Vector2) -> void:
	draw_string(Screen.SMALL, at.round() + Vector2(0, Screen.SMALL.get_ascent(9)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9)
