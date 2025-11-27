extends Node2D

@export var customer_prefab: PackedScene

@export_group("References")
@export var butler: Area2D 
@export var tray_pivot: Node2D
@export var wobble_needle: Control 
@export var tray_ui: Control
@export var background_scroller: ParallaxBackground 
@export var score_label: Label
@export var tray_count_label: Label
@export var score_container: HBoxContainer
@export var rank_icon: TextureRect
@export var lives_container: HBoxContainer
@export var restaurant_timer_label: Label

var restaurant_time_left: float = 0.0
var is_restaurant_timer_running: bool = false

@export_group("Score Assets")
@export var number_sprites: Array[Texture2D] 
@export var rank_sprites: Array[Texture2D]
@export var heart_texture: Texture2D
@export var custom_font: FontFile

@export_group("Visuals")
@export var food_sprites: Array[Texture2D]

@export_group("Butler Settings")
# NEW: Separate variables for where the Butler stands
@export var butler_left_x: float = -1000.0 
@export var butler_right_x: float = 900.0 

@export_group("Spawning Settings")
# Separate variables for where the Table spawns
@export var spawn_left_x: float = -1850.0 
@export var spawn_right_x: float = 450.0 
@export var spawn_height_y: float = -1300.0 

@export_group("Wobble Settings")
@export var ui_slide_distance: float = 150.0 
var stability_power: float = 60.0 
var instability_factor: float = 15.0 
var spawn_queue: Array = []
var scroll_speed = 100.0
# Internal vars
var wobble_angle: float = 0.0
var wobble_velocity: float = 0.0
var initial_needle_x: float = 0.0 

@export_group("Sprint Settings")
@export var min_scroll_speed: float = 100.0
@export var max_scroll_speed: float = 800.0
@export var sprint_power: float = 80.0   # Speed added per tap
@export var sprint_decay: float = 300.0  # Speed lost per second
var base_spawn_wait_time: float = 7.0
# Tracks the last customer we created
var last_spawned_customer: Node2D = null 

@export_group("Combo Assets")
@export var popup_serve: Texture2D   # Assign "Serve!.png"
@export var popup_good: Texture2D    # Assign "Good!.png"
@export var popup_fumble: Texture2D  # Assign "Fumble!.png"
@export var popup_combo: Texture2D   # Assign "combo.png"

# The minimum vertical gap required between tables (in pixels)
@export var min_spawn_gap: float = 450.0

# Trackers
var customers_spawned_count: int = 0
var customers_completed_count: int = 0 # Count serves AND misses

var butler_sprite: AnimatedSprite2D

@export_group("Physics & FX")
@export var falling_tray_scene: PackedScene # Drag "falling_tray.tscn" here
@export var crash_sfx: AudioStream          # Drag your crash sound here
@export var sliding_plate: Node2D           # Drag your "SlidingPlate" sprite here

# Variable to prevent double-triggering game over
var is_falling: bool = false

func _ready():
	GameManager.play_game_music()
	# Generate dummy orders if testing scene directly
	if GameManager.required_orders.is_empty():
		GameManager.generate_level_orders()
		
	spawn_queue = GameManager.required_orders.duplicate()
	
	if not butler or not wobble_needle:
		print("CRITICAL: Assign Butler/WobbleBar in Inspector")
		return
	
	var time_per_food = max(5.0, 10.0 - (GameManager.current_level - 1))
	var total_time = time_per_food * GameManager.base_customer_count
	
	restaurant_time_left = total_time
	is_restaurant_timer_running = true
	
	# Find Sprite for flipping
	butler_sprite = butler.get_node_or_null("Sprite")
	if not butler_sprite:
		butler_sprite = butler.get_node_or_null("AnimatedSprite2D")
	
	if butler_sprite:
		butler_sprite.play("walk")

	initial_needle_x = wobble_needle.position.x
	update_tray_ui()
	update_score_ui()
	update_lives_ui()
	spawn_queue = GameManager.required_orders.duplicate()
	
	if has_node("CustomerSpawner/Timer"):
		base_spawn_wait_time = $CustomerSpawner/Timer.wait_time
		$CustomerSpawner/Timer.start()
		_on_spawn_timer_timeout()

