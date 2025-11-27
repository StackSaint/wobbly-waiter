extends Control

# Paths to your scenes
var kitchen_scene = "res://Scenes/kitchen.tscn"
var settings_scene = "res://Scenes/Settings.tscn"

func _ready():
	# Trigger the menu music immediately
	GameManager.play_menu_music()
	
func _on_start_button_pressed():
	# Reset stats so game starts fresh
	GameManager.reset_stats()
	get_tree().change_scene_to_file(kitchen_scene)

func _on_settings_button_pressed():
	get_tree().change_scene_to_file(settings_scene)

func _on_exit_button_pressed():
	get_tree().quit()
