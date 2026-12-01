extends AudioStreamPlayer

@onready var sprite: AnimatedSprite2D = get_parent()


func _process(_delta: float) -> void:

	if sprite.is_visible_in_tree() and sprite.is_playing():
		if not playing:
			play()
	else:
		if playing:
			stop()
