extends CharacterBody2D
## Top-down 2D square player that moves along the X and Y axes.

signal health_changed(current_health: int, max_health: int)
signal died

@export var speed: float = 400.0
@export var acceleration: float = 1200.0
@export var deceleration: float = 1200.0
@export var half_size: float = 24.0

@export_group("Combat")
@export var bullet_scene: PackedScene = preload("res://scenes/bullet.tscn")
@export var fire_interval: float = 0.2
@export var muzzle_offset: float = 54.0

@export_group("Health")
@export var max_health: int = 10

@export_group("Arena")
@export var arena_path: NodePath
@export var arena_radius: float = 1600.0
@export var arena_center: Vector2 = Vector2.ZERO

var current_health: int = 10
var _fire_cooldown: float = 0.0


func _ready() -> void:
	var arena := get_node_or_null(arena_path)
	if arena is Node2D:
		arena_center = (arena as Node2D).global_position
		var radius_value = arena.get("radius")
		if radius_value != null:
			arena_radius = float(radius_value)

	current_health = max_health
	health_changed.emit(current_health, max_health)


func _process(_delta: float) -> void:
	_rotate_toward_mouse()


func _physics_process(delta: float) -> void:
	var direction := _get_move_direction()
	var target_velocity := direction * speed

	if direction != Vector2.ZERO:
		velocity = velocity.move_toward(target_velocity, acceleration * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, deceleration * delta)

	move_and_slide()
	_clamp_to_arena()
	_handle_auto_fire(delta)


func take_damage(amount: int = 1) -> void:
	if amount <= 0 or current_health <= 0:
		return
	current_health = maxi(current_health - amount, 0)
	health_changed.emit(current_health, max_health)
	if current_health == 0:
		died.emit()


func heal(amount: int = 1) -> void:
	if amount <= 0 or current_health <= 0:
		return
	current_health = mini(current_health + amount, max_health)
	health_changed.emit(current_health, max_health)


func _handle_auto_fire(delta: float) -> void:
	_fire_cooldown -= delta
	if _fire_cooldown <= 0.0:
		_shoot()
		_fire_cooldown = fire_interval


func _shoot() -> void:
	if bullet_scene == null or get_parent() == null:
		return
	var bullet := bullet_scene.instantiate()
	var forward := Vector2.RIGHT.rotated(rotation)
	get_parent().add_child(bullet)
	bullet.global_position = global_position + forward * muzzle_offset
	bullet.rotation = rotation
	bullet.set("direction", forward)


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
