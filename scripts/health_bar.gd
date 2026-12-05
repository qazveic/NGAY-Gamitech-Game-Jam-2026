extends ProgressBar
## Displays player health or the boss's remaining survival time.

@export var player_path: NodePath
@export var label_prefix: String = "HP"
@export var dead_text: String = ""

@onready var _health_label: Label = $HealthLabel

var _is_timer_display: bool = false


func _ready() -> void:
	var target := get_node_or_null(player_path)
	if target == null:
		return

	if target.has_signal("timer_changed"):
		_is_timer_display = true
		target.timer_changed.connect(_on_timer_changed)
		target.died.connect(_on_boss_won)
		var duration = target.get("countdown_duration")
		if duration != null:
			_on_timer_changed(float(duration), float(duration))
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


#region New Code Region
func _on_timer_changed(seconds_left: float, duration: float) -> void:
#endregion
	max_value = duration
	value = seconds_left
	if _health_label != null:
		_health_label.text = "%s: %s" % [label_prefix, _format_time(seconds_left)]


func _on_boss_won() -> void:
	value = 0.0
	if _health_label != null and dead_text != "":
		_health_label.text = dead_text


func _format_time(seconds: float) -> String:
	var total_seconds := maxi(int(ceilf(seconds)), 0)
	return "%02d:%02d" % [total_seconds / 60, total_seconds % 60]


func _format_hp(amount: float) -> String:
	var rounded_amount := roundf(amount)
	if is_equal_approx(amount, rounded_amount):
		return str(int(rounded_amount))
	return "%.1f" % amount
