extends Area2D
## Projectile fired by either the player or the boss.

const BOSS_BULLET_TEXTURE: Texture2D = preload("res://assets/boss_bullet.png")
const PLAYER_BULLET_TEXTURE: Texture2D = preload("res://assets/player_bullet.png")

@export var speed: float = 800.0
@export var damage: float = 1.0
@export var lifetime: float = 3.0

var launch_direction: Vector2 = Vector2.RIGHT
var target_group: StringName = &""
var shooter: Node2D = null

@onready var _visual: Sprite2D = $Visual


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func configure(
	p_direction: Vector2,
	p_damage: float,
	p_target_group: StringName,
	p_shooter: Node2D,
	p_scale: float = 1.0,
	_p_color: Color = Color(1.0, 0.85, 0.25, 1.0),
	p_speed: float = 650.0
) -> void:
	# Simpan arah saat ditembak; arah ini tidak berubah selama peluru terbang.
	launch_direction = p_direction.normalized()
	damage = p_damage
	target_group = p_target_group
	shooter = p_shooter
	speed = p_speed
	rotation = launch_direction.angle()
	var size_multiplier := 2.0 if target_group == &"boss" else 1.0
	scale = Vector2(p_scale * size_multiplier, p_scale * size_multiplier)
	if _visual != null:
		_visual.texture = BOSS_BULLET_TEXTURE if target_group == &"player" else PLAYER_BULLET_TEXTURE
		_visual.rotation = -PI * 0.5


func _physics_process(delta: float) -> void:
	global_position += launch_direction * speed * delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if body == shooter:
		return
	if body.is_in_group(&"statue"):
		queue_free()
		return
	if target_group != &"" and not body.is_in_group(target_group):
		return
	if body.has_method("take_damage"):
		body.take_damage(damage)
		queue_free()


func _on_screen_exited() -> void:
	queue_free()
