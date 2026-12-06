extends CharacterBody2D
## Mobile boss with a survival timer, varied bullet patterns, and minute lasers.

signal timer_changed(seconds_left: float, duration: float)
signal died

@export var half_size: float = 48.0

@export_group("Movement")
@export var move_speed_ratio: float = 0.8
var move_speed: float = 400.0
@export var move_acceleration: float = 500.0
@export var bounce_restitution: float = 0.85
@export var direction_change_min: float = 1.2
@export var direction_change_max: float = 2.8

@export_group("Rotation")
@export var min_angular_speed: float = 0.8
@export var max_angular_speed: float = 5.0
@export var rotation_change_min: float = 0.6
@export var rotation_change_max: float = 1.8

@export_group("Combat")
@export var bullet_scene: PackedScene = preload("res://scenes/bullet.tscn")
@export var bullet_speed_ratio: float = 0.8
var bullet_speed: float = 400.0
@export var bullet_scale: float = 1.8
@export var bullet_color: Color = Color(1.0, 0.35, 0.25, 1.0)
@export var bullet_damage: float = 1.5
@export var muzzle_offset: float = 60.0
@export var contact_damage: float = 2.0
@export var contact_damage_cooldown: float = 0.8
@export var player_path: NodePath
@export var pattern_change_interval: float = 4.0
@export var attack_burst_interval: float = 0.8

@export_group("Survival Timer")
@export var countdown_duration: float = 300.0

@export_group("Minute Laser")
@export var laser_warning_duration: float = 2.0
@export var laser_active_duration: float = 0.9
@export var laser_interval: float = 15.0
@export var laser_sweep_180_duration: float = 1.5
@export var laser_spin_360_duration: float = 2.2
@export var laser_bounce_duration: float = 1.3
@export var laser_follow_duration: float = 2.2
@export var laser_follow_turn_speed: float = 1.15
@export var laser_max_bounces: int = 4
@export var laser_width: float = 24.0
@export var laser_range: float = 3200.0

enum LaserPattern {
	SWEEP_180,
	SPIN_360,
	BOUNCE,
	FOLLOW_PLAYER,
}

@export_group("Arena")
@export var arena_path: NodePath
@export var arena_radius: float = 1600.0
@export var arena_center: Vector2 = Vector2.ZERO

var time_remaining: float = 300.0
var _is_dead: bool = false
var _timer_running: bool = true
var _move_direction: Vector2 = Vector2.RIGHT
var _move_timer: float = 0.0
var _angular_velocity: float = 2.0
var _target_angular_velocity: float = 2.0
var _rotation_timer: float = 0.0
var _pattern_timer: float = 0.0
var _burst_timer: float = 0.0
var _pattern_index: int = 0
var _radial_rotation: float = 0.0
var _contact_damage_timer: float = 0.0
var _player: Node2D = null

var _next_laser_time: float = 240.0
var _highest_unlocked_laser_tier: int = 0
var _laser_pattern: int = LaserPattern.SWEEP_180
var _laser_phase: int = 0 # 0 idle, 1 warning, 2 firing
var _laser_phase_time: float = 0.0
var _laser_elapsed: float = 0.0
var _laser_base_angle: float = 0.0
var _laser_current_angle: float = 0.0
var _laser_spin_sign: float = 1.0
var _warning_lines: Array[Line2D] = []
var _beam_lines: Array[Line2D] = []
var _telegraph_arc_line: Line2D = null

@onready var _contact_area: Area2D = $ContactArea
@onready var _idle_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _dead_sprite: AnimatedSprite2D = $AnimatedSprite2D2


