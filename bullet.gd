extends CharacterBody2D

@export var speed: float = 400.0
@export var max_bounces: int = 5
@export var lifetime: float = 6.0
@export var damage: int = 1

var direction: Vector2 = Vector2.UP
var bounces: int = 0
var shooter: CharacterBody2D

func _draw():
	
	# outer glow
	draw_circle(Vector2.ZERO, 11,
		Color(1.0, 0.65, 0.1, 0.04))
		
	draw_circle(Vector2.ZERO, 8,
		Color(1.0, 0.65, 0.1, 0.12))
		
	draw_circle(Vector2.ZERO, 5,
		Color("#ffb52e"))
		
	# core
	draw_circle(Vector2.ZERO, 3,
		Color("#fff4c2"))
	
func _physics_process(delta):
	lifetime -= delta
	
	if lifetime <= 0:
		queue_free()
		return
	
	velocity = direction * speed
	
	var collision = move_and_collide(velocity * delta)
	
	if collision:
		var collider = collision.get_collider()
	
		# Damage tanks
		if is_instance_valid(collider):
			if collider.has_method("take_damage"):
				collider.take_damage(damage)
				queue_free()
				return
	
		# Ricochet
		if bounces >= max_bounces:
			queue_free()
			return
	
		direction = direction.bounce(
			collision.get_normal()
		).normalized()
	
		bounces += 1
	
		# bullets can damage yourself (and vice versa)
		if bounces == 1 and is_instance_valid(shooter):
			remove_collision_exception_with(shooter)
	
func _ready():
	add_to_group("bullets")
	
