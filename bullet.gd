extends CharacterBody2D

@export var speed: float = 400.0
@export var max_bounces: int = 5
@export var lifetime: float = 6.0
@export var damage: int = 1

var direction: Vector2 = Vector2.UP
var bounces: int = 0
var shooter: CharacterBody2D

const IMPACT_SCENE = preload("res://impact.tscn")

func _draw():
	var backward = -direction.rotated(-global_rotation)
	
	# glowing trail
	for i in range(20):
		var distance = float(i) * 1.8
		var alpha = (1.0 - float(i) / 20.0) * 0.2
		
		draw_circle(
			backward * distance,
			5.0 - float(i) * 0.18,
			Color(1.0, 0.65, 0.1, alpha)
		)
		
	# bullet glow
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
				if collider.health <= damage:
					spawn_impact(collider.global_position, 2)
				else:
					spawn_impact(global_position, 1)
					
				collider.take_damage(damage)
				queue_free()
				return
	
		# Ricochet
		spawn_impact(global_position, 0)
		
		if bounces >= max_bounces:
			queue_free()
			return
	
		direction = direction.bounce(
			collision.get_normal()
		).normalized()
		
		queue_redraw()
	
		bounces += 1
	
		# bullets can damage yourself (and vice versa)
		if bounces == 1 and is_instance_valid(shooter):
			remove_collision_exception_with(shooter)
	
func _ready():
	add_to_group("bullets")
	get_tree().current_scene.play_sfx("shoot")
	
func spawn_impact(point: Vector2, kind: int):
	var names = ["bounce", "hit", "explosion"]
	get_tree().current_scene.play_sfx(names[kind])
	
	var effect = IMPACT_SCENE.instantiate()
	
	if kind == 0:
		# ricochet
		effect.burst_radius = 12.0
		effect.duration = 0.18
		
	elif kind == 1:
		# tank damage
		effect.burst_radius = 28.0
		effect.duration = 0.3
		effect.tint = Color("#ff7254")
		
	else:
		#tank destruction
		effect.burst_radius = 65.0
		effect.duration = 0.65
		effect.tint = Color("#ff9e45")
		
	get_tree().current_scene.add_child(effect)
	effect.global_position = point
	