func _ready() -> void:
	_idle_sprite.play(&"idle")
	add_to_group(&"boss")
	countdown_duration = maxf(countdown_duration, 1.0)
	time_remaining = countdown_duration
	_next_laser_time = maxf(countdown_duration - 60.0, 0.0)
	laser_warning_duration = maxf(laser_warning_duration, 0.2)
	laser_active_duration = maxf(laser_active_duration, 0.1)
	laser_interval = maxf(laser_interval, 1.0)
	laser_sweep_180_duration = maxf(laser_sweep_180_duration, 0.2)
	laser_spin_360_duration = maxf(laser_spin_360_duration, 0.2)
	laser_bounce_duration = maxf(laser_bounce_duration, 0.2)
	laser_follow_duration = maxf(laser_follow_duration, 0.2)
	laser_follow_turn_speed = maxf(laser_follow_turn_speed, 0.1)
	laser_max_bounces = maxi(laser_max_bounces, 1)
	laser_width = maxf(laser_width, 4.0)

	var arena := get_node_or_null(arena_path)
	if arena is Node2D:
		arena_center = (arena as Node2D).global_position
		var radius_value = arena.get("radius")
		if radius_value != null:
			arena_radius = float(radius_value)

	var player_node := get_node_or_null(player_path)
	if player_node is Node2D:
		_player = player_node as Node2D
		var player_speed_value = _player.get("speed")
		if player_speed_value != null:
			var base_speed := float(player_speed_value)
			move_speed = base_speed * maxf(move_speed_ratio, 0.0)
			bullet_speed = base_speed * maxf(bullet_speed_ratio, 0.0)
		if _player.has_signal("died"):
			_player.died.connect(_on_player_died)
		if _player.has_signal("respawned"):
			_player.respawned.connect(_on_player_respawned)

	_create_laser_lines()
	timer_changed.emit(time_remaining, countdown_duration)
	_pick_random_move_direction()
	_pick_random_angular_velocity()
	_angular_velocity = _target_angular_velocity


func _process(delta: float) -> void:
	if _is_dead:
		return
	_update_inconsistent_rotation(delta)
	if not _timer_running:
		return

	time_remaining = maxf(time_remaining - delta, 0.0)
	timer_changed.emit(time_remaining, countdown_duration)
	if time_remaining <= 0.0:
		_win()
		return

	# Fires at minute 4, 3, 2, 1 and repeats every laser_interval (15s) inside each minute tier.
	if _laser_phase == 0 and _next_laser_time > 0.0 and time_remaining <= _next_laser_time:
		_begin_minute_laser()


func _physics_process(delta: float) -> void:
	if _is_dead:
		return

	_update_laser(delta)
	if _laser_phase != 0:
		return

	_move_timer -= delta
	if _move_timer <= 0.0:
		_pick_random_move_direction()

	var target_velocity := _move_direction * move_speed
	velocity = velocity.move_toward(target_velocity, move_acceleration * delta)
	var pre_slide_velocity := velocity
	move_and_slide()
	_bounce_off_statues(pre_slide_velocity)
	_bounce_off_arena_border()
	_handle_contact_damage(delta)
	_handle_attacks(delta)


func take_damage(_amount: float = 1.0) -> void:
	if _is_dead or not _timer_running:
		return

	# Each player bullet hit shortens the boss countdown by three seconds.
	time_remaining = maxf(time_remaining - 0.5, 0.0)
	timer_changed.emit(time_remaining, countdown_duration)
	if time_remaining <= 0.0:
		_win()


func _win() -> void:
	if _is_dead:
		return
	_is_dead = true
	_timer_running = false
	_cancel_laser()
	_idle_sprite.stop()
	_idle_sprite.hide()
	_dead_sprite.show()
	_dead_sprite.play(&"dead")
	died.emit()


func _on_player_died() -> void:
	time_remaining = countdown_duration
	_timer_running = false
	_next_laser_time = maxf(countdown_duration - 60.0, 0.0)
	_highest_unlocked_laser_tier = 0
	_cancel_laser()
	timer_changed.emit(time_remaining, countdown_duration)


func _on_player_respawned() -> void:
	if not _is_dead:
		_next_laser_time = maxf(countdown_duration - 60.0, 0.0)
		_highest_unlocked_laser_tier = 0
		_cancel_laser()
		_timer_running = true
		timer_changed.emit(time_remaining, countdown_duration)


