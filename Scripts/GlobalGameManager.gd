extends Node

enum FoodType { CHICKEN, FISH, SPAGHETTI, STEAK, WINE, SODA, SALAD, PIZZA, CAKE }

var current_level: int = 1
var current_score: int = 0
var current_combo: int = 0
var lives: int = 3
var max_lives: int = 3

var player_tray: Array[FoodType] = []
var required_orders: Array[FoodType] = []

# BATAS JUMLAH COSTUMER (5)
var base_customer_count: int = 5 
signal lives_changed



func start_new_game():
	current_level = 1
	reset_stats()
	generate_level_orders()
	play_game_music()
	get_tree().change_scene_to_file("res://Scenes/kitchen.tscn")

func reset_stats():
	current_score = 0 # Mulai dari 0
	current_combo = 0
	lives = max_lives
	base_customer_count = 5
	player_tray.clear()

func generate_level_orders():
	required_orders.clear()
	player_tray.clear()
	
	# Use the dynamic count
	for i in range(base_customer_count):
		var random_food = randi() % 9 
		required_orders.append(random_food)

func add_to_tray(food_index: int):
	player_tray.append(food_index)

func add_score(points: int):
	# Poin bisa positif (100) atau negatif (-100)
	current_score += points
	print("Current Score: ", current_score)
	if points > 0:
		current_combo += 1
	else:
		current_combo = 0 # Reset on mistake

func lose_life():
	lives -= 1
	current_combo = 0
	print("Lost life! Remaining: ", lives)
	lives_changed.emit()
	if lives <= 0:
		play_gameover_music()
		get_tree().change_scene_to_file("res://Scenes/GameOver.tscn")

func next_level():
	current_level += 1
	base_customer_count += 5 # INCREASE DIFFICULTY: Add 5 more customers
	generate_level_orders()
	# Keep current_score as is (it persists!)
	get_tree().change_scene_to_file("res://Scenes/kitchen.tscn")

# --- AUDIO SYSTEM ---
var music_player: AudioStreamPlayer

# 1. REPLACE THESE PATHS WITH YOUR ACTUAL MUSIC FILES
var music_menu_path = "res://Assets/Game BGM!/SillyWobblyHustlerMainMenu.wav" 
var music_game_path = "res://Assets/Game BGM!/SillyWobblyHustlerMainBGM.wav"     # Shared for Kitchen & Restaurant
var music_gameover_path = "res://Assets/Game BGM!/SillyWobblyHustlerGameOver.wav"

var stream_menu: AudioStream
var stream_game: AudioStream
var stream_gameover: AudioStream

func _ready():
	# Create the audio player securely in the background
	music_player = AudioStreamPlayer.new()
	add_child(music_player)
	music_player.bus = "Master" # Or "Music" if you have a bus layout
	
	# Preload the music to prevent lag
	if FileAccess.file_exists(music_menu_path): stream_menu = load(music_menu_path)
	if FileAccess.file_exists(music_game_path): stream_game = load(music_game_path)
	if FileAccess.file_exists(music_gameover_path): stream_gameover = load(music_gameover_path)

# --- MUSIC CONTROL FUNCTIONS ---

func play_music(new_stream: AudioStream):
	if not new_stream: return
	
	# Logic: If the requested song is ALREADY playing, don't restart it!
	if music_player.stream == new_stream and music_player.playing:
		return
		
	music_player.stream = new_stream
	music_player.play()

func play_menu_music():
	play_music(stream_menu)

func play_game_music():
	play_music(stream_game)

func play_gameover_music():
	play_music(stream_gameover)

func stop_music():
	music_player.stop()
