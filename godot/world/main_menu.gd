extends Control

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func enter_community() -> void:
	get_tree().change_scene_to_file("res://world/ClinicWorld.tscn")

func open_legacy() -> void:
	get_tree().change_scene_to_file("res://world/LegacyGame.tscn")

func quit_game() -> void:
	get_tree().quit()
