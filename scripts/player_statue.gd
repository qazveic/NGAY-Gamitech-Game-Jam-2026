extends StaticBody2D
## Plays the statue appearance once, then leaves the static death sprite.

@onready var _death_animation: AnimatedSprite2D = $AnimatedSprite2D
@onready var _static_sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	add_to_group(&"statue")
	_static_sprite.hide()
	_death_animation.sprite_frames.set_animation_loop(&"default", false)
	_death_animation.animation = &"default"
	_death_animation.frame = 0
	_death_animation.animation_finished.connect(_on_death_animation_finished)
	_death_animation.play()


func _on_death_animation_finished() -> void:
	_death_animation.hide()
	_static_sprite.show()
