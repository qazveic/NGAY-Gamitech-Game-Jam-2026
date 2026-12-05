extends Node

@export var pickup_scene: PackedScene
@export var arena_path: NodePath
@export var min_spawn_interval: float = 10.0
@export var max_spawn_interval: float = 25.0
@export var max_drops_per_minute: int = 3
@export var edge_margin: float = 80.0

var _arena_center: Vector2 = Vector2.ZERO
var _arena_radius: float = 1360.0
var _elapsed_time: float = 0.0
var _spawn_timer: float = 0.0
var _spawn_times: Array[float] = []


func _ready() -> void:
	randomize()
	var arena := get_node_or_null(arena_path)
	if arena is Node2D:
		_arena_center = (arena as Node2D).global_position
		var radius_value = arena.get("radius")
		if radius_value != null:
			_arena_radius = float(radius_value)
	_schedule_next_drop()


func _process(delta: float) -> void:
	_elapsed_time += delta
	while not _spawn_times.is_empty() and _elapsed_time - _spawn_times[0] >= 60.0:
		_spawn_times.pop_front()

	_spawn_timer -= delta
	if _spawn_timer > 0.0:
		return

	if _spawn_times.size() < max_drops_per_minute:
		_spawn_pickup()
	_schedule_next_drop()


func _schedule_next_drop() -> void:
	var min_delay := maxf(min_spawn_interval, 1.0)
	var max_delay := maxf(max_spawn_interval, min_delay)
	_spawn_timer = randf_range(min_delay, max_delay)


func _spawn_pickup() -> void:
	if pickup_scene == null:
		return
	var scene_root := get_tree().current_scene
	if scene_root == null:
		return

	var pickup := pickup_scene.instantiate() as Node2D
	if pickup == null:
		return

	var spawn_radius := maxf(_arena_radius - edge_margin, 0.0)
	var angle := randf_range(0.0, TAU)
	var distance := sqrt(randf()) * spawn_radius
	pickup.global_position = _arena_center + Vector2.from_angle(angle) * distance
	scene_root.add_child(pickup)
