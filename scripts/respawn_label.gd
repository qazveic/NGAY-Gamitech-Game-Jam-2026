extends Label
## Shows a countdown message while the player is waiting to respawn.

@export var player_path: NodePath


func _ready() -> void:
	visible = false
	var player := get_node_or_null(player_path)
	if player == null:
		return
	if player.has_signal("respawn_countdown_changed"):
		player.respawn_countdown_changed.connect(_on_respawn_countdown_changed)
	if player.has_signal("respawned"):
		player.respawned.connect(_on_respawned)


func _on_respawn_countdown_changed(seconds_left: float) -> void:
	if seconds_left <= 0.0:
		visible = false
		return
	visible = true
	text = "YOU DIED\nRespawning in %d..." % int(ceilf(seconds_left))


func _on_respawned() -> void:
	visible = false
