extends AnimatedSprite2D

@export var valore_iniziale: float = 0.0
@export var velocita: float = 0.15

var stanchezza: float = 0.0


func _ready() -> void:
	stop()
	animation = "livello"
	imposta_stanchezza(valore_iniziale)


func _process(delta: float) -> void:
	imposta_stanchezza(stanchezza + velocita * delta)


func imposta_stanchezza(valore: float) -> void:
	stanchezza = clampf(valore, 0.0, 100.0)
	aggiorna_indicatore()


func aggiorna_indicatore() -> void:
	var ultimo = sprite_frames.get_frame_count("livello") - 1

	frame = clampi(
		ultimo - int(round(stanchezza / 100.0 * ultimo)),
		0,
		ultimo
	)
