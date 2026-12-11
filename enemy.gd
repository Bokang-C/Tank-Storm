extends CharacterBody2D

signal health_changed(new_health: int)
signal defeated

@export var max_health: int = 3
@onready var health: int = max_health

@export var move_speed: float = 100.0
@export var turn_speed: float = 2.5
@export var fire_cooldown: float = 1.5
@export var attack_range: float = 350.0
@export var preferred_distance: float = 180.0

const BULLET_SCENE = preload("res://bullet.tscn")

var player: Node2D
var cooldown: float = 0.0

func _physics_process(delta):
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group(
            "player"
		) as Node2D

	if not is_instance_valid(player):
		return

	cooldown = maxf(0.0, cooldown - delta)

	var offset = player.global_position - global_position
	var distance = offset.length()

	# Turn toward player
	var target_angle = offset.angle() + PI / 2

	global_rotation = rotate_toward(
		global_rotation,
		target_angle,
		turn_speed * delta
	)

	var angle_error = absf(angle_difference(
		global_rotation, target_angle
	))

	var can_see_player = has_line_of_sight()

	# Go towards player
	if distance > preferred_distance or not can_see_player:
		if angle_error < 0.5:
			velocity = Vector2.UP.rotated(
				global_rotation
			) * move_speed
		else:
			velocity = Vector2.ZERO
	else:
		velocity = Vector2.ZERO

	move_and_slide()

	# Shoot at player
	if distance <= attack_range:
		if angle_error < 0.15 and can_see_player:
			if cooldown <= 0:
				shoot()
				cooldown = fire_cooldown

func has_line_of_sight() -> bool:
	var query = PhysicsRayQueryParameters2D.create(
		global_position,
		player.global_position,
		1
	)

	var result = get_world_2d().direct_space_state.intersect_ray(
		query
	)

	return result.is_empty()

# Prevent bullet from immediately damaging tank that shot it
func shoot():
	var bullet = BULLET_SCENE.instantiate()

	bullet.direction = Vector2.UP.rotated(global_rotation)
	bullet.shooter = self

	get_tree().current_scene.add_child(bullet)

	bullet.global_position = $Muzzle.global_position
	bullet.add_collision_exception_with(self)

func take_damage(amount: int):
	if health <= 0:
		return

	health = maxi(0, health - amount)
	health_changed.emit(health)

	if health == 0:
		defeated.emit()
		queue_free()
