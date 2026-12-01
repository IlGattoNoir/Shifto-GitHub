extends Node

@export var attesa_min: float = 35.0
@export var attesa_max: float = 100.0

@export var passaggio_min: float = 5.0
@export var passaggio_max: float = 10.0

@export var durata_interferenza: float = 0.5

@onready var mescola: Node = $"../Mescola_Monitor"
@onready var evasione: Node = $"../Evasione_A"

@onready var prigioniero: CharacterBody2D = $"../Monitor/Interno_Celle/Pri_B"
@onready var camminata: AnimatedSprite2D = prigioniero.get_node("Prigionierio_A")
@onready var pipi: AnimatedSprite2D = $"../Monitor/Interno_Celle/Pipi_B"
@onready var letto: AnimatedSprite2D = $"../Monitor/Interno_Celle/PrigB_Letto"
@onready var scrive: AnimatedSprite2D = prigioniero.get_node("B_Scrive")

@onready var collisione: CollisionShape2D = prigioniero.get_node("CollisionShape2D")
@onready var guardia: AnimatedSprite2D = $"../Monitor/Entrate_Progione/Guardia"

const PERCORSI = [[4, 1, 8, 2], [4, 1, 10, 9]]
var ultimo_percorso: int = -1

const STATI_FAVOREVOLI = [1, 3, 8, 13]

const ZONE = [["CELLA_B", "ANGOLO", "SCATOLE", "CONDOTTO"], ["CELLA_B", "ANGOLO", "ARMADIETTI", "CORRIDOIO"]]

const EVENTI = [["CELL VACATED", "CORNER", "STORAGE ROOM - VENT ENTRY", "VENTILATION"], ["CELL VACATED", "CORNER", "LOCKERS", "CORRIDOR"]]

var originali: Dictionary = {}
var materiali: Dictionary = {}

var attivo: bool = false
var preparando: bool = false
var attesa: float = 0.0
var seriale: int = 0
var k_premuto: bool = false

var blocco_a: bool = false
var processo_a_precedente: bool = true

var shader_interferenza: Shader


func _ready() -> void:
	attesa = randf_range(attesa_min, attesa_max)

	shader_interferenza = Shader.new()

	shader_interferenza.code = """
shader_type canvas_item;

void fragment() {
	float riga = floor(UV.y * 85.0);

	float rumore = fract(
		sin(riga * 78.233 + floor(TIME * 28.0))
		* 43758.5453
	);

	vec3 disturbo = vec3(rumore);

	COLOR.rgb = mix(
		COLOR.rgb,
		disturbo,
		0.65
	);
}
"""



func _process(delta: float) -> void:
	if attivo or preparando:
		return

	if bool(evasione.get("evasione_in_corso")):
		return

	if bool(evasione.get("evaso")):
		return

	attesa -= delta

	if attesa <= 0.0:
		var stato: int = int(prigioniero.get("stato"))

		if stato in STATI_FAVOREVOLI:
			avvia_fuga()


func blocca_evasione_a() -> void:
	if blocco_a:
		return

	processo_a_precedente = evasione.is_processing()

	evasione.set_process(false)

	blocco_a = true



func sblocca_evasione_a() -> void:
	if not blocco_a:
		return

	evasione.set_process(processo_a_precedente)

	blocco_a = false



func annulla_preparazione() -> void:
	preparando = false
	attesa = 5.0

	sblocca_evasione_a()


func avvia_fuga() -> void:
	if attivo or preparando:
		return

	if bool(evasione.get("evasione_in_corso")):
		return

	if bool(evasione.get("evaso")):
		return

	preparando = true

	# Impedisce ad A di iniziare durante la cattura
	# del primo fotogramma.
	blocca_evasione_a()

	if not mescola.get("attivo"):
		if not mescola.call("_prepara"):
			annulla_preparazione()
			return

	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw

	if get_tree().paused:
		annulla_preparazione()
		return

	if bool(evasione.get("evasione_in_corso")):
		annulla_preparazione()
		return

	if int(prigioniero.get("stato")) not in STATI_FAVOREVOLI:
		annulla_preparazione()
		return

	if not congela_monitor(4):
		annulla_preparazione()
		return

	seriale += 1
	var id_fuga: int = seriale

	attivo = true
	preparando = false

	# Invalida eventuali vecchie sequenze di A.
	evasione.set(
		"generazione",
		int(evasione.get("generazione")) + 1
	)

	evasione.set("evasione_in_corso", true)
	evasione.set("catturato", false)
	evasione.set("evaso", false)
	evasione.set("zona_fuga", "CELLA_B")

	var registro: Array = evasione.get("registro_eventi")
	registro.clear()

	evasione.call("registra_evento", "CELL VACATED")
	evasione.call("registra_evento", "CAMERA SABOTAGE")

	var percorso_id: int = randi_range(0, 1) if ultimo_percorso < 0 else 1 - ultimo_percorso
	ultimo_percorso = percorso_id
	var percorso_b: Array = PERCORSI[percorso_id]
	nascondi_b()


	await interferenza(4, id_fuga)

	for i in range(1, percorso_b.size()):
		await get_tree().create_timer(
			randf_range(passaggio_min, passaggio_max),
			false
		).timeout

		if not fuga_valida(id_fuga):
			return

		await RenderingServer.frame_post_draw

		if not fuga_valida(id_fuga):
			return

		if not congela_monitor(percorso_b[i]):
			push_warning("B: cattura monitor fallita")
			ripristina_b()
			return

		evasione.set("zona_fuga", ZONE[percorso_id][i])
		evasione.call("registra_evento", EVENTI[percorso_id][i])


		await interferenza(percorso_b[i], id_fuga)

		if not fuga_valida(id_fuga):
			return

	# Ultimo tratto verso EXIT.
	await get_tree().create_timer(
		randf_range(passaggio_min, passaggio_max),
		false
	).timeout

	if not fuga_valida(id_fuga):
		return

	await fuga_completata(id_fuga)


