@tool
extends Node2D
## World-space arena that draws a background grid and a circular barrier.

@export var radius: float = 1600.0:
	set(value):
		radius = maxf(value, 100.0)
		queue_redraw()

@export var grid_cell_size: float = 80.0:
	set(value):
		grid_cell_size = maxf(value, 16.0)
		queue_redraw()

@export var major_grid_every: int = 4:
	set(value):
		major_grid_every = maxi(value, 1)
		queue_redraw()

@export var arena_floor_color: Color = Color(0.13, 0.16, 0.21, 1.0):
	set(value):
		arena_floor_color = value
		queue_redraw()

@export var minor_grid_color: Color = Color(0.20, 0.25, 0.33, 0.45):
	set(value):
		minor_grid_color = value
		queue_redraw()

@export var major_grid_color: Color = Color(0.28, 0.35, 0.46, 0.75):
	set(value):
		major_grid_color = value
		queue_redraw()

@export var barrier_color: Color = Color(0.95, 0.36, 0.36, 0.95):
	set(value):
		barrier_color = value
		queue_redraw()

@export var barrier_width: float = 8.0:
	set(value):
		barrier_width = maxf(value, 1.0)
		queue_redraw()


func _draw() -> void:
	draw_circle(Vector2.ZERO, radius, arena_floor_color)
	_draw_grid()
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 192, barrier_color, barrier_width, true)


func _draw_grid() -> void:
	var max_index := int(floor(radius / grid_cell_size))
	var radius_sq := radius * radius

	for i in range(-max_index, max_index + 1):
		var pos := float(i) * grid_cell_size
		var pos_sq := pos * pos
		if pos_sq >= radius_sq:
			continue

		var half_span := sqrt(radius_sq - pos_sq)
		var is_major := (i % major_grid_every) == 0
		var color := major_grid_color if is_major else minor_grid_color
		var width := 2.0 if is_major else 1.0

		draw_line(Vector2(pos, -half_span), Vector2(pos, half_span), color, width)
		draw_line(Vector2(-half_span, pos), Vector2(half_span, pos), color, width)