func _update_inconsistent_rotation(delta: float) -> void:
	_rotation_timer -= delta
	if _rotation_timer <= 0.0:
		_pick_random_angular_velocity()
	_angular_velocity = move_toward(_angular_velocity, _target_angular_velocity, 6.0 * delta)
	rotation += _angular_velocity * delta


func _pick_random_move_direction() -> void:
	_move_direction = Vector2.from_angle(randf_range(0.0, TAU))
	_move_timer = randf_range(direction_change_min, direction_change_max)


func _pick_random_angular_velocity() -> void:
	var speed := randf_range(min_angular_speed, max_angular_speed)
	var spin_sign := -1.0 if randf() < 0.5 else 1.0
	_target_angular_velocity = speed * spin_sign
	_rotation_timer = randf_range(rotation_change_min, rotation_change_max)


func _bounce_off_arena_border() -> void:
	var max_distance := maxf(arena_radius - half_size, 0.0)
	var offset := global_position - arena_center
	var dist_sq := offset.length_squared()
	if dist_sq > max_distance * max_distance and dist_sq > 0.0001:
		var normal := offset / sqrt(dist_sq)
		global_position = arena_center + normal * max_distance
		if velocity.dot(normal) > 0.0:
			velocity = velocity.bounce(normal) * bounce_restitution
			if velocity.length_squared() > 0.001:
				_move_direction = velocity.normalized()
			else:
				_move_direction = -normal
		else:
			_move_direction = -normal


func _bounce_off_statues(pre_slide_velocity: Vector2) -> void:
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		var collider := collision.get_collider()
		if collider != null and (collider.is_in_group(&"statue") or collider.is_in_group(&"menu_boundary")):
			var normal := collision.get_normal()
			if pre_slide_velocity.dot(normal) < 0.0:
				velocity = pre_slide_velocity.bounce(normal) * bounce_restitution
				if velocity.length_squared() > 0.001:
					_move_direction = velocity.normalized()
				else:
					_move_direction = normal
			else:
				_move_direction = normal
			break


func _handle_contact_damage(delta: float) -> void:
	if _contact_damage_timer > 0.0:
		_contact_damage_timer = maxf(_contact_damage_timer - delta, 0.0)
	if _contact_damage_timer > 0.0 or _contact_area == null:
		return

	for body in _contact_area.get_overlapping_bodies():
		if body.is_in_group(&"player") and body.has_method("take_damage"):
			body.take_damage(contact_damage)
			_contact_damage_timer = contact_damage_cooldown
			break


func _handle_attacks(delta: float) -> void:
	if _laser_phase != 0:
		return
	_pattern_timer -= delta
	_burst_timer -= delta
	if _pattern_timer <= 0.0:
		_pattern_index = (_pattern_index + 1) % 4
		_pattern_timer = pattern_change_interval
		_burst_timer = 0.0
	if _burst_timer <= 0.0:
		match _pattern_index:
			0:
				_fire_aimed_fan()
			1:
				_fire_radial_burst(12, _radial_rotation)
				_radial_rotation += 0.18
			2:
				_fire_aimed_fan(7, 0.16)
			3:
				_fire_radial_burst(8, _radial_rotation, 0.12)
				_radial_rotation -= 0.24
		_burst_timer = attack_burst_interval


func _fire_aimed_fan(count: int = 5, spread: float = 0.22) -> void:
	var aim := Vector2.from_angle(rotation)
	if _can_aim_at_player():
		var to_player := _player.global_position - global_position
		if to_player.length_squared() > 0.0001:
			aim = to_player.normalized()
	var start_angle := -spread * float(count - 1) * 0.5
	for i in range(count):
		_spawn_bullet(aim.rotated(start_angle + spread * i))


func _fire_radial_burst(count: int, offset: float, rotation_step: float = 0.0) -> void:
	for i in range(count):
		var angle := offset + TAU * float(i) / float(count)
		_spawn_bullet(Vector2.from_angle(angle))
	_radial_rotation += rotation_step


