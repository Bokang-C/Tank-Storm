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

@export var enable_ricochet_ai: bool = true
@export var ricochet_range: float = 700.0
@export var ricochet_detection_range: float = 400.0
@export var ricochet_samples: int = 120
@export var ricochet_scan_interval: float = 0.25

@export var enable_dodge_ai: bool = true
@export var dodge_prediction_time: float = 1.0
@export var dodge_detection_radius: float = 40.0
@export var dodge_distance: float = 65.0
@export var dodge_speed: float = 150.0
@export var dodge_turn_speed: float = 5.0

var dodge_target: Vector2 = Vector2.ZERO
var dodge_timer: float = 0.0

var ricochet_angle: float = INF
var ricochet_timer: float = 0.0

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
	
	# bullet avoidance has highest priority
	if handle_dodge(delta):
		move_and_slide()
		return
		
	var offset = player.global_position - global_position
	var distance = offset.length()
	var can_see_player = has_line_of_sight()
	
	velocity = Vector2.ZERO
	
	ricochet_timer -= delta
	
	#search to ricochet
	if enable_ricochet_ai and not can_see_player \
		and distance <= ricochet_detection_range:
			
		if ricochet_timer <= 0.0:
			ricochet_angle = find_ricochet_angle()
			ricochet_timer = ricochet_scan_interval
			
	else:
		ricochet_angle = INF
		ricochet_timer = 0.0
	
	# direct attack
	if can_see_player and distance <= preferred_distance:
		path.clear()
		path_timer = 0.0
		
		turn_to(player.global_position, delta)
	
	# ricochet
	elif ricochet_angle != INF:	
		path_timer = 0.0
		
		global_rotation = rotate_toward(
			global_rotation,
			ricochet_angle,
			turn_speed * delta
		)
		
		var aim_error = absf(angle_difference(
			global_rotation, ricochet_angle
		))
		
		move_and_slide()
		
		if aim_error < 0.03 and cooldown <= 0.0:
			
			# verify shot first
			if test_ricochet(global_rotation) != INF:
				shoot()
				cooldown = fire_cooldown
				
				print("Ricochet shot fired")
			else:
				ricochet_angle = INF
				ricochet_timer = 0.0
				
		return
		
	# pathfinding
	else:
		path_timer -= delta
		
		if path_timer <= 0.0:
			update_path()
			path_timer = 0.4
			
		follow_path(delta)
		
	move_and_slide()
	
	# normal shooting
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
		
func cast_shot_ray(
	from: Vector2,
	to: Vector2,
	mask: int
) -> Dictionary:
	
	var query = PhysicsRayQueryParameters2D.create(
		from, to, mask
	)
	
	query.hit_from_inside = true
	
	return get_world_2d().direct_space_state.intersect_ray(
		query
	)
	
func test_ricochet(angle: float) -> float:
	var direction = Vector2.UP.rotated(angle)
	var muzzle_distance: float = $Muzzle.position.length()
	
	#find first wall
	var first_hit = cast_shot_ray(
		global_position,
		global_position + direction * (
			ricochet_range + muzzle_distance
		),
		3
	)
	
	if first_hit.is_empty():
		return INF
		
	# reject direct hits
	if first_hit["collider"] == player:
		return INF
		
	var normal: Vector2 = first_hit["normal"]
	var wall_point: Vector2 = first_hit["position"]
	
	var incidence = -direction.dot(normal)
	
	if incidence < 0.1:
		return INF
		
	# projectile approx. radius
	var bounce_point = wall_point - direction * (
		4.5 / incidence
	)
	
	var muzzle_position = global_position \
		+ direction * muzzle_distance
		
	var first_distance = (
		bounce_point - muzzle_position
	).dot(direction)
	
	if first_distance <= 0.0:
		return INF
		
	var remaining = ricochet_range - first_distance
	
	if remaining <= 0.0:
		return INF
		
	# calculate reflected direction
	var reflected = direction.bounce(normal).normalized()
	
	var second_start = bounce_point + normal * 0.5
	
	var second_hit = cast_shot_ray(
		second_start,
		second_start + reflected * remaining,
		11
	)
	
	if second_hit.is_empty():
		return INF
		
	#reflected shot must hit player first
	if second_hit["collider"] != player:
		return INF
		
	var second_distance = second_start.distance_to(
		second_hit["position"]
	)
	
	return first_distance + second_distance
	
