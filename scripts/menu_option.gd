extends Control

signal activated

@export var label_text: String = "START"
@export var accent_color: Color = Color(0.93, 0.96, 1.0, 1.0)

const PIXEL_SIZE: float = 4.0
const RING_PATTERN: Array[String] = [
	"0011111100",
	"0110000110",
	"1100000011",
	"1000000001",
	"1000000001",
	"1000000001",
	"1000000001",
	"1100000011",
	"0110000110",
	"0011111100"
]

var _label: Label
var _hovered: bool = false
var _pressed: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	_label = Label.new()
	_label.text = label_text
	_label.position = Vector2(55.0, 0.0)
	_label.size = size - Vector2(55.0, 0.0)
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_override("font", preload("res://assets/fonts/monogram-extended.ttf"))
	_label.add_theme_font_size_override("font_size", 72)
	_label.add_theme_color_override("font_color", accent_color)
	_label.pivot_offset = Vector2(0.0, size.y * 0.5)
	add_child(_label)
	resized.connect(_update_label_layout)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)


func _draw() -> void:
	var pixel_origin := Vector2(13.0, size.y * 0.5) - Vector2(PIXEL_SIZE * 4.5, PIXEL_SIZE * 5.0)
	for row in range(RING_PATTERN.size()):
		for column in range(RING_PATTERN[row].length()):
			if RING_PATTERN[row][column] == "1":
				draw_rect(Rect2(pixel_origin + Vector2(column, row) * PIXEL_SIZE, Vector2(PIXEL_SIZE, PIXEL_SIZE)), accent_color)
	if _hovered:
		var dot_pattern: Array[String] = ["01110", "11111", "11111", "11111", "01110"]
		var dot_pixel_size := 4.0
		var dot_origin := Vector2(10.0, size.y * 0.5-5) - Vector2(5.0, 5.0)
		for row in range(dot_pattern.size()):
			for column in range(dot_pattern[row].length()):
				if dot_pattern[row][column] == "1":
					draw_rect(Rect2(dot_origin + Vector2(column, row) * dot_pixel_size, Vector2(dot_pixel_size, dot_pixel_size)), accent_color)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		_pressed = event.pressed
		_update_label_scale()
		if not event.pressed and _hovered:
			activated.emit()
	elif event is InputEventKey and event.pressed and (event.keycode == KEY_ENTER or event.keycode == KEY_SPACE):
		accept_event()
		activated.emit()


func _on_mouse_entered() -> void:
	_hovered = true
	_update_label_scale()
	queue_redraw()


func _on_mouse_exited() -> void:
	_hovered = false
	_pressed = false
	_update_label_scale()
	queue_redraw()


func _update_label_scale() -> void:
	if _label == null:
		return
	if _pressed:
		_label.scale = Vector2(0.94, 0.94)
	elif _hovered:
		_label.scale = Vector2(1.08, 1.08)
	else:
		_label.scale = Vector2.ONE


func _update_label_layout() -> void:
	if _label != null:
		_label.size = size - Vector2(55.0, 0.0)
		_label.pivot_offset = Vector2(0.0, size.y * 0.5)
