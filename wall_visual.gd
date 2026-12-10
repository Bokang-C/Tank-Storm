extends Polygon2D

func _ready():
	polygon = PackedVector2Array([
		Vector2(-100, -10),
		Vector2(100, -10),
		Vector2(100, 10),
		Vector2(-100, 10)
	])
	
	color = Color("#64748b")
