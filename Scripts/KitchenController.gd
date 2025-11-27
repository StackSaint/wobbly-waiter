extends Control

@export_group("References")
@onready var orders_container = $Panel/RequiredOrdersGrid
var picked_count: int = 0


@export_group("UI Assets")
@export var food_icons: Array[Texture2D]
@export var custom_font: FontFile 
@export var kitchen_timer_label: Label

var time_left: float = 30.0
var is_timer_running: bool = true

func _ready():
	GameManager.play_game_music()
	if GameManager.required_orders.is_empty():
		GameManager.generate_level_orders()
	
	for child in orders_container.get_children():
		child.queue_free()
	
	# 1. COUNT THE FOODS
	# Result looks like: { 0: 2, 1: 1, 3: 2 } (Food ID : Count)
	var food_counts = {}
	for food_id in GameManager.required_orders:
		if food_id in food_counts:
			food_counts[food_id] += 1
		else:
			food_counts[food_id] = 1
			
	# 2. CREATE UI FOR EACH GROUP
	for food_id in food_counts:
		var count = food_counts[food_id]
		
		# Create a horizontal container for [Icon] [xN]
		var slot = HBoxContainer.new()
		slot.add_theme_constant_override("separation", 10)
		
		# Create Icon
		var icon = TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.custom_minimum_size = Vector2(150, 150) # Adjust size as needed
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if food_icons.size() > food_id:
			icon.texture = food_icons[food_id]
		
		# Create Label "x 2"
		var label = Label.new()
		label.text = "x " + str(count)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		
		# Setup Font Settings
		if custom_font:
			label.add_theme_font_override("font", custom_font)
		label.add_theme_font_size_override("font_size", 40) # Adjust Text Size
		
		# Add to Scene
		slot.add_child(icon)
		slot.add_child(label)
		
		orders_container.add_child(slot)
	
	setup_orders_ui()
	update_tray_ui()
	time_left = 30.0
	is_timer_running = true
	
func _on_food_button_pressed(food_index: int):
	if GameManager.player_tray.size() < GameManager.required_orders.size():
		GameManager.add_to_tray(food_index)
		picked_count += 1
	
		if picked_count >= GameManager.required_orders.size():
			get_tree().change_scene_to_file("res://Scenes/restaurant.tscn")
	GameManager.player_tray.append(food_index)
	update_tray_ui()

# CONNECT THESE TO BUTTONS
func _on_chicken_button_pressed(): _on_food_button_pressed(0)
func _on_fish_button_pressed():    _on_food_button_pressed(1)
func _on_spaghetti_button_pressed(): _on_food_button_pressed(2)
func _on_steak_button_pressed():   _on_food_button_pressed(3)
func _on_wine_button_pressed():    _on_food_button_pressed(4)
func _on_soda_button_pressed():    _on_food_button_pressed(5)
func _on_salad_button_pressed():   _on_food_button_pressed(6)
func _on_pizza_button_pressed():   _on_food_button_pressed(7)
func _on_cake_button_pressed():    _on_food_button_pressed(8)

func _process(delta):
	# 4. HANDLE TIMER
	if is_timer_running:
		time_left -= delta
		if kitchen_timer_label:
			# Format as "00:00"
			var seconds = int(time_left)
			kitchen_timer_label.text = "Time: " + str(seconds)
		
		if time_left <= 0:
			time_left = 0
			is_timer_running = false
			game_over_timeout()

func setup_orders_ui():
	# (Your existing code to show required orders - Keep it!)
	for child in orders_container.get_children():
		child.queue_free()
	
	var food_counts = {}
	for food_id in GameManager.required_orders:
		if food_id in food_counts: food_counts[food_id] += 1
		else: food_counts[food_id] = 1
			
	for food_id in food_counts:
		var count = food_counts[food_id]
		var slot = HBoxContainer.new()
		slot.add_theme_constant_override("separation", 25)
		
		var icon = TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.custom_minimum_size = Vector2(100, 100) 
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if food_icons.size() > food_id: icon.texture = food_icons[food_id]
		
		var label = Label.new()
		label.text = "x " + str(count)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if custom_font: label.add_theme_font_override("font", custom_font)
		label.add_theme_font_size_override("font_size", 40)
		
		slot.add_child(icon)
		slot.add_child(label)
		orders_container.add_child(slot)

# NEW: Connect your Undo Button to this
func _on_undo_button_pressed():
	if not GameManager.player_tray.is_empty():
		GameManager.player_tray.pop_back() # Remove last item
		update_tray_ui()

# --- COPY OF THE TRAY UI LOGIC ---
func update_tray_ui():
	if not tray_ui: return
	
	for child in tray_ui.get_children():
		child.queue_free()
	
	var food_counts = {}
	var sorted_tray = GameManager.player_tray.duplicate()
	sorted_tray.sort()
	
	for food_id in sorted_tray:
		if food_id in food_counts: food_counts[food_id] += 1
		else: food_counts[food_id] = 1

	for food_id in food_counts:
		var count = food_counts[food_id]
		var slot = HBoxContainer.new()
		slot.alignment = BoxContainer.ALIGNMENT_END 
		slot.add_theme_constant_override("separation", 10)
		
		var icon = TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(80, 80) 
		if food_icons.size() > food_id: icon.texture = food_icons[food_id]
			
		var label = Label.new()
		label.text = "x" + str(count)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if custom_font: label.add_theme_font_override("font", custom_font)
		label.add_theme_font_size_override("font_size", 50) 
		
		slot.add_child(icon)
		slot.add_child(label)
		tray_ui.add_child(slot)

	if tray_count_label:
		var current = GameManager.player_tray.size()
		var needed = GameManager.base_customer_count
		tray_count_label.text = str(current) + "/" + str(needed)

func _on_play_button_pressed():
	if GameManager.player_tray.size() >= GameManager.base_customer_count:
		get_tree().change_scene_to_file("res://Scenes/restaurant.tscn")

func game_over_timeout():
	print("Time is up in Kitchen!")
	GameManager.lose_life() # Or just Game Over directly?
