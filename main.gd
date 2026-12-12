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

var sounds: Dictionary = {}

var current_level: int = 1
var enemies_left: int = 0

var player_hp: int
var enemy_health: Array[int] = []

var round_over: bool = false

var hud = CanvasLayer.new()
var health_label = Label.new()
var result_menu: CenterContainer

func _ready():
	
	prepare_sounds()
	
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
	show_start_menu()
	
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
	
func prepare_sounds():
	sounds["shoot"] = make_sound(650.0, 0.09, 0.1)
	sounds["bounce"] = make_sound(1200.0, 0.06, 0.0)
	sounds["hit"] = make_sound(180.0, 0.18, 0.4)
	sounds["explosion"] = make_sound(85.0, 0.5, 0.7)
	
func make_sound(frequency: float, duration: float,
		noise: float) -> AudioStreamWAV:
	
	var rate: int = 22050
	var count: int = int(rate * duration)
	
	var data = PackedByteArray()
	data.resize(count * 2)
	
	var phase: float = 0.0
	
	for i in range(count):
		var progress = float(i) / float(count)
		var envelope = pow(1.0 - progress, 2.0)
		
		phase += TAU * frequency * (
			1.0 - progress * 0.7
		) / rate
		
		var sample = (
			sin(phase) * (1.0 - noise)
			+ randf_range(-1.0, 1.0) * noise
		) * envelope * 0.65
		
		data.encode_s16(i * 2, int(sample * 32767))
		
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = data
	
	return stream
	
func play_sfx(sound_name: String):
	if not sounds.has(sound_name):
		return
		
	var audio = AudioStreamPlayer.new()
	
	audio.stream = sounds[sound_name]
	audio.volume_db = -16.0
	audio.process_mode = Node.PROCESS_MODE_ALWAYS
	
	add_child(audio)
	
	audio.finished.connect(audio.queue_free)
	audio.play()
	
func show_start_menu():
	var background = ColorRect.new()
	background.color = Color("#0a1019")
	
	hud.add_child(background)
	
	background.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)
	
	var center = CenterContainer.new()
	background.add_child(center)
	
	center.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)
	
	var menu = VBoxContainer.new()
	menu.add_theme_constant_override("separation", 12)
	center.add_child(menu)
	
	var title = Label.new()
	title.text = "TANK STORM"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 52)
	title.add_theme_color_override(
		"font_color", Color("#54efce")
	)
	menu.add_child(title)
	
	var subtitle = Label.new()
	subtitle.text = "O V E R D R I V E"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 22)
	subtitle.add_theme_color_override(
		"font_color", Color("#ffc456")
	)
	menu.add_child(subtitle)
	
	var start = Button.new()
	start.text = "START GAME"
	start.custom_minimum_size = Vector2(280, 55)
	menu.add_child(start)
	
	var controls = Label.new()
	controls.text = (
		"Up / Down - Drive and Reverse\n"
		+ "Left / Right - Rotate\n"
		+ "SPACE - Shoot\n"
		+ "SHIFT - Activate Overdrive\n\n"
		+ "Destroy all enemies to advance.\n"
	)
	controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls.add_theme_font_size_override("font_size", 16)
	menu.add_child(controls)
	
	start.pressed.connect(func():
		background.hide()
		background.queue_free()
		get_tree().paused = false
	)
	
	get_tree().paused = true
