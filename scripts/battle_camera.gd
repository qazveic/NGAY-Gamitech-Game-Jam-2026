extends Camera2D
## Frames the player and boss, with an edge indicator when the boss is too far.

@export var player_path: NodePath = NodePath("..")
@export var boss_path: NodePath = NodePath("../../Boss")
@export var arena_path: NodePath = NodePath("../../Arena")

@export_group("Framing")
@export var base_zoom: Vector2 = Vector2(0.6, 0.6)
@export var min_zoom: float = 0.45
@export var follow_smooth_speed: float = 8.0
@export var zoom_smooth_speed: float = 5.0
@export var framing_padding: float = 220.0
@export var arena_margin: float = 120.0

@export_group("Screen Shake")
@export var shake_strength: float = 12.0
@export var shake_duration: float = 0.28

const BOSS_INDICATOR_TEXTURE: Texture2D = preload("res://assets/boss_indicator.png")
const INDICATOR_SIZE := Vector2(40.0, 40.0)
const INDICATOR_MARGIN := 36.0

var _player: Node2D = null
var _boss: Node2D = null
var _boss_indicator: TextureRect = null
var _arena_center: Vector2 = Vector2.ZERO
var _arena_radius: float = 1600.0
var _shake_time_left: float = 0.0


func _ready() -> void:
	top_level = true
	position_smoothing_enabled = false
	process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	_player = get_node_or_null(player_path) as Node2D
	_boss = get_node_or_null(boss_path) as Node2D
	_create_boss_indicator()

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
		zoom = Vector2.ONE * float(initial_frame["zoom"])
	elif _player != null:
		global_position = _player.global_position
	_update_boss_indicator()


func _physics_process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return

	var player_pos := _player.global_position
	var target_pos := player_pos
	var target_zoom := base_zoom.x
	if _boss != null and is_instance_valid(_boss):
		var frame := _compute_shared_frame(player_pos, _boss.global_position)
		target_pos = frame["position"]
		target_zoom = float(frame["zoom"])

	var pos_weight := 1.0 - exp(-follow_smooth_speed * delta)
	var zoom_weight := 1.0 - exp(-zoom_smooth_speed * delta)
	_shake_time_left = maxf(_shake_time_left - delta, 0.0)
	var shake_offset := Vector2.ZERO
	if _shake_time_left > 0.0:
		var intensity := shake_strength * (_shake_time_left / maxf(shake_duration, 0.001))
		shake_offset = Vector2(randf_range(-intensity, intensity), randf_range(-intensity, intensity))
	global_position = global_position.lerp(target_pos + shake_offset, pos_weight)
	zoom = zoom.lerp(Vector2.ONE * target_zoom, zoom_weight)
	_update_boss_indicator()


func shake_screen() -> void:
	_shake_time_left = maxf(_shake_time_left, shake_duration)


func _compute_shared_frame(player_pos: Vector2, boss_pos: Vector2) -> Dictionary:
	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 1.0 or viewport_size.y <= 1.0:
		viewport_size = Vector2(1152.0, 648.0)

	var span := (player_pos - boss_pos).abs() + Vector2.ONE * (framing_padding * 2.0)
	var fit_zoom_x := viewport_size.x / maxf(span.x, 1.0)
	var fit_zoom_y := viewport_size.y / maxf(span.y, 1.0)
	var fit_zoom := minf(fit_zoom_x, fit_zoom_y)
	var midpoint := (player_pos + boss_pos) * 0.5
	var midpoint_camera := _clamp_camera_to_arena(midpoint, viewport_size, minf(maxf(fit_zoom, min_zoom), base_zoom.x))
	var max_offset_from_camera := (player_pos - midpoint_camera).abs().max((boss_pos - midpoint_camera).abs()) + Vector2.ONE * framing_padding
	var safe_zoom_x := viewport_size.x / maxf(max_offset_from_camera.x * 2.0, 1.0)
	var safe_zoom_y := viewport_size.y / maxf(max_offset_from_camera.y * 2.0, 1.0)
	var required_zoom := minf(fit_zoom, minf(safe_zoom_x, safe_zoom_y))

	if required_zoom < min_zoom:
		var player_camera := _clamp_camera_to_arena(player_pos, viewport_size, min_zoom)
		return {"position": player_camera, "zoom": min_zoom}

	var scalar_zoom := clampf(required_zoom, min_zoom, base_zoom.x)
	var clamped_midpoint := _clamp_camera_to_arena(midpoint, viewport_size, scalar_zoom)
	return {"position": clamped_midpoint, "zoom": scalar_zoom}


