extends CanvasLayer
## Pause overlay and resume countdown.

signal resume_requested
signal resume_countdown_finished
signal restart_requested
signal menu_requested

var _overlay: Control
var _dim: ColorRect
var _center: CenterContainer
var _countdown_label: Label
var _resume_button: Button
var _countdown_active: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	_build_menu()


func is_open() -> bool:
	return _overlay.visible


func is_counting_down() -> bool:
	return _countdown_active


func show_menu() -> void:
	_overlay.show()
	_dim.show()
	_center.show()
	_countdown_label.hide()
	if is_instance_valid(_resume_button):
		_resume_button.grab_focus()


func hide_menu() -> void:
	_overlay.hide()


func start_resume_countdown() -> void:
	if _countdown_active:
		return
	_countdown_active = true
	_overlay.show()
	_dim.hide()
	_center.hide()
	_countdown_label.show()
	for seconds_left in range(3, 0, -1):
		_countdown_label.text = str(seconds_left)
		await get_tree().create_timer(1.0, true).timeout
	_countdown_label.hide()
	_overlay.hide()
	_dim.show()
	_center.show()
	_countdown_active = false
	resume_countdown_finished.emit()


func _build_menu() -> void:
	_overlay = Control.new()
	_overlay.name = "Overlay"
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_overlay)

	_dim = ColorRect.new()
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.color = Color(0.02, 0.03, 0.05, 0.78)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.add_child(_dim)

	_center = CenterContainer.new()
	_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(320.0, 0.0)
	_center.add_child(panel)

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

	_countdown_label = Label.new()
	_countdown_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_countdown_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_countdown_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_countdown_label.add_theme_font_size_override("font_size", 96)
	_countdown_label.add_theme_color_override("font_color", Color.WHITE)
	_countdown_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_countdown_label.hide()
	_overlay.add_child(_countdown_label)


func _add_button(container: VBoxContainer, label: String, node_name: String, callback: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = label
	button.custom_minimum_size = Vector2(280.0, 48.0)
	button.pressed.connect(callback)
	container.add_child(button)
	return button
