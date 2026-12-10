extends CharacterBody2D

@export var speed: float = 400.0
@export var max_bounces: int = 5
@export var lifetime: float = 6.0

var direction: Vector2 = Vector2.UP
var bounces: int = 0

func _draw():
	draw_circle(Vector2.ZERO, 4.0, Color.YELLOW)

func _physics_process(delta):
	lifetime -= delta

	if lifetime <= 0:
		queue_free()
		return

	velocity = direction * speed

	var collision = move_and_collide(velocity * delta)

	if collision:
		direction = direction.bounce(
			collision.get_normal()
		).normalized()

		bounces += 1

		if bounces > max_bounces:
			queue_free()
