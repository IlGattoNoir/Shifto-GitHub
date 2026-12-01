extends Node

# C usa i punti ciechi: scatole -> panca degli armadietti -> corridoio -> EXIT.
@export var passaggio_min: float = 5.0
@export var passaggio_max: float = 9.0
@export var durata_testa: float = 1.4

const PERCORSO = ["Scatole", "Armadietti", "Corridoio"]
const ZONE = ["SCATOLE", "ARMADIETTI", "CORRIDOIO"]
const EVENTI = ["STORAGE ROOM - VENT ENTRY", "LOCKERS", "CORRIDOR"]
@onready var evasione: Node = $"../Evasione_A"
@onready var b: Node = $"../Sabotaggio_B"
@onready var monitor: Node = $"../Monitor"
@onready var prigioniero: CharacterBody2D = $"../Monitor/Interno_Celle/Pri_C"
@onready var camminata: AnimatedSprite2D = prigioniero.get_node("Prigionierio_A")
@onready var pipi: AnimatedSprite2D = $"../Monitor/Interno_Celle/Pipi_C"
@onready var letto: AnimatedSprite2D = $"../Monitor/Interno_Celle/PrigC_Letto"
@onready var sospettoso: AnimatedSprite2D = prigioniero.get_node("C_Sospettoso")
@onready var collisione: CollisionShape2D = prigioniero.get_node("CollisionShape2D")
@onready var guardia: AnimatedSprite2D = $"../Monitor/Entrate_Progione/Guardia"

var attivo: bool = false
var seriale: int = 0
var teste: Dictionary = {}
var animazioni_teste: Dictionary = {}

func _ready() -> void:
	for nome in ["Scatole", "Armadietti", "Corridoio", "Uscita"]:
		var testa := monitor.get_node_or_null(NodePath(nome + "/Testa_C")) as AnimatedSprite2D
		if testa == null or testa.sprite_frames == null:
			push_warning("C: Testa_C non configurata in " + nome)
			continue
		if not testa.sprite_frames.has_animation(testa.animation):
			push_warning("C: animazione mancante in " + nome)
			continue
		testa.stop()
		testa.hide()
		teste[nome] = testa
		animazioni_teste[nome] = testa.animation

func mostra_testa(nome: String) -> void:
	if not teste.has(nome):
		return
	var testa: AnimatedSprite2D = teste[nome]
	var originale := testa.get_parent() as CanvasItem
	testa.visibility_layer = originale.visibility_layer
	testa.stop()
	testa.set_frame_and_progress(0, 0.0)
	testa.show()
	testa.play(animazioni_teste[nome])

func nascondi_teste() -> void:
	for valore in teste.values():
		var testa := valore as AnimatedSprite2D
		testa.stop()
		testa.hide()

func avvia_fuga() -> void:
	if attivo or bool(evasione.get("evasione_in_corso")) or bool(evasione.get("evaso")):
		return
	if bool(b.get("preparando")) or bool(b.get("attivo")):
		return
	# Non parte durante pipi' o transizioni del letto.
	if int(prigioniero.get("stato")) not in [0, 1, 2, 3, 13]:
		return
	seriale += 1
	var id_fuga: int = seriale
	attivo = true
	nascondi_teste()
	evasione.set("generazione", int(evasione.get("generazione")) + 1)
	evasione.set("evasione_in_corso", true)
	evasione.set("catturato", false)
	evasione.set("evaso", false)
	evasione.set("zona_fuga", "CELLA_C")
	var registro: Array = evasione.get("registro_eventi")
	registro.clear()
	evasione.call("registra_evento", "CELL VACATED")
	evasione.call("registra_evento", "STEALTH ESCAPE")
	get_node("../Monitor/Interno_Celle/piedi_C").hide()
	prigioniero.set_physics_process(false)
	prigioniero.set_process(false)
	prigioniero.velocity = Vector2.ZERO
	prigioniero.hide()
	evasione.call("ferma_sprite_audio", prigioniero)
	for sprite in [pipi, letto, sospettoso]:
		sprite.stop()
		sprite.hide()
	collisione.set_deferred("disabled", true)
	for i in range(PERCORSO.size()):
		await get_tree().create_timer(randf_range(passaggio_min, passaggio_max), false).timeout
		if not fuga_valida(id_fuga):
			return
		evasione.set("zona_fuga", ZONE[i])
		evasione.call("registra_evento", EVENTI[i])
		mostra_testa(PERCORSO[i])
		await get_tree().create_timer(durata_testa, false).timeout
		if not fuga_valida(id_fuga):
			return
		nascondi_teste()
	await get_tree().create_timer(randf_range(passaggio_min, passaggio_max), false).timeout
	if not fuga_valida(id_fuga):
		return
	# EXIT = fuga riuscita, non piu' arrestabile.
	evasione.call("registra_evento", "EXIT")
	evasione.call("registra_evento", "ESCAPED")
	evasione.set("evaso", true)
	evasione.set("zona_fuga", "EVASO")
	mostra_testa("Uscita")
	await get_tree().create_timer(durata_testa, false).timeout
	nascondi_teste()
	evasione.emit_signal("evasione_riuscita", "C")

func fuga_valida(id_fuga: int) -> bool:
	return attivo and seriale == id_fuga and bool(evasione.get("evasione_in_corso")) and not bool(evasione.get("catturato")) and not bool(evasione.get("evaso"))

func cattura_c(zona: String) -> bool:
	if not fuga_valida(seriale):
		return false
	if zona != "AUTO" and zona != str(evasione.get("zona_fuga")):
		return false
	seriale += 1
	nascondi_teste()
	evasione.set("catturato", true)
	evasione.set("zona_fuga", "CATTURATO")
	evasione.call("registra_evento", "CAPTURED")
	return true

func ripristina_c() -> void:
	if not attivo or not bool(evasione.get("catturato")):
		return
	seriale += 1
	nascondi_teste()
	prigioniero.position = prigioniero.get("posizione_iniziale")
	prigioniero.velocity = Vector2.ZERO
	prigioniero.show()
	camminata.show()
	camminata.rotation = 0.0
	prigioniero.call("fermati", 2.0)
	collisione.set_deferred("disabled", false)
	prigioniero.set_process(true)
	prigioniero.set_physics_process(true)
	guardia.show()
	guardia.set_process(true)
	evasione.set("evasione_in_corso", false)
	evasione.set("evaso", false)
	evasione.set("catturato", false)
	evasione.set("zona_fuga", "")
	attivo = false

func consolida_evasione() -> void:
	seriale += 1
	nascondi_teste()
	attivo = false
	# C resta nascosto e senza collisioni fino a una nuova partita.
