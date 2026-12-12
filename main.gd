extends Node2D

const ENEMY_SCENE = preload("res://enemy.tscn")
const MAX_LEVELS: int = 3

const SPAWN_POINTS = [
	Vector2(600, 180),
	Vector2(200, 420),
	Vector2(600, 420)
]

const LEVEL_NAMES = [
	"One Tank",
	"Two Tanks",
	"Tank Storm"
]

@onready var player = $Player
@onready var player_spawn = player.position
@onready var player_spawn_rotation = player.rotation

var current_level: int = 1
var enemies_left: int = 0

var player_hp: int
var enemy_health: Array[int] = []

var round_over: bool = false

var hud = CanvasLayer.new()
var health_label = Label.new()
var result_menu: CenterContainer

func _ready():
	
	# create hud
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(hud)
	
	hud.add_child(health_label)
	health_label.position = Vector2(20, 15)
	
	health_label.add_theme_font_size_override(
		"font_size", 20
	)
	
	# connect player signals
	player.health_changed.connect(
		update_player_health
	)
	
	player.defeated.connect(game_over)
	
	start_level()
	
func start_level():
	round_over = false
	
	# remove bullets from previous round
	for bullet in get_tree().get_nodes_in_group("bullets"):
		bullet.queue_free()
		
	# reset player
	player.position = player_spawn
	player.rotation = player_spawn_rotation
	player.velocity = Vector2.ZERO
	player.cooldown = 0.0
	player.overdrive_used = false
	player.overdrive_remaining = 0.0
	player.modulate = Color.WHITE
	
	player.health = player.max_health
	player_hp = player.health

	# determine no. of enemies
	enemies_left = current_level
	enemy_health.clear()
	
	# spawn enemies
	for i in range(current_level):
		spawn_enemy(i)
		
	update_hud()
	
func spawn_enemy(index: int):
	var enemy = ENEMY_SCENE.instantiate()
	
	enemy.position = SPAWN_POINTS[index]
	enemy.max_health = 3
	
	enemy_health.append(enemy.max_health)
	
	# connect signals for each enemy
	enemy.health_changed.connect(
		update_enemy_health.bind(index)
	)
	
	enemy.defeated.connect(enemy_defeated)
	
	add_child(enemy)
	
func update_player_health(value: int):
	player_hp = value
	update_hud()
	
func update_enemy_health(value: int, index: int):
	enemy_health[index] = value
	update_hud()
	
func update_hud():
	var total_enemy_hp: int = 0
	
	for hp in enemy_health:
		total_enemy_hp += hp
		
	health_label.text = (
		"Level %d/%d - %s\n" % [
			current_level,
			MAX_LEVELS,
			LEVEL_NAMES[current_level - 1]
		]
		+ "Player HP: %d    Enemies: %d    Enemy HP: %d"
		% [player_hp, enemies_left, total_enemy_hp]
	)
	
	if is_instance_valid(player):
		if player.overdrive_remaining > 0.0:
			health_label.text += "\nOVERDRIVE: %.1fs" % (
				player.overdrive_remaining
			)
		elif player.overdrive_used:
			health_label.text += "\nOVERDRIVE DEPLETED"
		else:
			health_label.text += "\nOVERDRIVE READY [SHIFT]"
	
func enemy_defeated():
	if round_over:
		return
		
	enemies_left -= 1
	update_hud()
	
	if enemies_left == 0:
		if current_level >= MAX_LEVELS:
			show_result("CAMPAIGN COMPLETE", false)
		else:
			show_result("LEVEL COMPLETE!", true)
			
func game_over():
	show_result("GAME OVER", false)
	
func show_result(message: String, can_continue: bool):
	if round_over:
		return
		
	round_over = true
	
	result_menu = CenterContainer.new()
	hud.add_child(result_menu)
	
	result_menu.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)
	
	var menu = VBoxContainer.new()
	result_menu.add_child(menu)
	
	var result = Label.new()
	result.text = message
	
	result.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_CENTER
	)
	
	result.add_theme_font_size_override(
		"font_size", 40
	)
	
	menu.add_child(result)
	
	var button = Button.new()
	button.custom_minimum_size = Vector2(220, 50)
	
	if can_continue:
		button.text = "Next Level"
		button.pressed.connect(next_level)
	else:
		button.text = "Play Again"
		button.pressed.connect(restart_game)
	
	menu.add_child(button)
	
	get_tree().paused = true
	
func next_level():
	if is_instance_valid(result_menu):
		result_menu.hide()
		result_menu.queue_free()
		
	current_level += 1
	
	start_level()
	
	get_tree().paused = false
	
func restart_game():
	get_tree().paused = false
	get_tree().reload_current_scene()
	
func _process(_delta):
	update_hud()
	
