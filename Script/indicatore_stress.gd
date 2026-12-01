extends AnimatedSprite2D

@export var valore_iniziale: float = 0.0
@export var recupero_radio: float = 0.30
@export var stress_base: float = 0.12
@export var stress_evasione: float = 30.0
@export var radio: Node

@onready var sonno: Node = $"../indicatore_sonno"
@onready var fatica: Node = $"../indicatore_stanchezza"
@onready var evasione: Node = $"../Evasione_A"

var stress: float = 0.0


func _ready() -> void:
	stop()
	animation = "livello"
	imposta_stress(valore_iniziale)

	evasione.connect(
		"evasione_riuscita",
		penalita_evasione
	)


func _process(delta: float) -> void:

	if bool(sonno.get("svenuto")):
		return

	var aumento: float = stress_base

	# Stress provocato dalla stanchezza.
	aumento += float(fatica.get("stanchezza")) / 100.0 * 0.12

	# Panico quando la lucidita' e' bassa.
	if float(sonno.get("livello")) < 25.0:
		aumento += 0.12

	# Recupero attraverso la radio.
	if is_instance_valid(radio):
		if bool(radio.get("accesa")):
			aumento -= recupero_radio

	aggiungi_stress(aumento * delta)


func penalita_evasione(_prigioniero: String) -> void:

	aggiungi_stress(stress_evasione)



func aggiungi_stress(quantita: float) -> void:
	imposta_stress(stress + quantita)


func imposta_stress(valore: float) -> void:
	stress = clampf(valore, 0.0, 100.0)
	aggiorna_indicatore()


func aggiorna_indicatore() -> void:

	var ultimo = sprite_frames.get_frame_count("livello") - 1

	frame = clampi(
		ultimo - int(round(stress / 100.0 * ultimo)),
		0,
		ultimo
	)
