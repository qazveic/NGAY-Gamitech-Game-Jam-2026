extends Node2D
## Handles pause input and pause menu actions.

@export var main_menu_scene_path: String = "res://scenes/main_menu.tscn"

@onready var _pause_menu: CanvasLayer = $PauseMenu


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_pause_menu.resume_requested.connect(_resume_game)
	_pause_menu.resume_countdown_finished.connect(_unpause_game)
	_pause_menu.restart_requested.connect(_restart_game)
	_pause_menu.menu_requested.connect(_back_to_menu)
	_pause_menu.hide_menu()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		if _pause_menu.is_open():
			_resume_game()
		else:
			_pause_menu.show_menu()
			get_tree().paused = true
		get_viewport().set_input_as_handled()


func _resume_game() -> void:
	if not _pause_menu.is_counting_down():
		_pause_menu.start_resume_countdown()

func _unpause_game() -> void:
	get_tree().paused = false

func _restart_game() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _back_to_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(main_menu_scene_path)
