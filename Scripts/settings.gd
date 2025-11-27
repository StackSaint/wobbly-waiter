extends Control # Or whatever your root node is

@onready var volume_slider = $VolumeSlider # Make sure path is correct!

func _ready():
	# 1. Set slider to current volume when menu opens
	# We convert existing dB back to 0-1 scale
	var current_db = AudioServer.get_bus_volume_db(0)
	volume_slider.value = db_to_linear(current_db)

func _on_volume_slider_value_changed(value):
	# 2. Convert 0-1 slider value to Decibels
	# "Master" is usually Bus Index 0
	var index = AudioServer.get_bus_index("Master")
	
	if value <= 0.05:
		# Mute if slider is at bottom
		AudioServer.set_bus_mute(index, true)
	else:
		AudioServer.set_bus_mute(index, false)
		# linear_to_db converts 0.5 -> -6dB, 1.0 -> 0dB, etc.
		AudioServer.set_bus_volume_db(index, linear_to_db(value))


func _on_menu_button_pressed() -> void:
	get_tree().change_scene_to_file("res://Scenes/main_menu.tscn")