func _clamp_camera_to_arena(pos: Vector2, viewport_size: Vector2, scalar_zoom: float) -> Vector2:
	var half_view := (viewport_size * 0.5) / maxf(scalar_zoom, 0.05)
	var bound := _arena_radius + maxf(arena_margin, 0.0)
	var max_x := maxf(bound - half_view.x, 0.0)
	var max_y := maxf(bound - half_view.y, 0.0)
	return Vector2(
		clampf(pos.x, _arena_center.x - max_x, _arena_center.x + max_x),
		clampf(pos.y, _arena_center.y - max_y, _arena_center.y + max_y)
	)


func _create_boss_indicator() -> void:
	var scene_root := get_tree().current_scene
	if scene_root == null:
		return
	var hud := scene_root.get_node_or_null("HUD")
	if hud == null:
		return
	_boss_indicator = TextureRect.new()
	_boss_indicator.name = "BossIndicator"
	_boss_indicator.texture = BOSS_INDICATOR_TEXTURE
	_boss_indicator.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_boss_indicator.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_boss_indicator.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_boss_indicator.size = INDICATOR_SIZE
	_boss_indicator.pivot_offset = INDICATOR_SIZE * 0.5
	_boss_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_indicator.z_index = 50
	_boss_indicator.hide()
	hud.add_child(_boss_indicator)


func _update_boss_indicator() -> void:
	if _boss_indicator == null or _boss == null or not is_instance_valid(_boss):
		if _boss_indicator != null:
			_boss_indicator.hide()
		return

	var viewport_size := get_viewport_rect().size
	var screen_center := viewport_size * 0.5
	var screen_delta := (_boss.global_position - global_position) * zoom
	var half_view := screen_center
	var indicator_bounds := half_view - Vector2.ONE * (INDICATOR_MARGIN + INDICATOR_SIZE.x * 0.5)
	if absf(screen_delta.x) <= indicator_bounds.x and absf(screen_delta.y) <= indicator_bounds.y:
		_boss_indicator.hide()
		return

	if screen_delta.length_squared() < 0.001:
		_boss_indicator.hide()
		return
	var edge_scale := minf(indicator_bounds.x / maxf(absf(screen_delta.x), 0.001), indicator_bounds.y / maxf(absf(screen_delta.y), 0.001))
	var indicator_center := screen_center + screen_delta * edge_scale
	indicator_center = _move_indicator_clear_of_timer(indicator_center, screen_delta, screen_center)
	_boss_indicator.position = indicator_center - INDICATOR_SIZE * 0.5
	_boss_indicator.rotation = (screen_center + screen_delta - indicator_center).angle()
	_boss_indicator.show()


func _move_indicator_clear_of_timer(indicator_center: Vector2, _screen_delta: Vector2, _screen_center: Vector2) -> Vector2:
	var hud := _boss_indicator.get_parent()
	if hud == null:
		return indicator_center

	var top_safe_y := INDICATOR_MARGIN + INDICATOR_SIZE.y * 0.5
	for hud_node_name in ["BossTimer", "HealthBar"]:
		var hud_control := hud.get_node_or_null(hud_node_name) as Control
		if hud_control != null and hud_control.is_visible_in_tree():
			top_safe_y = maxf(top_safe_y, hud_control.get_global_rect().end.y + 8.0 + INDICATOR_SIZE.y * 0.5)

	indicator_center.y = maxf(indicator_center.y, top_safe_y)
	return indicator_center
