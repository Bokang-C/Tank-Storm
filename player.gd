extends CharacterBody2D

signal health_changed(new_health: int)
signal defeated

@export var max_health: int = 3
@onready var health: int = max_health

@export var move_speed: float = 180.0
@export var turn_speed: float = 3.0
@export var fire_cooldown: float = 0.4

const BULLET_SCENE = preload("res://bullet.tscn")

var cooldown: float = 0.0

func _physics_process(delta):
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
		* move_direction * move_speed

	move_and_slide()

	# Shooting
	cooldown = maxf(0.0, cooldown - delta)

	if Input.is_action_pressed("shoot") and cooldown <= 0:
		shoot()
		cooldown = fire_cooldown

# Prevent bullet from immediately damaging tank that shot it
func shoot():
	var bullet = BULLET_SCENE.instantiate()

	bullet.direction = Vector2.UP.rotated(global_rotation)
	bullet.shooter = self

	get_tree().current_scene.add_child(bullet)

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
