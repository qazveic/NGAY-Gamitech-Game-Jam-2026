extends Label
## Shows the boss survival countdown without a progress bar.

@export var boss_path: NodePath
@export var label_prefix: String = "BOSS"
@export var dead_text: String = "BOSS DEFEATED"


func _ready() -> void:
	var boss := get_node_or_null(boss_path)
	if boss == null:
		return

	if boss.has_signal("timer_changed"):
		boss.timer_changed.connect(_on_timer_changed)
		var duration = boss.get("countdown_duration")
		if duration != null:
			_on_timer_changed(float(duration), float(duration))
	if boss.has_signal("died"):
		boss.died.connect(_on_boss_died)


func _on_timer_changed(seconds_left: float, _duration: float) -> void:
	text = "%s: %s" % [label_prefix, _format_time(seconds_left)]


func _on_boss_died() -> void:
	if dead_text != "":
		text = dead_text


func _format_time(seconds: float) -> String:
	var total_seconds := maxi(int(ceilf(seconds)), 0)
	return "%02d:%02d" % [total_seconds / 60, total_seconds % 60]
