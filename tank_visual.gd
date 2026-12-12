extends Node2D

@export var tank_color: Color = Color("#54efce")

func _draw():
	var c = tank_color
	var dark = c.darkened(0.78)
	
	#outer glow
	draw_circle(Vector2.ZERO, 28,
		Color(c.r, c.g, c.b, 0.05))
	draw_circle(Vector2.ZERO, 24,
		Color(c.r, c.g, c.b, 0.08))
		
	#tracks
	for x in [-20, 10]:
		var track = Rect2(x, -22, 10, 44)
		
		draw_rect(track, Color("#111c29"))
		draw_rect(track, c.darkened(0.3), false, 1.5)
		
		for i in range(7):
			var y = -18 + i * 6
			draw_line(
				Vector2(x + 2, y),
				Vector2(x + 8, y),
				c.darkened(0.4), 2
			)
			
	#body
	draw_rect(Rect2(-12, -19, 24, 38), dark)
	draw_rect(Rect2(-12, -19, 24, 38), c, false, 2)
	
	#panels
	draw_line(Vector2(-8, 13),
		Vector2(8, 13), c, 1.5)
		
	#barrel
	draw_rect(Rect2(-4, -32, 8, 32), dark)
	draw_rect(Rect2(-4, -32, 8, 32), c, false, 1.5)
	draw_rect(Rect2(-6, -32, 12, 5), c)
	
	#turret
	draw_circle(Vector2.ZERO, 11, c)
	draw_circle(Vector2.ZERO, 9, dark)
	draw_circle(Vector2.ZERO, 4, c)
	
	#rear lights
	draw_rect(Rect2(-8, 15, 4, 3), c)
	draw_rect(Rect2(4, 15, 4, 3), c)
	
