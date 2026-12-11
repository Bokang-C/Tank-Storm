extends Node2D

@onready var player = $Player
@onready var enemy = $Enemy

var player_hp: int
var enemy_hp: int
var round_over: bool = false

var hud = CanvasLayer.new()
var health_label = Label.new()

func _ready():
	player_hp = player.health
	enemy_hp = enemy.health
	
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(hud)
	
	hud.add_child(health_label)
	health_label.position = Vector2(20, 20)
	health_label.add_theme_font_size_override(
		"font_size", 24
	)
	
	player.health_changed.connect(
		update_player_health
	)
	
	enemy.health_changed.connect(
		update_enemy_health
	)
	
	player.defeated.connect(game_over)
	enemy.defeated.connect(victory)
	
	update_hud()
	
func update_player_health(value: int):
	player_hp = value
	update_hud()
	
func update_enemy_health(value: int):
	enemy_hp = value
	update_hud()
	
func update_hud():
	health_label.text = "Player HP: %d    Enemy HP: %d" % [
		player_hp, enemy_hp
	]
	
func victory():
	end_game("VICTORY")
	
func game_over():
	end_game("GAME OVER")
	
func end_game(message: String):
	if round_over:
		return

	round_over = true

	var center = CenterContainer.new()
	hud.add_child(center)
	center.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)
	
	var menu = VBoxContainer.new()
	center.add_child(menu)

	var result = Label.new()
	result.text = message
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result.add_theme_font_size_override(
		"font_size", 48
	)
	menu.add_child(result)
	
	var restart = Button.new()
	restart.text = "Play Again"
	restart.custom_minimum_size = Vector2(200, 50)
	restart.pressed.connect(restart_game)
	menu.add_child(restart)
	
	get_tree().paused = true
	
func restart_game():
	get_tree().paused = false
	get_tree().reload_current_scene()
