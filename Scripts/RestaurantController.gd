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
@export var butler_left_x: float = -1000.0 
@export var butler_right_x: float = 900.0 

@export_group("Spawning Settings")
@export var spawn_left_x: float = -1850.0 
@export var spawn_right_x: float = 450.0 
@export var spawn_height_y: float = -1300.0 

@export_group("Wobble Settings")
@export var ui_slide_distance: float = 150.0 
var stability_power: float = 60.0 
var instability_factor: float = 1000.0 
var spawn_queue: Array = []
var scroll_speed = 100.0
var wobble_angle: float = 0.0
var wobble_velocity: float = 0.0
var initial_needle_x: float = 0.0 

@export_group("Sprint Settings")
@export var min_scroll_speed: float = 100.0
@export var max_scroll_speed: float = 800.0
@export var sprint_power: float = 80.0   
@export var sprint_decay: float = 300.0  
var base_spawn_wait_time: float = 7.0
var last_spawned_customer: Node2D = null 

@export_group("Combo Assets")
@export var popup_serve: Texture2D   
@export var popup_good: Texture2D    
@export var popup_fumble: Texture2D  
@export var popup_combo: Texture2D   

@export var min_spawn_gap: float = 450.0

var customers_spawned_count: int = 0
var customers_completed_count: int = 0 

var butler_sprite: AnimatedSprite2D

@export_group("Physics & FX")
@export var falling_tray_scene: PackedScene 
@export var crash_sfx: AudioStream          
@export var sliding_plate: Node2D           

var is_falling: bool = false

func _ready():
	GameManager.play_game_music()
	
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
	
	butler_sprite = butler.get_node_or_null("Sprite")
	if not butler_sprite:
		butler_sprite = butler.get_node_or_null("AnimatedSprite2D")
	
	if butler_sprite:
		butler_sprite.play("walk")

	initial_needle_x = wobble_needle.position.x
	
	update_tray_ui()
	update_score_ui()
	update_lives_ui()
	
	# Connect to Global signal to update hearts automatically
	if not GameManager.lives_changed.is_connected(update_lives_ui):
		GameManager.lives_changed.connect(update_lives_ui)
	
	if has_node("CustomerSpawner/Timer"):
		base_spawn_wait_time = $CustomerSpawner/Timer.wait_time
		$CustomerSpawner/Timer.start()
		_on_spawn_timer_timeout()

func _process(delta):
	# --- SAFETY CHECK 1: STOP IF SCENE IS DYING ---
	if not is_inside_tree(): return

	handle_wobble(delta)
	handle_butler_action(delta)
	handle_sprint(delta)
	scroll_background(delta)
	
	if abs(wobble_angle) > 90.0 and not is_falling:
		trigger_tray_fall()
		wobble_angle = 0 
		wobble_velocity = 0
		
	if is_restaurant_timer_running:
		restaurant_time_left -= delta
		
		if restaurant_timer_label:
			var seconds = int(restaurant_time_left)
			restaurant_timer_label.text = str(seconds)
		
		if restaurant_time_left <= 0:
			restaurant_time_left = 0
			is_restaurant_timer_running = false
			GameManager.lose_life()

