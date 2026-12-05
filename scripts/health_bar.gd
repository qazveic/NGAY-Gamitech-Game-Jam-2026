extends ProgressBar
## Displays an entity's current and maximum health points.

@export var player_path: NodePath
@export var label_prefix: String = "HP"
@export var dead_text: String = ""

@onready var _health_label: Label = $HealthLabel


func _ready() -> void:
	var target := get_node_or_null(player_path)
	if target == null:
		return

	if target.has_signal("health_changed"):
		target.health_changed.connect(_on_health_changed)

	var current = target.get("current_health")
	var maximum = target.get("max_health")
	if current != null and maximum != null:
		_on_health_changed(float(current), float(maximum))


func _on_health_changed(current_health: float, max_health: float) -> void:
	max_value = max_health
	value = current_health
	if _health_label == null:
		return
	if current_health <= 0.0 and dead_text != "":
		_health_label.text = dead_text
	else:
		_health_label.text = "%s: %s / %s" % [label_prefix, _format_hp(current_health), _format_hp(max_health)]


func _format_hp(amount: float) -> String:
	var rounded_amount := roundf(amount)
	if is_equal_approx(amount, rounded_amount):
		return str(int(rounded_amount))
	return "%.1f" % amount
