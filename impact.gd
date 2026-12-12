extends Node2D

var age: float = 0.0
var duration: float = 0.25
var burst_radius: float = 20.0
var tint: Color = Color("#ffc456")

func _ready():
	z_index = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	
func _process(delta):
	age += delta
	queue_redraw()
	
	if age >= duration:
		queue_free()
		
func _draw():
	var progress = clampf(age / duration, 0.0, 1.0)
	var fade = 1.0 - progress
	
	var c = Color(tint.r, tint.g, tint.b, fade)
	
	# expanding wave
	draw_arc(
		Vector2.ZERO,
		maxf(1.0, burst_radius * progress),
		0.0, TAU, 32,
		c, 2.0, true
	)
	
	# centre flash
	draw_circle(
		Vector2.ZERO,
		burst_radius * 0.3 * fade,
		Color(1.0, 0.9, 0.6, fade)
	)
	
	# sparks
	for i in range(12):
		var angle = TAU * float(i) / 12.0
		var dir = Vector2.RIGHT.rotated(angle)
		var distance = burst_radius * progress
		
		draw_line(
			dir * distance * 0.65,
			dir * (distance + 5.0),
			c, 2.0, true
		)
