class_name ManaBar
extends Control
## One segment for each 25 mana, so the bar can grow and spell costs can be counted.

const SEGMENT := 25.0
const WIDTH := 13

var value := 100.0
var max_value := 100.0


func show_mana(amount: float, most: float) -> void:
	value = amount
	max_value = most
	queue_redraw()


func _draw() -> void:
	var count := int(max_value / SEGMENT)
	draw_rect(Rect2(0, 0, count * WIDTH + 1, 8), Color("1a1526"))
	for i in count:
		var box := Rect2(1 + i * WIDTH, 1, WIDTH - 1, 6)
		var full := clampf((value - i * SEGMENT) / SEGMENT, 0.0, 1.0)
		draw_rect(box, Color("2b2f5a"))
		var fill := Rect2(box.position, Vector2(roundf(box.size.x * full), box.size.y))
		# A whole segment is bright: that is what a spell can spend.
		draw_rect(fill, Color("78a8d8") if full >= 1.0 else Color("4a63a4"))
		if full >= 1.0:
			draw_rect(Rect2(box.position, Vector2(box.size.x, 2)), Color("a9d6e6"))