func fuga_completata(id_fuga: int) -> void:
	if not fuga_valida(id_fuga):
		return

	evasione.call("registra_evento", "EXIT")

	# Raggiunta EXIT, B non puo' piu' essere catturato.
	evasione.set("evaso", true)
	evasione.set("zona_fuga", "EVASO")

	evasione.call("registra_evento", "ESCAPED")


	# Tutte le telecamere tornano normali,
	# tranne la fotografia nella cella B.
	for indice in originali.keys():
		if indice != 4:
			ripristina_vista(int(indice))

	# Ultima interferenza nella cella B.
	await interferenza(4, id_fuga)

	# Rimuove la fotografia.
	# Il vero B e' ancora nascosto, quindi la cella
	# risultera' vuota.
	ripristina_vista(4)

	await RenderingServer.frame_post_draw


	evasione.emit_signal("evasione_riuscita", "B")


func fuga_valida(id_fuga: int) -> bool:
	return (
		attivo
		and seriale == id_fuga
		and bool(evasione.get("evasione_in_corso"))
		and not bool(evasione.get("catturato"))
		and not bool(evasione.get("evaso"))
	)


func congela_monitor(indice: int) -> bool:
	var viste: Array = mescola.get("viste")

	if indice >= viste.size():
		return false

	if originali.has(indice):
		return true

	var vista := viste[indice] as Sprite2D

	if vista == null or vista.texture == null:
		return false

	var immagine: Image = vista.texture.get_image()

	if immagine == null or immagine.is_empty():
		return false

	originali[indice] = vista.texture

	vista.texture = ImageTexture.create_from_image(
		immagine
	)

	return true


func interferenza(indice: int, id_fuga: int) -> void:
	var viste: Array = mescola.get("viste")

	if indice >= viste.size():
		return

	var vista := viste[indice] as Sprite2D

	materiali[indice] = vista.material

	var materiale := ShaderMaterial.new()
	materiale.shader = shader_interferenza

	vista.material = materiale

	await get_tree().create_timer(
		durata_interferenza, false
	).timeout

	if seriale != id_fuga:
		return

	if materiali.has(indice):
		vista.material = materiali[indice]
		materiali.erase(indice)


func nascondi_b() -> void:
	get_node("../Monitor/Interno_Celle/piedi_B").hide()
	prigioniero.set_physics_process(false)
	prigioniero.set_process(false)

	prigioniero.velocity = Vector2.ZERO

	prigioniero.hide()
	camminata.stop()
	evasione.call("ferma_sprite_audio", prigioniero)

	pipi.stop()
	pipi.hide()

	letto.stop()
	letto.hide()

	scrive.stop()
	scrive.hide()

	collisione.set_deferred("disabled", true)


func cattura_b(zona: String) -> bool:
	if not fuga_valida(seriale):
		return false

	if zona != "AUTO":
		if zona != str(evasione.get("zona_fuga")):
			return false

	seriale += 1

	evasione.set("catturato", true)
	evasione.set("zona_fuga", "CATTURATO")

	evasione.call("registra_evento", "CAPTURED")


	return true


func ripristina_vista(indice: int) -> void:
	var viste: Array = mescola.get("viste")

	if indice >= viste.size():
		return

	if originali.has(indice):
		viste[indice].texture = originali[indice]
		originali.erase(indice)

	if materiali.has(indice):
		viste[indice].material = materiali[indice]
		materiali.erase(indice)


func ripristina_monitor() -> void:
	for indice in originali.keys():
		ripristina_vista(int(indice))

	for indice in materiali.keys():
		ripristina_vista(int(indice))

	originali.clear()
	materiali.clear()



func ripristina_b() -> void:
	if not attivo:
		return

	seriale += 1

	ripristina_monitor()

	prigioniero.position = prigioniero.get("posizione_iniziale")
	prigioniero.velocity = Vector2.ZERO

	prigioniero.show()
	camminata.show()
	camminata.rotation = 0.0

	prigioniero.call("fermati", 2.0)

	collisione.set_deferred("disabled", false)

	prigioniero.set_process(true)
	prigioniero.set_physics_process(true)

	if bool(evasione.get("catturato")):
		guardia.show()
		guardia.set_process(true)

	evasione.set("evasione_in_corso", false)
	evasione.set("evaso", false)
	evasione.set("catturato", false)
	evasione.set("zona_fuga", "")

	evasione.set("trascorso", 0.0)
	evasione.set("accumulo", 0.0)
	evasione.set("intenzione", randf_range(10.0, 20.0))
	evasione.set("offende_prima", false)

	evasione.set(
		"limite_attesa",
		randf_range(
			float(evasione.get("attesa_min")),
			float(evasione.get("attesa_max"))
		)
	)

	attivo = false
	preparando = false

	attesa = randf_range(attesa_min, attesa_max)

	sblocca_evasione_a()