func _spawn_bullet(shoot_dir: Vector2) -> void:
	if bullet_scene == null or get_parent() == null:
		return
	var bullet := bullet_scene.instantiate()
	get_parent().add_child(bullet)
	bullet.global_position = global_position + shoot_dir * muzzle_offset
	if bullet.has_method("configure"):
		bullet.configure(shoot_dir, bullet_damage, &"player", self, bullet_scale, bullet_color, bullet_speed)
		bullet.set("lifetime", 5.0)


func _can_aim_at_player() -> bool:
	if _player == null or not is_instance_valid(_player):
		return false
	if _player.has_method("is_alive"):
		return bool(_player.call("is_alive"))
	return true


func _create_laser_lines() -> void:
	var scene_root := get_tree().current_scene
	if scene_root == null:
		return
	for i in range(3):
		var warning := _new_laser_line(Color(1.0, 0.72, 0.2, 0.42), laser_width * 1.8)
		var beam := _new_laser_line(Color(1.0, 0.16, 0.12, 1.0), laser_width)
		scene_root.call_deferred("add_child", warning)
		scene_root.call_deferred("add_child", beam)
		_warning_lines.append(warning)
		_beam_lines.append(beam)
	_telegraph_arc_line = _new_laser_line(Color(1.0, 0.72, 0.2, 0.45), 6.0)
	scene_root.call_deferred("add_child", _telegraph_arc_line)


func _new_laser_line(color: Color, width_value: float) -> Line2D:
	var line := Line2D.new()
	line.top_level = true
	line.width = width_value
	line.default_color = color
	line.z_index = 20
	line.antialiased = true
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	line.hide()
	return line


func _get_laser_unlock_tier(seconds_left: float) -> int:
	if seconds_left > 180.0:
		return 1
	if seconds_left > 120.0:
		return 2
	if seconds_left > 60.0:
		return 3
	return 4


func _get_unlocked_laser_patterns(seconds_left: float) -> Array[int]:
	var unlocked: Array[int] = []
	var first_laser_time := maxf(countdown_duration - 60.0, 0.0)
	if seconds_left <= first_laser_time:
		unlocked.append(LaserPattern.SWEEP_180)

	var tier := _get_laser_unlock_tier(seconds_left)
	if tier >= 2:
		unlocked.append(LaserPattern.SPIN_360)
	if tier >= 3:
		unlocked.append(LaserPattern.BOUNCE)
	if tier >= 4:
		unlocked.append(LaserPattern.FOLLOW_PLAYER)
	return unlocked


func _pick_laser_pattern_for_time(seconds_left: float) -> int:
	var tier := _get_laser_unlock_tier(seconds_left)
	var unlocked := _get_unlocked_laser_patterns(seconds_left)
	if unlocked.is_empty():
		return -1
	if tier > _highest_unlocked_laser_tier:
		_highest_unlocked_laser_tier = tier
		return unlocked[unlocked.size() - 1]
	return unlocked[randi() % unlocked.size()]


func _get_laser_active_duration() -> float:
	match _laser_pattern:
		LaserPattern.SWEEP_180:
			return laser_sweep_180_duration
		LaserPattern.SPIN_360:
			return laser_spin_360_duration
		LaserPattern.BOUNCE:
			return laser_bounce_duration
		LaserPattern.FOLLOW_PLAYER:
			return laser_follow_duration
	return laser_active_duration


func _begin_minute_laser() -> void:
	if not _can_aim_at_player():
		# Keep the scheduled mark queued until the player is alive.
		return

	var selected_pattern := _pick_laser_pattern_for_time(time_remaining)
	if selected_pattern < 0:
		return

	_laser_pattern = selected_pattern
	_laser_base_angle = _aim_angle_at_player()
	_laser_current_angle = _laser_base_angle
	_laser_spin_sign = -1.0 if randf() < 0.5 else 1.0
	_laser_phase = 1
	_laser_phase_time = laser_warning_duration
	_laser_elapsed = 0.0


