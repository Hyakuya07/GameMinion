extends Node2D
## Plain backdrop for judging characters; real tiles come with the world stage.

func _draw() -> void:
	for y in 12:
		for x in 20:
			draw_rect(Rect2(x * 16, y * 16, 16, 16), Color("6b8a5a") if (x + y) % 2 else Color("648355"))
