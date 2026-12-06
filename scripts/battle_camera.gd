extends Camera2D
## Frames both the player and the boss from the start, clamping within the arena bounds.

@export var player_path: NodePath = NodePath("..")
@export var boss_path: NodePath = NodePath("../../Boss")
@export var arena_path: NodePath = NodePath("../../Arena")

@export_group("Framing")
@export var base_zoom: Vector2 = Vector2(0.6, 0.6)
@export var min_zoom: float = 0.25
@export var follow_smooth_speed: float = 8.0
@export var zoom_smooth_speed: float = 5.0
@export var framing_padding: float = 220.0
@export var arena_margin: float = 120.0

@export_group("Screen Shake")
@export var shake_strength: float = 12.0
@export var shake_duration: float = 0.28

var _player: Node2D = null
var _boss: Node2D = null
var _arena_center: Vector2 = Vector2.ZERO
var _arena_radius: float = 1600.0
var _shake_time_left: float = 0.0


func _ready() -> void:
	top_level = true
	position_smoothing_enabled = false
	process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS

	_player = get_node_or_null(player_path) as Node2D
	_boss = get_node_or_null(boss_path) as Node2D

	var arena := get_node_or_null(arena_path)
	if arena is Node2D:
		_arena_center = (arena as Node2D).global_position
		var radius_value = arena.get("radius")
		if radius_value != null:
			_arena_radius = float(radius_value)

	base_zoom = Vector2(maxf(base_zoom.x, 0.05), maxf(base_zoom.y, 0.05))
	min_zoom = clampf(min_zoom, 0.05, base_zoom.x)
	zoom = base_zoom

	if _player != null and _boss != null:
		var initial_frame := _compute_shared_frame(_player.global_position, _boss.global_position)
		global_position = initial_frame["position"]
		zoom = initial_frame["zoom"]
	elif _player != null:
		global_position = _player.global_position


func _physics_process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return

	var player_pos := _player.global_position
	var target_pos := player_pos
	var target_zoom := base_zoom

	if _boss != null and is_instance_valid(_boss):
		var frame := _compute_shared_frame(player_pos, _boss.global_position)
		target_pos = frame["position"]
		target_zoom = frame["zoom"]

	var pos_weight := 1.0 - exp(-follow_smooth_speed * delta)
	var zoom_weight := 1.0 - exp(-zoom_smooth_speed * delta)
	_shake_time_left = maxf(_shake_time_left - delta, 0.0)
	var shake_offset := Vector2.ZERO
	if _shake_time_left > 0.0:
		var intensity := shake_strength * (_shake_time_left / maxf(shake_duration, 0.001))
		shake_offset = Vector2(randf_range(-intensity, intensity), randf_range(-intensity, intensity))
	global_position = global_position.lerp(target_pos + shake_offset, pos_weight)
	zoom = zoom.lerp(target_zoom, zoom_weight)


func shake_screen() -> void:
	_shake_time_left = maxf(_shake_time_left, shake_duration)


func _compute_shared_frame(player_pos: Vector2, boss_pos: Vector2) -> Dictionary:
	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 1.0 or viewport_size.y <= 1.0:
		viewport_size = Vector2(1152.0, 648.0)

	var span := (player_pos - boss_pos).abs() + Vector2.ONE * (framing_padding * 2.0)
	var fit_zoom_x := viewport_size.x / maxf(span.x, 1.0)
	var fit_zoom_y := viewport_size.y / maxf(span.y, 1.0)
	var scalar_zoom := clampf(minf(fit_zoom_x, fit_zoom_y), min_zoom, base_zoom.x)

	var midpoint := (player_pos + boss_pos) * 0.5
	var clamped_pos := _clamp_camera_to_arena(midpoint, viewport_size, scalar_zoom)

	# Ensure clamping toward arena center never pushes either target near/outside the screen edge.
	var max_offset_from_cam := (player_pos - clamped_pos).abs().max((boss_pos - clamped_pos).abs()) + Vector2.ONE * framing_padding
	var safe_zoom_x := viewport_size.x / maxf(max_offset_from_cam.x * 2.0, 1.0)
	var safe_zoom_y := viewport_size.y / maxf(max_offset_from_cam.y * 2.0, 1.0)
	scalar_zoom = clampf(minf(scalar_zoom, minf(safe_zoom_x, safe_zoom_y)), min_zoom, base_zoom.x)
	clamped_pos = _clamp_camera_to_arena(midpoint, viewport_size, scalar_zoom)

	return {
		"position": clamped_pos,
		"zoom": Vector2(scalar_zoom, scalar_zoom),
	}


func _clamp_camera_to_arena(pos: Vector2, viewport_size: Vector2, scalar_zoom: float) -> Vector2:
	var half_view := (viewport_size * 0.5) / maxf(scalar_zoom, 0.05)
	var bound := _arena_radius + maxf(arena_margin, 0.0)
	var max_x := maxf(bound - half_view.x, 0.0)
	var max_y := maxf(bound - half_view.y, 0.0)
	return Vector2(
		clampf(pos.x, _arena_center.x - max_x, _arena_center.x + max_x),
		clampf(pos.y, _arena_center.y - max_y, _arena_center.y + max_y)
	)