func _get_laser_direction_for_phase(warning: bool, delta: float) -> Vector2:
	var active_duration := _get_laser_active_duration()
	match _laser_pattern:
		LaserPattern.SWEEP_180:
			var start_angle := _laser_base_angle - _laser_spin_sign * (PI * 0.5)
			if warning:
				return Vector2.from_angle(start_angle)
			var progress := clampf(_laser_elapsed / active_duration, 0.0, 1.0)
			return Vector2.from_angle(start_angle + _laser_spin_sign * PI * progress)
		LaserPattern.SPIN_360:
			if warning:
				return Vector2.from_angle(_laser_base_angle)
			var progress := clampf(_laser_elapsed / active_duration, 0.0, 1.0)
			return Vector2.from_angle(_laser_base_angle + _laser_spin_sign * TAU * progress)
		LaserPattern.BOUNCE:
			return Vector2.from_angle(_laser_base_angle)
		LaserPattern.FOLLOW_PLAYER:
			if not warning:
				var target_angle := _aim_angle_at_player()
				_laser_current_angle = rotate_toward(_laser_current_angle, target_angle, laser_follow_turn_speed * delta)
			return Vector2.from_angle(_laser_current_angle)
	return Vector2.from_angle(_laser_base_angle)


func _update_laser(delta: float) -> void:
	if _laser_phase == 0:
		return

	_laser_phase_time -= delta
	if _laser_phase == 1:
		var direction := _get_laser_direction_for_phase(true, delta)
		_refresh_laser_lines([direction], true)
		_refresh_telegraph_arc(true)
		if _laser_phase_time <= 0.0:
			_laser_phase = 2
			_laser_phase_time = _get_laser_active_duration()
			_laser_elapsed = 0.0
			_laser_current_angle = _laser_base_angle
			if _laser_pattern == LaserPattern.BOUNCE and _player != null:
				var camera := _player.get_node_or_null("Camera2D")
				if camera != null and camera.has_method("shake_screen"):
					camera.shake_screen()
			_refresh_telegraph_arc(false)
	elif _laser_phase == 2:
		_laser_elapsed += delta
		var direction := _get_laser_direction_for_phase(false, delta)
		_refresh_laser_lines([direction], false)
		if _laser_phase_time <= 0.0:
			_cancel_laser()
			_schedule_next_laser()


func _schedule_next_laser() -> void:
	var first_laser_time := maxf(countdown_duration - 60.0, 0.0)
	if time_remaining >= first_laser_time:
		_next_laser_time = 0.0
		return

	# The 15-second repeats begin only after the first laser at the 4:00 mark.
	_next_laser_time = floorf(maxf(time_remaining - 0.001, 0.0) / laser_interval) * laser_interval


func _refresh_telegraph_arc(visible_arc: bool) -> void:
	if _telegraph_arc_line == null:
		return
	if not visible_arc or (_laser_pattern != LaserPattern.SWEEP_180 and _laser_pattern != LaserPattern.SPIN_360):
		_telegraph_arc_line.hide()
		return

	var arc_radius := maxf(half_size + 72.0, 120.0)
	var start_angle := _laser_base_angle
	var sweep_angle := _laser_spin_sign * TAU
	var steps := 48
	if _laser_pattern == LaserPattern.SWEEP_180:
		start_angle = _laser_base_angle - _laser_spin_sign * (PI * 0.5)
		sweep_angle = _laser_spin_sign * PI
		steps = 28

	_telegraph_arc_line.global_position = Vector2.ZERO
	_telegraph_arc_line.clear_points()
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var angle := start_angle + sweep_angle * t
		_telegraph_arc_line.add_point(global_position + Vector2.from_angle(angle) * arc_radius)
	_telegraph_arc_line.show()


func _refresh_laser_lines(directions: Array[Vector2], warning: bool) -> void:
	var lines := _warning_lines if warning else _beam_lines
	for i in range(lines.size()):
		if i >= directions.size():
			lines[i].hide()
			continue

		var direction := directions[i].normalized()
		var origin := global_position
		var points: PackedVector2Array
		if _laser_pattern == LaserPattern.BOUNCE:
			points = _trace_bouncing_laser(origin, direction, warning)
		else:
			points = _trace_straight_laser(origin, direction, warning)

		if _laser_phase == 0:
			return

		var line := lines[i]
		line.global_position = Vector2.ZERO
		line.points = points
		line.width = laser_width * (1.8 if warning else 1.0)
		line.show()

	var hidden_lines := _beam_lines if warning else _warning_lines
	for line in hidden_lines:
		line.hide()


