
extends Node

@onready var musica: AudioStreamPlayer = $Audio_Musica
@onready var interferenza: AudioStreamPlayer = $Audio_Interferenza

@export var canzoni: Array[AudioStream] = []
@export var zona_click: Node
@export var durata_interferenza: float = 2.5

var accesa: bool = false
var ultima_canzone: int = -1
var cambio: int = 0


func _ready() -> void:
	musica.finished.connect(cambia_canzone)

	if zona_click == null:
		zona_click = self

	if zona_click is CollisionObject2D:
		zona_click.input_event.connect(click_area)
	elif zona_click is Control:
		zona_click.gui_input.connect(gestisci_click)


func click_area(_viewport, event, _shape_idx) -> void:
	gestisci_click(event)


func gestisci_click(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:

		if event.button_index == MOUSE_BUTTON_LEFT:
			accesa = true
			cambia_canzone()

		elif event.button_index == MOUSE_BUTTON_RIGHT:
			spegni_radio()


func cambia_canzone() -> void:
	if not accesa or canzoni.is_empty():
		return

	cambio += 1
	var id_cambio = cambio

	musica.stop()
	interferenza.stop()
	interferenza.play()

	await get_tree().create_timer(durata_interferenza, false).timeout

	if not accesa or id_cambio != cambio:
		return

	interferenza.stop()

	var scelta = randi_range(0, canzoni.size() - 1)

	if canzoni.size() > 1:
		while scelta == ultima_canzone:
			scelta = randi_range(0, canzoni.size() - 1)

	ultima_canzone = scelta
	musica.stream = canzoni[scelta]
	musica.play()


func spegni_radio() -> void:
	accesa = false
	cambio += 1
	musica.stop()
	interferenza.stop()
