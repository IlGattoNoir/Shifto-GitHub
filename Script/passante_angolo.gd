extends AnimatedSprite2D

signal passaggio_finito

@onready var nascosto: Marker2D = $"../PuntoNascosto"
@onready var affacciato: Marker2D = $"../PuntoAffacciato"

var verso_originale: bool
var occupato: bool = false
var generazione: int = 0
var movimento: Tween

func _ready() -> void:
	verso_originale = flip_h
	position = nascosto.position
	stop()
	hide()

func attraversa() -> void:
	if occupato:
		return
	occupato = true
	generazione += 1
	var id_passaggio: int = generazione
	position = nascosto.position
	flip_h = verso_originale
	show()
	play("default")
	movimento = create_tween()
	movimento.tween_property(self, "position", affacciato.position, 1.5)
	while id_passaggio == generazione and movimento.is_running():
		await get_tree().process_frame
	if id_passaggio != generazione:
		return
	stop()
	await get_tree().create_timer(randf_range(4.0, 7.0), false).timeout
	if id_passaggio != generazione:
		return
	flip_h = not verso_originale
	play("default")
	movimento = create_tween()
	movimento.tween_property(self, "position", nascosto.position, 1.5)
	while id_passaggio == generazione and movimento.is_running():
		await get_tree().process_frame
	if id_passaggio != generazione:
		return
	stop()
	hide()
	occupato = false
	passaggio_finito.emit()


func annulla_passaggio() -> void:
	generazione += 1
	if movimento != null and movimento.is_valid():
		movimento.kill()
	stop()
	hide()
	position = nascosto.position
	occupato = false