func _process(delta):
	handle_wobble(delta)
	handle_butler_action(delta)
	handle_sprint(delta)  # <--- ADD THIS LINE
	scroll_background(delta)
	
	var speed_multiplier = scroll_speed / min_scroll_speed
	get_tree().call_group("Customers", "set_speed_modifier", speed_multiplier)
	
	if abs(wobble_angle) > 90.0 and not is_falling:
		trigger_tray_fall()
		#GameManager.lose_life()
		wobble_angle = 0 
		wobble_velocity = 0
		update_lives_ui()
	if is_restaurant_timer_running:
		restaurant_time_left -= delta
		
		# Update UI
		if restaurant_timer_label:
			var seconds = int(restaurant_time_left)
			restaurant_timer_label.text = str(seconds)
		
		# Check Timeout
		if restaurant_time_left <= 0:
			restaurant_time_left = 0
			is_restaurant_timer_running = false
			GameManager.lose_life() # Time's up!
			
func trigger_tray_fall():
	is_falling = true
	wobble_velocity = 0
	
	# 1. Spawn the Physics Object (The Falling Plate)
	if falling_tray_scene:
		var fallen_item = falling_tray_scene.instantiate()
		get_parent().add_child(fallen_item) # Add to world
		
		# Match position/rotation to the SLIDING PLATE (not the tray center)
		if sliding_plate:
			fallen_item.global_position = sliding_plate.global_position
			fallen_item.global_rotation = sliding_plate.global_rotation
			fallen_item.scale = sliding_plate.scale # Match scale exactly
			
			# HIDE only the sliding plate (Butler keeps the tray)
			sliding_plate.visible = false
		else:
			# Fallback if sliding_plate isn't assigned
			fallen_item.global_position = tray_pivot.global_position
		
		# Physics Push (Spin it!)
		if fallen_item is RigidBody2D:
			var push_dir = 1 if wobble_angle > 0 else -1
			fallen_item.apply_torque_impulse(push_dir * 2000)
			# Add sideways force so it flies off the tray
			fallen_item.apply_central_impulse(Vector2(push_dir * 300, -200))

	# 2. Play Sound
	if crash_sfx:
		var sfx_player = AudioStreamPlayer.new()
		sfx_player.stream = crash_sfx
		add_child(sfx_player)
		sfx_player.play()
		sfx_player.finished.connect(sfx_player.queue_free)

	# 3. Game Over Delay
	await get_tree().create_timer(1.5).timeout
	GameManager.lose_life()

func update_lives_ui():
	if lives_container and heart_texture:
		# Clear old hearts
		for child in lives_container.get_children():
			child.queue_free()
		
		# Spawn a heart for each life remaining
		for i in range(GameManager.lives):
			var heart = TextureRect.new()
			heart.texture = heart_texture
			
			# 1. Keep aspect ratio (Don't distort)
			heart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			heart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			
			# 2. FORCE EXACT SIZE (Adjust 60, 60 to fit your orange box preference)
			heart.custom_minimum_size = Vector2(60, 60) 
			
			# 3. DO NOT EXPAND (This stops them from growing when alone)
			# Use SHRINK_CENTER or SHRINK_BEGIN so they sit nicely
			heart.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			heart.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			
			lives_container.add_child(heart)
			
func handle_sprint(delta):
	# 1. Check for rapid tapping of Q or E
	if Input.is_action_just_pressed("wobble_left") or Input.is_action_just_pressed("wobble_right"):
		scroll_speed += sprint_power
		
		# Optional: Make the animation play faster when running
		if butler_sprite:
			butler_sprite.speed_scale = scroll_speed / min_scroll_speed

	# 2. Cap the maximum speed
	scroll_speed = min(scroll_speed, max_scroll_speed)

	# 3. Decay speed (slow down if player stops tapping)
	if scroll_speed > min_scroll_speed:
		scroll_speed -= sprint_decay * delta
		# Don't go below minimum
		if scroll_speed < min_scroll_speed:
			scroll_speed = min_scroll_speed
			if butler_sprite: butler_sprite.speed_scale = 1.0
	# Calculate how much faster we are going (e.g., 1.0x, 2.0x, etc.)
	var speed_multiplier = scroll_speed / min_scroll_speed
	
	# 4. Make existing customers move faster
	get_tree().call_group("Customers", "set_speed_modifier", speed_multiplier)
	
	# 5. Make the SPAWNER run faster
	# If we are 2x faster, wait_time should be 1/2 the original
	if has_node("CustomerSpawner/Timer"):
		$CustomerSpawner/Timer.wait_time = base_spawn_wait_time / speed_multiplier

func scroll_background(delta):
	if background_scroller:
		background_scroller.scroll_offset.y += scroll_speed * delta

