extends AnimatedSprite2D

signal selezione_richiesta

@export var guardiano_normale: AnimatedSprite2D
@export var guardiano_emergenza: AnimatedSprite2D
@export var indicatore_sonno: AnimatedSprite2D
@export var audio_bottone: AudioStreamPlayer

@onready var area: Area2D = $Area2D

var occupato: bool = false

func _ready() -> void:
	stop()
	animation = "premi"
	frame = 0
	guardiano_emergenza.hide()
	area.input_event.connect(click_emergenza)

func click_emergenza(_viewport, event, _shape_idx) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			attiva_emergenza()

func attiva_emergenza() -> void:
	if occupato:
		return

	if indicatore_sonno.get("svenuto"):
		return

	if indicatore_sonno.get("beve"):
		return

	if not guardiano_normale.is_visible_in_tree():
		return

	occupato = true

	guardiano_normale.hide()
	guardiano_emergenza.show()

	guardiano_emergenza.stop()
	guardiano_emergenza.frame = 0

	stop()
	frame = 0

	guardiano_emergenza.play("premi")
	play("premi")

	if audio_bottone != null:
		audio_bottone.play()

	await animation_finished

	guardiano_emergenza.hide()

	if not indicatore_sonno.get("svenuto"):
		if not indicatore_sonno.get("beve"):
			guardiano_normale.show()

	frame = 0

	
	occupato = false
	selezione_richiesta.emit()
