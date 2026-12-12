extends CharacterBody2D

signal health_changed(new_health: int)
signal defeated

@export var max_health: int = 3
@onready var health: int = max_health

@export var move_speed: float = 180.0
@export var turn_speed: float = 3.0
@export var fire_cooldown: float = 0.4

@export var overdrive_duration: float = 11.0

const BULLET_SCENE = preload("res://bullet.tscn")

var cooldown: float = 0.0

var overdrive_remaining: float = 0.0
var overdrive_used: bool = false

func _physics_process(delta):
	
	overdrive_remaining = maxf(
		0.0, overdrive_remaining - delta
	)
	
	# activate overdrive
	if Input.is_action_just_pressed("overdrive"):
		if not overdrive_used:
			overdrive_used = true
			overdrive_remaining = overdrive_duration
			
	var active = overdrive_remaining > 0.0
	
	var speed_multiplier = 1.5 if active else 1.0
	var fire_multiplier = 3.0 if active else 1.0
	
	# visual
	modulate = Color(1.5, 1.2, 0.5) if active else Color.WHITE
	
	# Rotations
	var turn_direction = Input.get_axis(
		"turn_left", "turn_right"
	)
	
	rotation += turn_direction * turn_speed * delta
	
	# Movement
	var move_direction = Input.get_axis(
		"move_backward", "move_forward"
	)
	
	velocity = Vector2.UP.rotated(rotation) \
		* move_direction * move_speed * speed_multiplier
	
	move_and_slide()
	
	# Shooting
	cooldown = maxf(0.0, cooldown - delta)
	
	if Input.is_action_pressed("shoot") and cooldown <= 0:
		shoot()
		cooldown = fire_cooldown / fire_multiplier
	
func shoot():
	var bullet = BULLET_SCENE.instantiate()
	
	bullet.direction = Vector2.UP.rotated(global_rotation)
	bullet.shooter = self
	
	if overdrive_remaining > 0.0:
		bullet.max_bounces = 11
		bullet.lifetime = 11.0
	
	get_tree().current_scene.add_child(bullet)
	
	# Prevent bullet from immediately damaging tank that shot it
	bullet.global_position = $Muzzle.global_position
	bullet.add_collision_exception_with(self)
	
func _ready():
	add_to_group("player")
	
func take_damage(amount: int):
	if health <= 0:
		return
	
	health = maxi(0, health - amount)
	health_changed.emit(health)
	
	if health == 0:
		defeated.emit()
		queue_free()
