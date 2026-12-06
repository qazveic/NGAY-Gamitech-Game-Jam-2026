extends Node2D
## Handles returning to the main menu from gameplay.

@export var main_menu_scene_path: String = "res://scenes/main_menu.tscn"


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_tree().change_scene_to_file(main_menu_scene_path)
		get_viewport().set_input_as_handled()
