extends Node2D


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	GameManager.play_gameover_music()



func _on_menu_button_pressed() -> void:
	get_tree().change_scene_to_file("res://Scenes/MainMenu.tscn")


func _on_try_again_button_pressed() -> void:
	get_tree().change_scene_to_file("res://Scenes/Kitchen.tscn")
	GameManager.play_game_music()
