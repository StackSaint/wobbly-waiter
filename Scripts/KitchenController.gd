extends Control

@export_group("References")
@export var orders_container: Container 
@export var timer_label: Label

@export_group("UI Assets")
@export var food_icons: Array[Texture2D]
@export var custom_font: FontFile 

# Variables
var time_left: float = 30.0
var is_timer_running: bool = true

func _ready():
	# Generate orders if they don't exist yet
	if GameManager.required_orders.is_empty():
		GameManager.generate_level_orders()
	
	setup_orders_ui()
	
	# Reset timer
	time_left = 30.0
	is_timer_running = true

func _process(delta):
	if is_timer_running:
		time_left -= delta
		
		# Update Timer Label
		if timer_label:
			var seconds = int(time_left)
			timer_label.text = "Time: " + str(seconds)
		
		# Time's Up Logic
		if time_left <= 0:
			time_left = 0
			is_timer_running = false
			print("Time is up!")
			GameManager.lose_life()

func setup_orders_ui():
	# Clear old order icons
	for child in orders_container.get_children():
		child.queue_free()
	
	# Count required food
	var food_counts = {}
	for food_id in GameManager.required_orders:
		if food_id in food_counts: food_counts[food_id] += 1
		else: food_counts[food_id] = 1
			
	# Create icons
	for food_id in food_counts:
		var count = food_counts[food_id]
		
		var slot = HBoxContainer.new()
		slot.add_theme_constant_override("separation", 25)
		
		var icon = TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.custom_minimum_size = Vector2(100, 100) 
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if food_icons.size() > food_id:
			icon.texture = food_icons[food_id]
		
		var label = Label.new()
		label.text = "x " + str(count)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if custom_font: label.add_theme_font_override("font", custom_font)
		label.add_theme_font_size_override("font_size", 40)
		
		slot.add_child(icon)
		slot.add_child(label)
		
		orders_container.add_child(slot)

# --- SIGNALS ---

func _on_food_button_pressed(food_index: int):
	# 1. Add food to the tray
	GameManager.player_tray.append(food_index)
	
	print("Food added. Tray size: ", GameManager.player_tray.size())
	
	# 2. CHECK: Have we collected enough food?
	if GameManager.player_tray.size() >= GameManager.base_customer_count:
		print("Tray full! Moving to Restaurant...")
		get_tree().change_scene_to_file("res://Scenes/restaurant.tscn")

# Helper to link buttons (Connect these in Editor!)
func _on_chicken_button_pressed(): _on_food_button_pressed(0)
func _on_fish_button_pressed(): _on_food_button_pressed(1)
func _on_spaghetti_button_pressed(): _on_food_button_pressed(2)
func _on_steak_button_pressed(): _on_food_button_pressed(3)
func _on_wine_button_pressed(): _on_food_button_pressed(4)
func _on_soda_button_pressed(): _on_food_button_pressed(5)
func _on_salad_button_pressed(): _on_food_button_pressed(6)
func _on_pizza_button_pressed(): _on_food_button_pressed(7)
func _on_cake_button_pressed(): _on_food_button_pressed(8)
