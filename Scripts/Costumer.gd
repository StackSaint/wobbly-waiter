extends Area2D

@export var move_speed: float = 100.0
var desired_food: int 
var is_on_left_side: bool = true
var satisfied: bool = false

# --- ASSETS ---
@export_group("Person 1 (Left Seat)")
@export var p1_skin: Array[Texture2D]
@export var p1_hair: Array[Texture2D]
@export var p1_clothes: Array[Texture2D]

@export_group("Person 2 (Middle Seat)")
@export var p2_skin: Array[Texture2D]
@export var p2_hair: Array[Texture2D]
@export var p2_clothes: Array[Texture2D]

@export_group("Person 3 (Right Seat)")
@export var p3_skin: Array[Texture2D]
@export var p3_hair: Array[Texture2D]
@export var p3_clothes: Array[Texture2D]

@export_group("Food Settings")
@export var food_sprites: Array[Texture2D]

func _ready():
	await get_tree().process_frame
	randomize_appearance()
	
	# Ensure we are in the "Customer" group so Butler can detect us
	add_to_group("Customer")

func setup(food_type: int, is_left: bool):
	desired_food = food_type
	is_on_left_side = is_left
	if has_node("Visuals"):
		if not is_left:
			$Visuals.scale.x = -abs($Visuals.scale.x)
			if has_node("Visuals/OrderBubble"):
				$Visuals/OrderBubble.scale.x = -1
	
	# --- FIXED ICON LOGIC HERE ---
	# Make sure this path matches your scene ("Food Icon" with a space)
	var icon_node = get_node_or_null("Visuals/OrderBubble/Food Icon")
	if icon_node and food_sprites.size() > food_type:
		icon_node.texture = food_sprites[food_type]
		
		# CHANGE THIS NUMBER to make it smaller (e.g. 0.3 or 0.5)
		icon_node.scale = Vector2(0.3, 0.3)
		
func randomize_appearance():
	if not has_node("Visuals"): return
	apply_sprite("Visuals/Person1", "Body", p1_skin)
	apply_sprite("Visuals/Person1", "Hair", p1_hair)
	apply_sprite("Visuals/Person1", "Clothes", p1_clothes)
	apply_sprite("Visuals/Person2", "Body", p2_skin)
	apply_sprite("Visuals/Person2", "Hair", p2_hair)
	apply_sprite("Visuals/Person2", "Clothes", p2_clothes)
	apply_sprite("Visuals/Person3", "Body", p3_skin)
	apply_sprite("Visuals/Person3", "Hair", p3_hair)
	apply_sprite("Visuals/Person3", "Clothes", p3_clothes)

func apply_sprite(person_path: String, part_name: String, options: Array[Texture2D]):
	var person_node = get_node_or_null(person_path)
	if person_node:
		var part = person_node.get_node_or_null(part_name)
		if part and options.size() > 0:
			part.texture = options.pick_random()

func _process(delta):
	position.y += move_speed * delta
	if position.y > 1500: 
		GameManager.lose_life()
		queue_free()

# --- NEW: Helper to get food type ---
func get_desired_food() -> int:
	return desired_food

func serve(served_food: int) -> bool:
	if satisfied: return false
	
	if served_food == desired_food:
		satisfied = true
		if has_node("Visuals/OrderBubble"):
			$Visuals/OrderBubble.visible = false
		
		# Fade out effect
		var tween = create_tween()
		tween.tween_property(self, "modulate:a", 0.0, 0.5)
		tween.tween_callback(queue_free)
		return true
	else:
		return false
		
func set_speed_modifier(modifier: float):
	move_speed = 350.0 * modifier
