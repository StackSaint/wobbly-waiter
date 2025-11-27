extends Node2D


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	GameManager.play_gameover_music()



func _on_menu_button_pressed() -> void:
	GameManager.play_menu_music()
	get_tree().change_scene_to_file("res://Scenes/start_game.tscn")


func _on_try_again_button_pressed() -> void:
	GameManager.play_game_music()
	get_tree().change_scene_to_file("res://Scenes/MainMenu.tscn")
