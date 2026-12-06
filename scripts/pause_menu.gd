extends CanvasLayer
## Pause overlay and resume countdown.

signal resume_requested
signal resume_countdown_finished
signal restart_requested
signal menu_requested

const MENU_FONT: FontFile = preload("res://assets/fonts/monogram-extended.ttf")
const BUTTON_FONT_SIZE: int = 38
const DIM_COLOR := Color(0.02, 0.03, 0.05, 0.72)

var _overlay: Control
var _dim: ColorRect
var _content: VBoxContainer
var _timer_label: Label
var _countdown_label: Label
var _resume_button: Button
var _buttons: Array[Button] = []
var _underlines: Dictionary = {}
var _countdown_active: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	_build_menu()
	call_deferred("_connect_boss_timer")


func is_open() -> bool:
	return _overlay.visible


func is_counting_down() -> bool:
	return _countdown_active


func show_menu() -> void:
	_dim.color = DIM_COLOR
	_overlay.show()
	_content.show()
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
	_content.hide()
	_countdown_label.show()
	var fade_tween := create_tween()
	fade_tween.set_trans(Tween.TRANS_SINE)
	fade_tween.set_ease(Tween.EASE_IN_OUT)
	fade_tween.tween_property(_dim, "color", Color(DIM_COLOR.r, DIM_COLOR.g, DIM_COLOR.b, 0.0), 3.0)
	for seconds_left in range(3, 0, -1):
		_countdown_label.text = str(seconds_left)
		await get_tree().create_timer(1.0, true).timeout
	await fade_tween.finished
	_countdown_label.hide()
	_overlay.hide()
	_content.show()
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
	_dim.color = DIM_COLOR
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.add_child(_dim)
 
	_timer_label = Label.new()
	_timer_label.anchor_left = 0.5
	_timer_label.anchor_right = 0.5
	_timer_label.anchor_top = 0.0
	_timer_label.anchor_bottom = 0.0
	_timer_label.offset_left = -180.0
	_timer_label.offset_right = 180.0
	_timer_label.offset_top = 12.0
	_timer_label.offset_bottom = 58.0
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_timer_label.add_theme_font_override("font", MENU_FONT)
	_timer_label.add_theme_font_size_override("font_size", 64)
	_timer_label.add_theme_color_override("font_color", Color.WHITE)
	_timer_label.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.08, 1.0))
	_timer_label.add_theme_constant_override("outline_size", 5)
	_timer_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_timer_label)
 
	_content = VBoxContainer.new()
	_content.name = "PauseMenuContent"
	_content.alignment = BoxContainer.ALIGNMENT_CENTER
	_content.add_theme_constant_override("separation", 12)
	_content.anchor_left = 0.5
	_content.anchor_right = 0.5
	_content.anchor_top = 0.5
	_content.anchor_bottom = 0.5
	_content.offset_left = -220.0
	_content.offset_right = 220.0
	_content.offset_top = -170.0
	_content.offset_bottom = 170.0
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_content)
 
	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", MENU_FONT)
	title.add_theme_font_size_override("font_size", 42)
	title.add_theme_color_override("font_color", Color.WHITE)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(title)
 
	_resume_button = _add_button("Resume", "ResumeButton", resume_requested.emit)
	_add_button("Restart", "RestartButton", restart_requested.emit)
	_add_button("Back to Menu", "MenuButton", menu_requested.emit)
 
	_countdown_label = Label.new()
	_countdown_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_countdown_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_countdown_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_countdown_label.add_theme_font_override("font", MENU_FONT)
	_countdown_label.add_theme_font_size_override("font_size", 96)
	_countdown_label.add_theme_color_override("font_color", Color.WHITE)
	_countdown_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_countdown_label.hide()
	_overlay.add_child(_countdown_label)


func _connect_boss_timer() -> void:
	var boss := get_tree().get_first_node_in_group(&"boss")
	if boss == null or not boss.has_signal("timer_changed"):
		return
	boss.timer_changed.connect(_on_boss_timer_changed)
	var seconds_left = boss.get("time_remaining")
	var duration = boss.get("countdown_duration")
	if seconds_left != null:
		_on_boss_timer_changed(float(seconds_left), float(duration) if duration != null else 0.0)


func _on_boss_timer_changed(seconds_left: float, _duration: float) -> void:
	_timer_label.text = _format_time(seconds_left)


func _format_time(seconds: float) -> String:
	var total_seconds := maxi(int(ceilf(seconds)), 0)
	return "%02d:%02d" % [total_seconds / 60, total_seconds % 60]


func _add_button(label: String, node_name: String, callback: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = label
	button.custom_minimum_size = Vector2(400.0, 64.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.flat = true
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_override("font", MENU_FONT)
	button.add_theme_font_size_override("font_size", BUTTON_FONT_SIZE)
	button.add_theme_color_override("font_color", Color(0.78, 0.82, 0.88, 1.0))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_focus_color", Color.WHITE)
	var empty_style := StyleBoxEmpty.new()
	button.add_theme_stylebox_override("normal", empty_style)
	button.add_theme_stylebox_override("hover", empty_style)
	button.add_theme_stylebox_override("pressed", empty_style)
	button.add_theme_stylebox_override("focus", empty_style)
	button.pressed.connect(callback)
	button.mouse_entered.connect(_select_button.bind(button))
	button.focus_entered.connect(_select_button.bind(button))
 
	var text_width := MENU_FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, BUTTON_FONT_SIZE).x
	var underline := ColorRect.new()
	underline.name = "SelectionUnderline"
	underline.color = Color.WHITE
	underline.anchor_left = 0.5
	underline.anchor_right = 0.5
	underline.anchor_top = 1.0
	underline.anchor_bottom = 1.0
	underline.offset_left = -text_width * 0.5
	underline.offset_right = text_width * 0.5
	underline.offset_top = -4.0
	underline.offset_bottom = 0.0
	underline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	underline.hide()
	button.add_child(underline)
	_buttons.append(button)
	_underlines[button] = underline
	_content.add_child(button)
	return button


func _select_button(selected: Button) -> void:
	for button in _buttons:
		var underline: ColorRect = _underlines[button]
		underline.visible = button == selected