func find_ricochet_angle() -> float:
	var best_angle: float = INF
	var best_distance: float = INF
	
	for i in range(ricochet_samples):
		var angle = TAU * float(i) / ricochet_samples
		var distance = test_ricochet(angle)
		
		if distance < best_distance:
			best_distance = distance
			best_angle = angle
			
	return best_angle
	
func find_dodge_direction() -> Vector2:
	var best_direction = Vector2.ZERO
	var earliest_threat: float = INF
	
	for bullet in get_tree().get_nodes_in_group("bullets"):
		
		if bullet.is_queued_for_deletion():
			continue
			
		# ignore own unbounced bullets
		if is_instance_valid(bullet.shooter):
			if bullet.shooter == self and bullet.bounces == 0:
				continue
				
		var bullet_velocity: Vector2 = (
			bullet.direction * bullet.speed
		)
		
		var relative_position: Vector2 = (
			global_position - bullet.global_position
		)
		
		var speed_squared = bullet_velocity.length_squared()
		
		if speed_squared < 0.01:
			continue
			
		# predict time of closest approach
		var time_to_hit = (
			relative_position.dot(bullet_velocity)
			/ speed_squared
		)
		
		if time_to_hit <= 0.0:
			continue
			
		if time_to_hit > dodge_prediction_time:
			continue
			
		var closest_point: Vector2 = (
			bullet.global_position
			+ bullet_velocity * time_to_hit
		)
		
		var miss_distance = global_position.distance_to(
			closest_point
		)
		
		if miss_distance > dodge_detection_radius:
			continue
			
		# ignore bullets blocked by walls
		if not cast_shot_ray(
			bullet.global_position,
			closest_point,
			1
		).is_empty():
			continue
			
		if time_to_hit >= earliest_threat:
			continue
			
		# perpendicular dodge directions
		var perpendicular = Vector2(
			-bullet_velocity.y,
			bullet_velocity.x
		).normalized()
		
		if (global_position - closest_point).dot(
			perpendicular
		) < 0.0:
			perpendicular = -perpendicular
			
		# check unoblocked direction
		if not test_move(
			global_transform,
			perpendicular * dodge_distance
		):
			best_direction = perpendicular
			earliest_threat = time_to_hit
			
		elif not test_move(
			global_transform,
			-perpendicular * dodge_distance
		):
			best_direction = -perpendicular
			earliest_threat = time_to_hit
			
	return best_direction
	
func handle_dodge(delta: float) -> bool:
	if not enable_dodge_ai:
		dodge_timer = 0.0
		return false
		
	dodge_timer = maxf(0.0, dodge_timer - delta)
	
	if dodge_timer <= 0.0:
		var direction = find_dodge_direction()
		
		if direction == Vector2.ZERO:
			return false
			
		dodge_target = global_position + (
			direction * dodge_distance
		)
		
		dodge_timer = 1.0
		
		print("Dodging bullet")
		
	var offset = dodge_target - global_position
	
	if offset.length() < 5.0:
		dodge_timer = 0.0
		return false
		
	var target_angle = offset.angle() + PI / 2
	var reverse_angle = target_angle + PI
	var drive_direction: float = 1.0
	
	# reverse if less rotation (rotation is slow)
	if absf(angle_difference(global_rotation, reverse_angle)) \
		< absf(angle_difference(global_rotation, target_angle)):
		target_angle = reverse_angle
		drive_direction = -1.0
		
	global_rotation = rotate_toward(
		global_rotation,
		target_angle,
		dodge_turn_speed * delta
	)
	
	var angle_error = absf(angle_difference(
		global_rotation,
		target_angle
	))
	
	velocity = Vector2.ZERO
	
	if angle_error < 0.2:
		var speed = minf(
			dodge_speed,
			offset.length() / delta
		)
		
		velocity = Vector2.UP.rotated(global_rotation) \
			* speed * drive_direction
			
	path_timer = 0.0
	ricochet_timer = 0.0
	
	return true
	
