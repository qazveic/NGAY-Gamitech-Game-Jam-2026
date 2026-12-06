extends Control

@export var game_scene_path: String = "res://scenes/main.tscn"

const BOSS_SCENE: PackedScene = preload("res://scenes/boss.tscn")


func _ready() -> void:
	var start_option := get_node_or_null("StartOption")
	var exit_option := get_node_or_null("ExitOption")
	if start_option != null:
		start_option.activated.connect(_start_game)
	if exit_option != null:
		exit_option.activated.connect(_exit_game)

	var rng := RandomNumberGenerator.new()
	rng.randomize()
	if rng.randf() < 0.5:
		_spawn_menu_boss()


func _spawn_menu_boss() -> void:
	var player := get_node_or_null("MenuPlayer")
	if player != null:
		player.queue_free()

	var boss := BOSS_SCENE.instantiate()
	add_child(boss)
	move_child(boss, 2)
	boss.position = Vector2(900.0, 360.0)
	boss.set("arena_center", Vector2(900.0, 360.0))
	boss.set("arena_radius", 2000.0)
	boss.set("_timer_running", false)
	boss.z_index = 0


func _start_game() -> void:
	get_tree().change_scene_to_file(game_scene_path)


func _exit_game() -> void:
	get_tree().quit()
