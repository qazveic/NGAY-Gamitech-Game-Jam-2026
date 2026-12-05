extends Area2D
## Projectile fired forward along the direction the player is facing.

@export var speed: float = 650.0
@export var damage: int = 1
@export var lifetime: float = 3.0

var direction: Vector2 = Vector2.RIGHT


func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()


func _on_screen_exited() -> void:
	queue_free()
