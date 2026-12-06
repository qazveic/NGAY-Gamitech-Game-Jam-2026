extends Node2D

const PARTICLE_TEXTURES: Array[Texture2D] = [
	preload("res://assets/bg_particle0.png"),
	preload("res://assets/bg_particle1.png"),
	preload("res://assets/bg_particle2.png"),
	preload("res://assets/bg_particle3.png"),
	preload("res://assets/bg_particle4.png")
]

@export_range(5, 100) var particle_count: int = 36
@export var field_size: Vector2 = Vector2(3200.0, 3200.0)
@export var field_center: Vector2 = Vector2.ZERO
@export var viewport_sized: bool = false

var _rng := RandomNumberGenerator.new()
var _particles: Array[Sprite2D] = []
var _drift_velocities: Array[Vector2] = []
var _angular_speeds: Array[float] = []


func _ready() -> void:
	_rng.randomize()
	if viewport_sized:
		_update_viewport_bounds()
		get_viewport().size_changed.connect(_update_viewport_bounds)
	call_deferred("_create_particles")


func _process(delta: float) -> void:
	var bounds := Rect2(field_center - field_size * 0.5, field_size)
	for index in range(_particles.size()):
		var particle := _particles[index]
		var half_size := Vector2(particle.texture.get_size()) * particle.scale * 0.5
		var next_position := particle.position + _drift_velocities[index] * delta
		var left_edge := bounds.position.x + half_size.x
		var right_edge := bounds.end.x - half_size.x
		var top_edge := bounds.position.y + half_size.y
		var bottom_edge := bounds.end.y - half_size.y
		if next_position.x < left_edge or next_position.x > right_edge:
			_drift_velocities[index].x *= -1.0
			next_position.x = clampf(next_position.x, left_edge, maxf(right_edge, left_edge))
		if next_position.y < top_edge or next_position.y > bottom_edge:
			_drift_velocities[index].y *= -1.0
			next_position.y = clampf(next_position.y, top_edge, maxf(bottom_edge, top_edge))
		particle.position = next_position
		particle.rotation += _angular_speeds[index] * delta


func _create_particles() -> void:
	if not _particles.is_empty():
		return
	var shuffled_textures := PARTICLE_TEXTURES.duplicate()
	shuffled_textures.shuffle()
	for index in range(particle_count):
		var particle := Sprite2D.new()
		particle.texture = shuffled_textures[index % shuffled_textures.size()]
		particle.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		particle.scale = Vector2.ONE * _rng.randf_range(0.75, 1.4)
		particle.rotation = _rng.randf_range(0.0, TAU)
		particle.modulate = Color(1.0, 1.0, 1.0, _rng.randf_range(0.20, 0.4))
		_particles.append(particle)
		_drift_velocities.append(Vector2.from_angle(_rng.randf_range(0.0, TAU)) * _rng.randf_range(4.0, 10.0))
		_angular_speeds.append(_rng.randf_range(-0.18, 0.18))
		add_child(particle)
	_reposition_particles()


func _reposition_particles() -> void:
	var bounds := Rect2(field_center - field_size * 0.5, field_size)
	for particle in _particles:
		var half_size := Vector2(particle.texture.get_size()) * particle.scale * 0.5
		particle.position = Vector2(
			_rng.randf_range(bounds.position.x + half_size.x, maxf(bounds.end.x - half_size.x, bounds.position.x + half_size.x)),
			_rng.randf_range(bounds.position.y + half_size.y, maxf(bounds.end.y - half_size.y, bounds.position.y + half_size.y))
		)


func _update_viewport_bounds() -> void:
	field_size = get_viewport_rect().size
	field_center = field_size * 0.5
	_reposition_particles()
