extends CanvasLayer
## Standalone pause menu node and its controls.

signal resume_requested
signal restart_requested
signal menu_requested

var _overlay: Control
var _resume_button: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	_build_menu()


func is_open() -> bool:
	return _overlay.visible


func show_menu() -> void:
	_overlay.show()
	if is_instance_valid(_resume_button):
		_resume_button.grab_focus()


func hide_menu() -> void:
	_overlay.hide()


func _build_menu() -> void:
	_overlay = Control.new()
	_overlay.name = "Overlay"
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.05, 0.78)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(320.0, 0.0)
	center.add_child(panel)

	var buttons := VBoxContainer.new()
	buttons.name = "VBoxContainer"
	buttons.add_theme_constant_override("separation", 12)
	panel.add_child(buttons)

	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	buttons.add_child(title)

	_resume_button = _add_button(buttons, "Resume", "ResumeButton", resume_requested.emit)
	_add_button(buttons, "Restart", "RestartButton", restart_requested.emit)
	_add_button(buttons, "Back to Menu", "MenuButton", menu_requested.emit)


func _add_button(container: VBoxContainer, label: String, node_name: String, callback: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = label
	button.custom_minimum_size = Vector2(280.0, 48.0)
	button.pressed.connect(callback)
	container.add_child(button)
	return button
