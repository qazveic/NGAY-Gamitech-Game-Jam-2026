extends Area2D

@export var heal_amount: float = 2.0

const HEAL_TEXTURE: Texture2D = preload("res://assets/heal.png")


func _ready() -> void:
	add_to_group(&"healing_pickup")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body_entered.connect(_on_body_entered)
	queue_redraw()


func _draw() -> void:
	draw_texture_rect(HEAL_TEXTURE, Rect2(-16.0, -16.0, 32.0, 32.0), false)


func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group(&"player") or not body.has_method("heal"):
		return

	var current_health := float(body.get("current_health"))
	var maximum_health := float(body.get("max_health"))
	if current_health >= maximum_health:
		return

	body.heal(heal_amount)
	queue_free()
