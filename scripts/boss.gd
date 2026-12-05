extends CharacterBody2D
## Square boss that moves randomly, bounces off the arena barrier,
## rotates at inconsistent angular speeds, and fires larger bullets.

signal health_changed(current_health: float, max_health: float)
signal died

@export var half_size: float = 48.0

@export_group("Movement")
@export var move_speed: float = 200.0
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
@export var fire_interval: float = 0.45
@export var bullet_speed: float = 520.0
@export var bullet_scale: float = 1.8
@export var bullet_color: Color = Color(1.0, 0.35, 0.25, 1.0)
@export var bullet_damage: float = 1.5
@export var muzzle_offset: float = 60.0
@export_range(0.0, 1.0) var aim_at_player_chance: float = 0.25
@export var contact_damage: float = 2.0
@export var contact_damage_cooldown: float = 0.8
@export var player_path: NodePath

@export_group("Health")
@export var max_health: float = 30.0

@export_group("Arena")
@export var arena_path: NodePath
@export var arena_radius: float = 1600.0
@export var arena_center: Vector2 = Vector2.ZERO

var current_health: float = 30.0
var _is_dead: bool = false
var _move_direction: Vector2 = Vector2.RIGHT
var _move_timer: float = 0.0
var _angular_velocity: float = 2.0
var _target_angular_velocity: float = 2.0
var _rotation_timer: float = 0.0
var _fire_cooldown: float = 0.45
var _contact_damage_timer: float = 0.0
var _player: Node2D = null

@onready var _contact_area: Area2D = $ContactArea


func _ready() -> void:
	add_to_group(&"boss")

	var arena := get_node_or_null(arena_path)
	if arena is Node2D:
		arena_center = (arena as Node2D).global_position
		var radius_value = arena.get("radius")
		if radius_value != null:
			arena_radius = float(radius_value)

	var player_node := get_node_or_null(player_path)
	if player_node is Node2D:
		_player = player_node as Node2D

	current_health = max_health
	health_changed.emit(current_health, max_health)

	_pick_random_move_direction()
	_pick_random_angular_velocity()
	_angular_velocity = _target_angular_velocity


func _process(delta: float) -> void:
	if _is_dead:
		return
	_update_inconsistent_rotation(delta)


func _physics_process(delta: float) -> void:
	if _is_dead:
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
	_handle_shooting(delta)


func take_damage(amount: float = 1.0) -> void:
	if _is_dead or amount <= 0.0 or current_health <= 0.0:
		return
	current_health = maxf(current_health - amount, 0.0)
	health_changed.emit(current_health, max_health)
	if current_health <= 0.0:
		_is_dead = true
		died.emit()
		queue_free()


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
		if collider != null and collider.is_in_group(&"statue"):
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


func _handle_shooting(delta: float) -> void:
	_fire_cooldown -= delta
	if _fire_cooldown <= 0.0:
		_shoot()
		_fire_cooldown = fire_interval


func _shoot() -> void:
	if bullet_scene == null or get_parent() == null:
		return
	var shoot_dir := _pick_shoot_direction()
	var bullet := bullet_scene.instantiate()
	get_parent().add_child(bullet)
	bullet.global_position = global_position + shoot_dir * muzzle_offset
	if bullet.has_method("configure"):
		bullet.configure(
			shoot_dir,
			bullet_damage,
			&"player",
			self,
			bullet_scale,
			bullet_color,
			bullet_speed
		)


func _pick_shoot_direction() -> Vector2:
	if _can_aim_at_player() and randf() < aim_at_player_chance:
		var to_player := _player.global_position - global_position
		if to_player.length_squared() > 0.0001:
			return to_player.normalized()
	return Vector2.from_angle(randf_range(0.0, TAU))


func _can_aim_at_player() -> bool:
	if _player == null or not is_instance_valid(_player):
		return false
	if _player.has_method("is_alive"):
		return bool(_player.call("is_alive"))
	return true
