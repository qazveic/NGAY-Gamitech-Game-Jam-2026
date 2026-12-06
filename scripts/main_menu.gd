extends Control

@export var game_scene_path: String = "res://scenes/main.tscn"


func _ready() -> void:
	$CenterContainer/MenuPanel/MenuLayout/StartButton.grab_focus()
	$CenterContainer/MenuPanel/MenuLayout/StartButton.pressed.connect(_start_game)


func _start_game() -> void:
	get_tree().change_scene_to_file(game_scene_path)
