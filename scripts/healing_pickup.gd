extends Area2D

@export var heal_amount: float = 2.0

const OUTER_COLOR := Color(0.08, 0.24, 0.14, 1.0)
const INNER_COLOR := Color(0.18, 0.85, 0.38, 1.0)
const PLUS_COLOR := Color(1.0, 1.0, 1.0, 1.0)


func _ready() -> void:
	add_to_group(&"healing_pickup")
	body_entered.connect(_on_body_entered)
	queue_redraw()


func _draw() -> void:
	draw_circle(Vector2.ZERO, 22.0, OUTER_COLOR)
	draw_circle(Vector2.ZERO, 18.0, INNER_COLOR)
	draw_rect(Rect2(-4.0, -13.0, 8.0, 26.0), PLUS_COLOR)
	draw_rect(Rect2(-13.0, -4.0, 26.0, 8.0), PLUS_COLOR)


func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group(&"player") or not body.has_method("heal"):
		return

	var current_health := float(body.get("current_health"))
	var maximum_health := float(body.get("max_health"))
	if current_health >= maximum_health:
		return

	body.heal(heal_amount)
	queue_free()
