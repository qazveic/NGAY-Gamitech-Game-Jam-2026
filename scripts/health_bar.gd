extends ProgressBar
## Displays the player's current and maximum health points.

@export var player_path: NodePath

@onready var _health_label: Label = $HealthLabel


func _ready() -> void:
	var player := get_node_or_null(player_path)
	if player == null:
		return

	if player.has_signal("health_changed"):
		player.health_changed.connect(_on_health_changed)

	var current = player.get("current_health")
	var maximum = player.get("max_health")
	if current != null and maximum != null:
		_on_health_changed(int(current), int(maximum))


func _on_health_changed(current_health: int, max_health: int) -> void:
	max_value = max_health
	value = current_health
	if _health_label != null:
		_health_label.text = "HP: %d / %d" % [current_health, max_health]
