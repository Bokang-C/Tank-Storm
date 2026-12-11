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

@export var cell_size: int = 20
@export var tank_clearance: float = 30.0

const BULLET_SCENE = preload("res://bullet.tscn")

var player: Node2D
var cooldown: float = 0.0

var astar = AStarGrid2D.new()
var grid_ready: bool = false
var path = PackedVector2Array()
var path_timer: float = 0.0

func _physics_process(delta):
	if not grid_ready:
		build_navigation_grid()
		grid_ready = true
	
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group(
			"player"
		) as Node2D

	if not is_instance_valid(player):
		return

	cooldown = maxf(0.0, cooldown - delta)

	var offset = player.global_position - global_position
	var distance = offset.length()
	var can_see_player = has_line_of_sight()
	
	velocity = Vector2.ZERO
	
	# decide to attack or navigate
	if can_see_player and distance <= preferred_distance:
		path.clear()
		path_timer = 0.0
		
		turn_to(player.global_position, delta)
		
	else:
		path_timer -= delta
		
		if path_timer <= 0:
			update_path()
			path_timer = 0.4
			
		follow_path(delta)
		
	move_and_slide()
	
	# enemy only fires when aimed correctly.
	offset = player.global_position - global_position
	var target_angle = offset.angle() + PI / 2
	
	var angle_error = absf(angle_difference(
		global_rotation, target_angle
	))
	
	if offset.length() <= attack_range:
		if angle_error < 0.15 and has_line_of_sight():
			if cooldown <= 0:
				shoot()
				cooldown = fire_cooldown
				
func build_navigation_grid():
	var start_cell = Vector2i(
		floori(100.0 / cell_size),
		floori(100.0 / cell_size)
	)
	
	var end_cell = Vector2i(
		ceili(700.0 / cell_size),
		ceili(500.0 / cell_size)
	)
	
	astar.region = Rect2i(
		start_cell,
		end_cell - start_cell + Vector2i.ONE
	)
	
	astar.cell_size = Vector2(cell_size, cell_size)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.update()
	
	var check_shape = CircleShape2D.new()
	check_shape.radius = tank_clearance
	
	var query = PhysicsShapeQueryParameters2D.new()
	query.shape = check_shape
	query.collision_mask = 1
	
	var space = get_world_2d().direct_space_state
	
	for x in range(start_cell.x, end_cell.x + 1):
		for y in range(start_cell.y, end_cell.y + 1):
			var cell = Vector2i(x, y)
			var point = Vector2(cell) * cell_size
			
			query.transform = Transform2D(0.0, point)
			
			if not space.intersect_shape(query, 1).is_empty():
				astar.set_point_solid(cell, true)
				
func nearest_walkable_cell(pos: Vector2) -> Vector2i:
	var best_cell = Vector2i(-1, -1)
	var best_distance: float = INF
	
	for x in range(astar.region.position.x, astar.region.end.x):
		for y in range(astar.region.position.y, astar.region.end.y):
			var cell = Vector2i(x, y)
			
			if astar.is_point_solid(cell):
				continue
				
			var point = Vector2(cell) * cell_size
			var distance = pos.distance_squared_to(point)
			
			if distance < best_distance:
				best_distance = distance
				best_cell = cell
				
	return best_cell
	
func update_path():
	var start = nearest_walkable_cell(global_position)
	var target = nearest_walkable_cell(player.global_position)
	
	if not astar.region.has_point(start):
		return
		
	if not astar.region.has_point(target):
		return
		
	path = astar.get_point_path(start, target)
	
	if path.size() > 1:
		if global_position.distance_to(path[0]) < 12.0:
			path.remove_at(0)
			
func follow_path(delta):
	while not path.is_empty():
		if global_position.distance_to(path[0]) > 5.0:
			break
		path.remove_at(0)
		
	if path.is_empty():
		return
		
	var next_point = path[0]
	var offset = next_point - global_position
	
	turn_to(next_point, delta)
	
	var target_angle = offset.angle() + PI / 2
	
	var angle_error = absf(angle_difference(
		global_rotation, target_angle
	))
	
	if angle_error < 0.15:
		var speed = minf(
			move_speed,
			offset.length() / delta
		)
		
		velocity = offset.normalized() * speed
		
func turn_to(target: Vector2, delta: float):
	var offset = target - global_position
	
	if offset.length_squared() < 0.01:
		return
		
	var target_angle = offset.angle() + PI / 2
	
	global_rotation = rotate_toward(
		global_rotation,
		target_angle,
		turn_speed * delta
	)
	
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
		
