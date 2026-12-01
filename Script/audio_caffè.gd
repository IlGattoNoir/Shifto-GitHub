extends AudioStreamPlayer

@export var frame_suono: int = 1

@onready var guardiano: AnimatedSprite2D = get_parent()

var riprodotto: bool = false


func _ready() -> void:
	guardiano.frame_changed.connect(controlla_frame)
	guardiano.animation_finished.connect(fine_animazione)


func controlla_frame() -> void:

	if guardiano.frame == 0:
		riprodotto = false

	if guardiano.animation != "bevi":
		return

	if not guardiano.is_visible_in_tree():
		return

	if guardiano.frame == frame_suono and not riprodotto:

		riprodotto = true
		play()


func fine_animazione() -> void:
	stop()
	riprodotto = false
