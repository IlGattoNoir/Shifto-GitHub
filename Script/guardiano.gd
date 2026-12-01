
extends AnimatedSprite2D

# SHIFTO - GUARDIANO ALIENO
# Attesa casuale + interazioni Radio e Sveglia

@export var pausa_min: float = 12.0
@export var pausa_max: float = 30.0

var occupato: bool = false
var timer: Timer


func _ready() -> void:
	# Le animazioni non devono ripetersi all'infinito
	sprite_frames.set_animation_loop("attesa", false)
	sprite_frames.set_animation_loop("radio", false)
	sprite_frames.set_animation_loop("sveglia", false)

	animation_finished.connect(fine_animazione)

	# Timer delle azioni casuali
	timer = Timer.new()
	timer.one_shot = true
	add_child(timer)
	timer.timeout.connect(avvia_attesa)

	torna_fermo()


func torna_fermo() -> void:
	occupato = false

	# Primo frame: guardiano seduto e fermo
	animation = "attesa"
	stop()
	set_frame_and_progress(0, 0.0)

	# Aspetta un tempo casuale
	timer.start(randf_range(pausa_min, pausa_max))


func avvia_attesa() -> void:
	if occupato:
		return

	occupato = true
	play("attesa")


func premi_radio() -> void:
	if occupato and animation != "attesa":
		return

	occupato = true
	timer.stop()

	play("radio")


func premi_sveglia() -> void:
	if occupato and animation != "attesa":
		return

	occupato = true
	timer.stop()

	play("sveglia")


func fine_animazione() -> void:
	if animation == "attesa":
		torna_fermo()

	elif animation == "radio":
		torna_fermo()

	elif animation == "sveglia":
		torna_fermo()


# CLICK SULLA RADIO
func _on_radio_input_event(
	_viewport: Node,
	event: InputEvent,
	_shape_idx: int
) -> void:
	if event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT] and event.pressed:
			premi_radio()


# CLICK SULLA SVEGLIA
func _on_sveglia_input_event(
	_viewport: Node,
	event: InputEvent,
	_shape_idx: int
) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			premi_sveglia()