func trigger_tray_fall():
	is_falling = true
	wobble_velocity = 0
	
	# 1. Spawn the Physics Object (Visual Fall)
	if falling_tray_scene:
		var fallen_item = falling_tray_scene.instantiate()
		get_parent().add_child(fallen_item) 
		
		if sliding_plate:
			fallen_item.global_position = sliding_plate.global_position
			fallen_item.global_rotation = sliding_plate.global_rotation
			fallen_item.scale = sliding_plate.scale 
			# Hide the real plate while falling
			sliding_plate.visible = false
		else:
			fallen_item.global_position = tray_pivot.global_position
		
		if fallen_item is RigidBody2D:
			var push_dir = 1 if wobble_angle > 0 else -1
			fallen_item.apply_torque_impulse(push_dir * 2000)
			fallen_item.apply_central_impulse(Vector2(push_dir * 300, -200))

	# 2. Play Sound
	if crash_sfx:
		var sfx_player = AudioStreamPlayer.new()
		sfx_player.stream = crash_sfx
		add_child(sfx_player)
		sfx_player.play()
		sfx_player.finished.connect(sfx_player.queue_free)

	# 3. Wait, Lose Life, then RESPAWN PLATE
	await get_tree().create_timer(1.5).timeout
	
	GameManager.lose_life()
	
	# --- RESET LOGIC (Spawn New Plate) ---
	if GameManager.lives > 0:
		is_falling = false
		wobble_angle = 0.0
		wobble_velocity = 0.0
		
		# Reset Tray Rotation
		if tray_pivot:
			tray_pivot.rotation = 0
			
		# Show the plate again
		if sliding_plate:
			sliding_plate.visible = true
			sliding_plate.position.x = 0 # Center it back
			sliding_plate.rotation = 0

func update_lives_ui():
	if not lives_container or not heart_texture: return
	
	for child in lives_container.get_children():
		child.queue_free()
	
	for i in range(GameManager.lives):
		var heart = TextureRect.new()
		heart.texture = heart_texture
		heart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		heart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		heart.custom_minimum_size = Vector2(60, 60) 
		heart.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		heart.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lives_container.add_child(heart)
			
func handle_sprint(delta):
	# --- SAFETY CHECK 2: ENSURE TREE EXISTS ---
	var tree = get_tree()
	if not tree: return

	if Input.is_action_just_pressed("wobble_left") or Input.is_action_just_pressed("wobble_right"):
		scroll_speed += sprint_power
		if butler_sprite:
			butler_sprite.speed_scale = scroll_speed / min_scroll_speed

	scroll_speed = min(scroll_speed, max_scroll_speed)

	if scroll_speed > min_scroll_speed:
		scroll_speed -= sprint_decay * delta
		if scroll_speed < min_scroll_speed:
			scroll_speed = min_scroll_speed
			if butler_sprite: butler_sprite.speed_scale = 1.0
			
	var speed_multiplier = scroll_speed / min_scroll_speed
	
	# Safe to call because we checked 'tree' above
	tree.call_group("Customers", "set_speed_modifier", speed_multiplier)
	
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
		sliding_plate.position.x = wobble_angle * 2.0

func handle_butler_action(delta):
	if Input.is_action_just_pressed("serve_left"):
		butler_deliver(true)
	if Input.is_action_just_pressed("serve_right"):
		butler_deliver(false)

func butler_deliver(is_left: bool):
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
	
	var needed_food = customer.desired_food
	var found_index = GameManager.player_tray.find(needed_food)
	
	if found_index != -1:
		GameManager.player_tray.remove_at(found_index)
		update_tray_ui()
		
		if customer.serve(needed_food):
			GameManager.add_score(100)
			update_score_ui()
			show_feedback_popup(popup_serve)
			
			if GameManager.current_combo > 3:
				show_feedback_popup(popup_good)
	else:
		GameManager.add_score(-100)
		GameManager.lose_life()
		update_score_ui()
		show_feedback_popup(popup_fumble)
		
func update_score_ui():
	if score_container:
		for child in score_container.get_children():
			child.queue_free()
		
		var display_score = max(0, GameManager.current_score)
		var score_str = str(display_score)
		
		for digit_char in score_str:
			var index = int(digit_char)
			var texture_rect = TextureRect.new()
			
			if number_sprites.size() > index:
				texture_rect.texture = number_sprites[index]
			
			texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			texture_rect.custom_minimum_size = Vector2(120, 160) 
			
			score_container.add_child(texture_rect)

	if rank_icon and rank_sprites.size() >= 4:
		rank_icon.expand_mode = TextureRect.EXPAND_FIT_HEIGHT_PROPORTIONAL
		rank_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rank_icon.custom_minimum_size = Vector2(60, 60)
		
		var s = max(0, GameManager.current_score) 
		if s < 400: rank_icon.texture = rank_sprites[0] 
		elif s < 900: rank_icon.texture = rank_sprites[1] 
		elif s < 1500: rank_icon.texture = rank_sprites[2] 
		else: rank_icon.texture = rank_sprites[3] 
		
