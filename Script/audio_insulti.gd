
extends AudioStreamPlayer

@onready var sprite: AnimatedSprite2D = get_parent()

var azione_attiva: bool = false


func _process(_delta: float) -> void:

	var attiva = sprite.is_visible_in_tree() and sprite.is_playing()

	if attiva and not azione_attiva:
		pitch_scale = randf_range(0.9, 1.1)
		play()

	elif not attiva and azione_attiva:
		stop()

	azione_attiva = attiva
