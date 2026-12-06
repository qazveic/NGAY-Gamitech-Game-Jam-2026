extends CharacterBody2D
## Top-down 2D square player that moves along the X and Y axes.

signal health_changed(current_health: float, max_health: float)
signal died
signal respawn_countdown_changed(seconds_left: float)
signal respawned

@export var speed: float = 500.0
@export var acceleration: float = 1500.0
@export var deceleration: float = 1500.0
@export var half_size: float = 25.0

@export_group("Combat")
@export var bullet_scene: PackedScene = preload("res://scenes/bullet.tscn")
@export var fire_interval: float = 0.2
@export var muzzle_offset: float = 54.0
@export var bullet_damage: float = 1.0
@export var bullet_speed: float = 1200.0
@export var bullet_color: Color = Color(1.0, 0.85, 0.25, 1.0)

@export_group("Health")
@export var max_health: float = 10.0
@export var respawn_delay: float = 5.0
@export var statue_scene: PackedScene = preload("res://scenes/player_statue.tscn")

@export_group("Arena")
@export var arena_path: NodePath
@export var arena_radius: float = 1360.0
@export var arena_center: Vector2 = Vector2.ZERO

var current_health: float = 10.0
var _is_dead: bool = false
var _respawn_timer: float = 0.0
var _fire_cooldown: float = 0.0
var _spawn_position: Vector2 = Vector2.ZERO

@onready var _collision_shape: CollisionShape2D = $CollisionShape2D
@onready var _shoot_sfx: AudioStreamPlayer2D = get_node_or_null("ShootSFX") as AudioStreamPlayer2D


func _ready() -> void:
	add_to_group(&"player")
	_spawn_position = global_position

	var arena := get_node_or_null(arena_path)
	if arena is Node2D:
		arena_center = (arena as Node2D).global_position
		var radius_value = arena.get("radius")
		if radius_value != null:
			arena_radius = float(radius_value)

	current_health = max_health
	health_changed.emit(current_health, max_health)


func _process(_delta: float) -> void:
	if _is_dead:
		return
	_rotate_toward_mouse()


func _physics_process(delta: float) -> void:
	if _is_dead:
		_respawn_timer = maxf(_respawn_timer - delta, 0.0)
		respawn_countdown_changed.emit(_respawn_timer)
		if _respawn_timer <= 0.0:
			_respawn()
		return

	var direction := _get_move_direction()
	var target_velocity := direction * speed

	if direction != Vector2.ZERO:
		velocity = velocity.move_toward(target_velocity, acceleration * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, deceleration * delta)

	move_and_slide()
	_clamp_to_arena()
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_handle_auto_fire(delta)
	else:
		_fire_cooldown = 0.0


func is_alive() -> bool:
	return not _is_dead


func take_damage(amount: float = 1.0) -> void:
	if _is_dead or amount <= 0.0 or current_health <= 0.0:
		return
	current_health = maxf(current_health - amount, 0.0)
	health_changed.emit(current_health, max_health)
	if current_health <= 0.0:
		_die()


func heal(amount: float = 1.0) -> void:
	if _is_dead or amount <= 0.0 or current_health <= 0.0:
		return
	current_health = minf(current_health + amount, max_health)
	health_changed.emit(current_health, max_health)


func _die() -> void:
	_is_dead = true
	_respawn_timer = respawn_delay
	velocity = Vector2.ZERO
	visible = false
	if _collision_shape != null:
		_collision_shape.set_deferred("disabled", true)
	_spawn_statue()
	died.emit()
	respawn_countdown_changed.emit(_respawn_timer)


func _respawn() -> void:
	_is_dead = false
	_respawn_timer = 0.0
	_fire_cooldown = 0.0
	velocity = Vector2.ZERO
	global_position = _find_safe_respawn_position()
	visible = true
	if _collision_shape != null:
		_collision_shape.set_deferred("disabled", false)
	current_health = max_health
	health_changed.emit(current_health, max_health)
	respawned.emit()


func _spawn_statue() -> void:
	if statue_scene == null or get_parent() == null:
		return
	var statue := statue_scene.instantiate()
	get_parent().call_deferred("add_child", statue)
	if statue is Node2D:
		var statue_node := statue as Node2D
		statue_node.global_position = global_position
		statue_node.rotation = rotation


func _find_safe_respawn_position() -> Vector2:
	var clearance := 72.0
	var statues := get_tree().get_nodes_in_group(&"statue")
	if _is_position_clear_of_statues(_spawn_position, statues, clearance):
		return _spawn_position

	var max_arena_dist := maxf(arena_radius - half_size, 0.0)
	for ring in range(1, 8):
		var ring_dist := float(ring) * 80.0
		for step in range(12):
			var angle := float(step) * (TAU / 12.0)
			var candidate := _spawn_position + Vector2.from_angle(angle) * ring_dist
			if (candidate - arena_center).length_squared() <= max_arena_dist * max_arena_dist:
				if _is_position_clear_of_statues(candidate, statues, clearance):
					return candidate

	return _spawn_position


func _is_position_clear_of_statues(pos: Vector2, statues: Array, clearance: float) -> bool:
	var min_dist_sq := clearance * clearance
	for node in statues:
		if node is Node2D and is_instance_valid(node):
			if pos.distance_squared_to((node as Node2D).global_position) < min_dist_sq:
				return false
	return true


func _handle_auto_fire(delta: float) -> void:
	_fire_cooldown = maxf(_fire_cooldown - delta, 0.0)
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and _fire_cooldown <= 0.0:
		_shoot()
		_fire_cooldown = fire_interval


func _shoot() -> void:
	if bullet_scene == null or get_parent() == null:
		return
	if _shoot_sfx != null:
		_shoot_sfx.play()
	var bullet := bullet_scene.instantiate()
	var forward := Vector2.RIGHT.rotated(rotation)
	get_parent().add_child(bullet)
	bullet.global_position = global_position + forward * muzzle_offset
	if bullet.has_method("configure"):
		bullet.configure(
			forward,
			bullet_damage,
			&"boss",
			self,
			1.0,
			bullet_color,
			bullet_speed
		)
		bullet.set("lifetime", float(bullet.get("lifetime")) * 0.576)


func _rotate_toward_mouse() -> void:
	var to_mouse := get_global_mouse_position() - global_position
	if to_mouse.length_squared() > 0.0001:
		rotation = to_mouse.angle()


func _get_move_direction() -> Vector2:
	var x := 0.0
	var y := 0.0

	if Input.is_action_pressed("ui_right") or Input.is_physical_key_pressed(KEY_D):
		x += 1.0
	if Input.is_action_pressed("ui_left") or Input.is_physical_key_pressed(KEY_A):
		x -= 1.0
	if Input.is_action_pressed("ui_down") or Input.is_physical_key_pressed(KEY_S):
		y += 1.0
	if Input.is_action_pressed("ui_up") or Input.is_physical_key_pressed(KEY_W):
		y -= 1.0

	var dir := Vector2(x, y)
	if dir.length_squared() > 1.0:
		dir = dir.normalized()
	return dir


func _clamp_to_arena() -> void:
	var max_distance := maxf(arena_radius - half_size, 0.0)
	var offset := global_position - arena_center
	var dist_sq := offset.length_squared()
	if dist_sq > max_distance * max_distance and dist_sq > 0.0001:
		var normal := offset / sqrt(dist_sq)
		global_position = arena_center + normal * max_distance
		var outward_speed := velocity.dot(normal)
		if outward_speed > 0.0:
			velocity -= normal * outward_speed
