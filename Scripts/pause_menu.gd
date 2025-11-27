extends CanvasLayer

func _ready():
	# Ensure this menu is hidden when the game starts
	visible = false 

func _input(event):
	if event.is_action_pressed("pause"): # "ESC" key usually maps to ui_cancel
		toggle_pause()

func toggle_pause():
	var is_paused = not get_tree().paused
	get_tree().paused = is_paused
	visible = is_paused # Show menu if paused, hide if unpaused


func _on_resume_button_pressed() -> void:
	toggle_pause()


func _on_menu_button_pressed() -> void:
	get_tree().paused = false # IMPORTANT: Unpause before leaving the scene!
	get_tree().change_scene_to_file("res://Scenes/main_menu.tscn")