func handle_wobble(delta):
	wobble_velocity += randf_range(-1, 1) * instability_factor * delta
	wobble_angle += wobble_velocity * delta
	
	if Input.is_action_pressed("wobble_left"): 
		wobble_angle -= stability_power * delta
		wobble_velocity *= 0.9 
	if Input.is_action_pressed("wobble_right"): 
		wobble_angle += stability_power * delta
		wobble_velocity *= 0.9

	wobble_angle = clamp(wobble_angle, -100, 100)

	if tray_pivot:
		tray_pivot.rotation_degrees = wobble_angle
		
	if wobble_needle:
		var percent = wobble_angle / 90.0
		var slide_pixels = percent * ui_slide_distance
		wobble_needle.position.x = initial_needle_x + slide_pixels
		wobble_needle.rotation = 0
		
	if sliding_plate:
		# Slide the plate left/right based on angle
		# Adjust '2.0' to make it slide more or less
		sliding_plate.position.x = wobble_angle * 2.0

func handle_butler_action(delta):
	if Input.is_action_just_pressed("serve_left"):
		butler_deliver(true)
	if Input.is_action_just_pressed("serve_right"):
		butler_deliver(false)

func butler_deliver(is_left: bool):
	# USE BUTLER SPECIFIC VARIABLES
	var target_x = butler_left_x if is_left else butler_right_x
	
	if butler_sprite:
		butler_sprite.flip_h = is_left 

	var tween = create_tween()
	tween.tween_property(butler, "position:x", target_x, 0.2)
	
	var areas = butler.get_overlapping_areas()
	for area in areas:
		if area.has_method("serve") and area.is_on_left_side == is_left:
			attempt_serve(area)
			break
			
	tween.tween_interval(0.5)
	tween.tween_property(butler, "position:x", 0, 0.2)
	
	tween.tween_callback(func(): 
		if butler_sprite: butler_sprite.flip_h = false
	)

func attempt_serve(customer):
	if GameManager.player_tray.is_empty(): return
	
	# 1. Get the food ID the customer wants
	var needed_food = customer.desired_food
	
	# 2. Check if we have this specific food ANYWHERE in the tray
	var found_index = GameManager.player_tray.find(needed_food)
	
	if found_index != -1:
		# --- SUCCESS CASE ---
		# Remove the SPECIFIC food item found at that index
		GameManager.player_tray.remove_at(found_index)
		
		# Update UI immediately
		update_tray_ui()
		
		# Serve the customer
		if customer.serve(needed_food):
			GameManager.add_score(100)
			update_score_ui()
			# SHOW "SERVE!" POPUP
			show_feedback_popup(popup_serve)
			
			# If Combo > 2, show "Good!" or "Combo"
			if GameManager.current_combo > 3:
				# Show slightly above the Serve popup
				show_feedback_popup(popup_good)
	else:
		# --- FAILURE CASE ---
		# We have food, but not the one they want
		GameManager.add_score(-100)
		GameManager.lose_life()
		update_score_ui()
		# Optional: You might want to remove a wrong item or clear tray here, 
		# but for now we just punish the score.
		# SHOW "FUMBLE!" POPUP
		show_feedback_popup(popup_fumble)
		
func update_score_ui():
	if score_container:
		# 1. Clear old numbers
		for child in score_container.get_children():
			child.queue_free()
		
		var display_score = max(0, GameManager.current_score)
		var score_str = str(display_score)
		
		for digit_char in score_str:
			var index = int(digit_char)
			var texture_rect = TextureRect.new()
			
			if number_sprites.size() > index:
				texture_rect.texture = number_sprites[index]
			
			# --- THE FIX IS HERE ---
			# We force it to ignore aspect ratio slightly to guarantee it draws
			texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			
			# FORCE A WIDTH (40px) AND HEIGHT (50px)
			texture_rect.custom_minimum_size = Vector2(120, 160) 
			
			score_container.add_child(texture_rect)

	# Update Rank Icon (Keep this part)
	if rank_icon and rank_sprites.size() >= 4:
		rank_icon.expand_mode = TextureRect.EXPAND_FIT_HEIGHT_PROPORTIONAL
		rank_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		# Force a size so it doesn't disappear
		rank_icon.custom_minimum_size = Vector2(60, 60)
		
		var s = max(0, GameManager.current_score) 
		if s < 400: rank_icon.texture = rank_sprites[0] # C
		elif s < 900: rank_icon.texture = rank_sprites[1] # B
		elif s < 1500: rank_icon.texture = rank_sprites[2] # A
		else: rank_icon.texture = rank_sprites[3] # S
		