func _trace_straight_laser(origin: Vector2, direction: Vector2, warning: bool) -> PackedVector2Array:
	var end_point := origin + direction * laser_range
	var query := PhysicsRayQueryParameters2D.create(origin, end_point)
	query.collision_mask = 1
	var exclude: Array[RID] = [get_rid()]
	if warning and _player is CollisionObject2D:
		exclude.append((_player as CollisionObject2D).get_rid())
	query.exclude = exclude
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		end_point = hit["position"]
		var collider = hit["collider"]
		if not warning and collider == _player and _player.has_method("take_damage"):
			_player.take_damage(999999.0)
	return PackedVector2Array([origin, end_point])


func _trace_bouncing_laser(start_origin: Vector2, start_direction: Vector2, warning: bool) -> PackedVector2Array:
	var points := PackedVector2Array([start_origin])
	var cur_origin := start_origin
	var cur_dir := start_direction.normalized()
	var space_state := get_world_2d().direct_space_state
	var max_segments := laser_max_bounces + 1

	for _segment in range(max_segments):
		var arena_hit := _intersect_ray_with_arena_border(cur_origin, cur_dir)
		var max_dist := laser_range
		if not arena_hit.is_empty():
			max_dist = minf(max_dist, float(arena_hit["distance"]))

		var ray_end := cur_origin + cur_dir * max_dist
		var query := PhysicsRayQueryParameters2D.create(cur_origin, ray_end)
		query.collision_mask = 1
		var exclude: Array[RID] = [get_rid()]
		if warning and _player is CollisionObject2D:
			exclude.append((_player as CollisionObject2D).get_rid())
		query.exclude = exclude

		var hit := space_state.intersect_ray(query)
		if not hit.is_empty():
			var hit_pos: Vector2 = hit["position"]
			points.append(hit_pos)
			var collider = hit["collider"]
			if not warning and collider == _player and _player.has_method("take_damage"):
				_player.take_damage(999999.0)
				break

			var hit_normal: Vector2 = hit["normal"]
			if hit_normal.length_squared() < 0.0001:
				break
			var normal := hit_normal.normalized()
			cur_dir = cur_dir.bounce(normal).normalized()
			cur_origin = hit_pos + normal * 1.5
		elif not arena_hit.is_empty() and float(arena_hit["distance"]) <= laser_range:
			var hit_pos: Vector2 = arena_hit["position"]
			var hit_normal: Vector2 = arena_hit["normal"]
			points.append(hit_pos)
			cur_dir = cur_dir.bounce(hit_normal).normalized()
			cur_origin = hit_pos + hit_normal * 1.5
		else:
			points.append(ray_end)
			break

	return points


func _intersect_ray_with_arena_border(origin: Vector2, direction: Vector2) -> Dictionary:
	var oc := origin - arena_center
	var b := oc.dot(direction)
	var c := oc.length_squared() - arena_radius * arena_radius
	var disc := b * b - c
	if disc < 0.0:
		return {}
	var dist := -b + sqrt(disc)
	if dist <= 0.001:
		return {}
	var hit_pos := origin + direction * dist
	var inward_normal := (arena_center - hit_pos).normalized()
	if inward_normal.length_squared() < 0.0001:
		return {}
	return {
		"distance": dist,
		"position": hit_pos,
		"normal": inward_normal,
	}


func _aim_angle_at_player() -> float:
	if _can_aim_at_player():
		var to_player := _player.global_position - global_position
		if to_player.length_squared() > 0.0001:
			return to_player.angle()
	return rotation


func _cancel_laser() -> void:
	_laser_phase = 0
	_laser_phase_time = 0.0
	for line in _warning_lines:
		line.hide()
	for line in _beam_lines:
		line.hide()
	if _telegraph_arc_line != null:
		_telegraph_arc_line.hide()