func update_tray_ui():
	if not tray_ui: return # Safety check
	
	for child in tray_ui.get_children():
		child.queue_free()
	
	var food_counts = {}
	var sorted_tray = GameManager.player_tray.duplicate()
	sorted_tray.sort() 
	
	for food_id in sorted_tray:
		if food_id in food_counts:
			food_counts[food_id] += 1
		else:
			food_counts[food_id] = 1

	for food_id in food_counts:
		var count = food_counts[food_id]
		
		var slot = HBoxContainer.new()
		slot.alignment = BoxContainer.ALIGNMENT_END 
		slot.add_theme_constant_override("separation", 10) 
		
		var icon = TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(500, 500) 
		
		if food_sprites.size() > food_id:
			icon.texture = food_sprites[food_id]
			
		var label = Label.new()
		label.text = "x" + str(count)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		
		if custom_font:
			label.add_theme_font_override("font", custom_font)
		
		label.add_theme_font_size_override("font_size", 100) 
		
		slot.add_child(icon)
		slot.add_child(label)
		
		tray_ui.add_child(slot)

	if tray_count_label:
		var current_amount = GameManager.player_tray.size()
		var max_capacity = GameManager.base_customer_count 
		tray_count_label.text = str(current_amount) + "/" + str(max_capacity)

func _on_spawn_timer_timeout():
	if spawn_queue.is_empty():
		return

	if is_instance_valid(last_spawned_customer):
		var distance_moved = last_spawned_customer.position.y - spawn_height_y
		if distance_moved < min_spawn_gap:
			$CustomerSpawner/Timer.start(0.1) 
			return

	var cust = customer_prefab.instantiate()
	add_child(cust)
	
	last_spawned_customer = cust 
	
	var is_left = randf() > 0.5
	var final_x = spawn_left_x if is_left else spawn_right_x
	cust.position = Vector2(final_x, spawn_height_y) 
	
	var random_index = randi() % spawn_queue.size()
	var food_needed = spawn_queue.pop_at(random_index)
	
	cust.setup(food_needed, is_left)
	cust.tree_exited.connect(_on_customer_exited)
	customers_spawned_count += 1
	
	if has_node("CustomerSpawner/Timer"):
		var current_multiplier = scroll_speed / min_scroll_speed
		$CustomerSpawner/Timer.wait_time = base_spawn_wait_time / current_multiplier
		$CustomerSpawner/Timer.start()

func _on_customer_exited():
	customers_completed_count += 1
	
	if customers_completed_count >= GameManager.base_customer_count:
		await get_tree().create_timer(1.0).timeout
		if GameManager.lives > 0:
			GameManager.next_level()

func show_feedback_popup(texture: Texture2D, _unused_location: Vector2 = Vector2.ZERO):
	# --- SAFETY CHECK 3: ENSURE TREE EXISTS ---
	if not texture: return
	if not is_inside_tree(): return # Prevents crash on scene change
	
	var sprite = Sprite2D.new()
	sprite.texture = texture
	
	var ui_layer = get_node_or_null("CanvasLayer")
	if ui_layer:
		ui_layer.add_child(sprite)
	else:
		add_child(sprite) 
	
	var screen_center = get_viewport_rect().size / 2
	sprite.position = screen_center
	
	sprite.scale = Vector2(0.1, 0.1) 
	sprite.z_index = 20 
	
	var tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(sprite, "position:y", screen_center.y - 100, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(sprite, "scale", Vector2(0.1, 0.1), 0.3)
	tween.tween_property(sprite, "modulate:a", 0.0, 0.8).set_delay(0.4)
	
	tween.chain().tween_callback(sprite.queue_free)