func update_tray_ui():
	# 1. Clear the old list
	for child in tray_ui.get_children():
		child.queue_free()
	
	# 2. Count how many of each food we have
	var food_counts = {}
	var sorted_tray = GameManager.player_tray.duplicate()
	sorted_tray.sort() # Sorts them so the list order doesn't jump around
	
	for food_id in sorted_tray:
		if food_id in food_counts:
			food_counts[food_id] += 1
		else:
			food_counts[food_id] = 1

	# 3. Create the UI: [Icon] x [Count]
	for food_id in food_counts:
		var count = food_counts[food_id]
		
		# Create a horizontal slot
		var slot = HBoxContainer.new()
		slot.alignment = BoxContainer.ALIGNMENT_END 
		slot.add_theme_constant_override("separation", 10) # Added more space between icon and text
		
		# Create Icon
		var icon = TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		# Make the ICON bigger too so it matches the new text size
		icon.custom_minimum_size = Vector2(500, 500) 
		
		if food_sprites.size() > food_id:
			icon.texture = food_sprites[food_id]
			
		# Create Text "x3"
		var label = Label.new()
		label.text = "x" + str(count)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		
		if custom_font:
			label.add_theme_font_override("font", custom_font)
		
		# --- CHANGE THIS NUMBER TO MAKE TEXT BIGGER ---
		label.add_theme_font_size_override("font_size", 100) 
		
		slot.add_child(icon)
		slot.add_child(label)
		
		tray_ui.add_child(slot)

	# 4. Update the Total Capacity Text (e.g. "Tray : 6/10")
	if tray_count_label:
		var current_amount = GameManager.player_tray.size()
		# Use the variable from GlobalGameManager that increases every round
		var max_capacity = GameManager.base_customer_count 
		
		tray_count_label.text = str(current_amount) + "/" + str(max_capacity)

func _on_spawn_timer_timeout():
	# 1. STOP if no orders left
	if spawn_queue.is_empty():
		return

	# 2. SAFETY CHECK: Is the previous customer too close?
	if is_instance_valid(last_spawned_customer):
		# Calculate how far down they have moved from the spawn point
		var distance_moved = last_spawned_customer.position.y - spawn_height_y
		
		# If they haven't moved enough, WAIT and try again shortly
		if distance_moved < min_spawn_gap:
			$CustomerSpawner/Timer.start(0.1) # Check again in 0.1 seconds
			return

	# 3. SPAWN LOGIC (Safe to spawn now)
	var cust = customer_prefab.instantiate()
	add_child(cust)
	
	# Save reference for the NEXT check
	last_spawned_customer = cust 
	
	var is_left = randf() > 0.5
	var final_x = spawn_left_x if is_left else spawn_right_x
	cust.position = Vector2(final_x, spawn_height_y) 
	
	var random_index = randi() % spawn_queue.size()
	var food_needed = spawn_queue.pop_at(random_index)
	
	cust.setup(food_needed, is_left)
	cust.tree_exited.connect(_on_customer_exited)
	customers_spawned_count += 1
	
	# Restore the timer to normal (in case we shortened it in the safety check)
	if has_node("CustomerSpawner/Timer"):
		# Recalculate based on current speed
		var current_multiplier = scroll_speed / min_scroll_speed
		$CustomerSpawner/Timer.wait_time = base_spawn_wait_time / current_multiplier
		$CustomerSpawner/Timer.start()

func _on_customer_exited():
	customers_completed_count += 1
	print("Customer Gone. Progress: ", customers_completed_count, "/", GameManager.base_customer_count)
	
	# If all customers for this wave are gone
	if customers_completed_count >= GameManager.base_customer_count:
		# Small delay then go to kitchen
		await get_tree().create_timer(1.0).timeout
		if GameManager.lives > 0:
			GameManager.next_level()


func show_feedback_popup(texture: Texture2D, _unused_location: Vector2 = Vector2.ZERO):
	if not texture: return
	
	var sprite = Sprite2D.new()
	sprite.texture = texture
	
	# 1. ADD TO UI LAYER (So it doesn't move with the player)
	# We look for the "CanvasLayer" node. 
	# If you named it something else, use that name.
	var ui_layer = get_node_or_null("CanvasLayer")
	if ui_layer:
		ui_layer.add_child(sprite)
	else:
		add_child(sprite) # Fallback
	
	# 2. CENTER IT
	# Get the center of the screen window
	var screen_center = get_viewport_rect().size / 2
	sprite.position = screen_center
	
	# 3. ANIMATE
	sprite.scale = Vector2(0.1, 0.1) # Start tiny
	sprite.z_index = 20 
	
	var tween = create_tween()
	tween.set_parallel(true)
	# Move up slightly from center
	tween.tween_property(sprite, "position:y", screen_center.y - 100, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Scale up to full size
	tween.tween_property(sprite, "scale", Vector2(0.1, 0.1), 0.3)
	# Fade out
	tween.tween_property(sprite, "modulate:a", 0.0, 0.8).set_delay(0.4)
	
	tween.chain().tween_callback(sprite.queue_free)
