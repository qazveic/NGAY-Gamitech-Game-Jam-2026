extends CharacterBody2D
## Top-down 2D square player that moves along the X and Y axes.

@export var speed: float = 320.0
@export var half_size: float = 24.0


func _physics_process(_delta: float) -> void:
	var direction := _get_move_direction()
	velocity = direction * speed
	move_and_slide()
	_clamp_to_viewport()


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


func _clamp_to_viewport() -> void:
	var viewport_size := get_viewport_rect().size
	global_position.x = clampf(global_position.x, half_size, viewport_size.x - half_size)
	global_position.y = clampf(global_position.y, half_size, viewport_size.y - half_size)
