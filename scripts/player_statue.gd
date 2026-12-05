extends StaticBody2D
## Petrified grey statue left behind where the player dies.


func _ready() -> void:
	add_to_group(&"statue")
