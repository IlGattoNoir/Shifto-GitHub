
extends AnimatedSprite2D

@onready var audio_schiaffo: AudioStreamPlayer = $Audio_Schiaffo

@export var frame_impatto: int = 4


func _ready() -> void:
	frame_changed.connect(rumore_schiaffo)


func rumore_schiaffo() -> void:
	if is_playing() and frame == frame_impatto:
		audio_schiaffo.pitch_scale = randf_range(0.9, 1.1)
		audio_schiaffo.play()
