extends Node

# La simulazione resta nel World2D originale. Piccole viewport
# catturano soltanto i monitor; undici ritagli visivi vengono riposizionati.
# Non sposta corpi, celle, marker, percorsi o animazioni originali.
@export var abilitato: bool = true

const LIVELLI_MONITOR: int = 1022 # layer visivi 2-10, riservati alle catture
const LIVELLO_VISTA: int = 1

# Ritagli in coordinate originali di Main, ricavati dagli atlas reali.
# 0 triangolo, 1 angolo, 2 condotto, 3/4/5 celle, 6 esterno,
# 7 uscita, 8 scatole, 9 corridoio, 10 armadietti. Include un margine trasparente di 2 px.
const RETTANGOLI = [
	Rect2(554, 152, 196, 196),
	Rect2(112, 187, 69, 231),
	Rect2(236, 359, 200, 72),
	Rect2(915, 24, 81, 211),
	Rect2(1029, 24, 81, 211),
	Rect2(1139, 24, 81, 211),
	Rect2(362, 71, 174, 177),
	Rect2(160, 2, 185, 177),
	Rect2(230, 191, 141, 140),
	Rect2(635, 0, 260, 202),
	Rect2(781, 244, 216, 216),
]
# Le sagome originali sono trasparenti, ma due rettangoli di ingombro
# si sfiorano. Restringi solo lo spazio di destinazione dell'esterno.
const POSTI = [
	Rect2(554, 152, 196, 196), Rect2(112, 187, 69, 231),
	Rect2(236, 359, 200, 72), Rect2(915, 24, 81, 211),
	Rect2(1029, 24, 81, 211), Rect2(1139, 24, 81, 211),
	Rect2(372, 71, 164, 177), Rect2(168, 2, 177, 177),
	Rect2(230, 191, 141, 140),
	Rect2(635, 0, 260, 202),
	Rect2(781, 244, 216, 216),
]
const NOMI = [
	"Entrate_Progione", "Angolo", "Condotto", "Interno_Celle",
	"Interno_Celle", "Interno_Celle", "Esterno", "Uscita", "Scatole", "Corridoio", "Armadietti"
]

@onready var main: Node2D = get_parent() as Node2D
@onready var monitor: Node = main.get_node("Monitor")
@onready var camera: Camera2D = main.get_node("ZoomCamera") as Camera2D
@onready var evasione_a: Node = main.get_node_or_null("Evasione_A")

var catture: Dictionary = {}
var zone_cattura: Dictionary = {}
var viste: Array[Sprite2D] = []
var destinazioni: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
var maschera_originale: int = 0
var livello_main_originale: int = 0
var attivo: bool = false


func _ready() -> void:
	maschera_originale = get_viewport().canvas_cull_mask
	livello_main_originale = main.visibility_layer


func _imposta_livello(nodo: Node, livello: int) -> void:
	if nodo is CanvasItem:
		(nodo as CanvasItem).visibility_layer = livello
	for figlio in nodo.get_children():
		_imposta_livello(figlio, livello)


func _prepara() -> bool:
	if attivo:
		return true
	# Controlla prima tutti i riferimenti; in caso di errore non cambia nulla.
	for nome in NOMI:
		var originale: Node = monitor.get_node_or_null(NodePath(nome))
		if originale == null or not (originale.get_node_or_null("ZoomClick") is Area2D):
			push_warning("SHIFTO: monitor non trovato: " + nome)
			return false
	if not camera.has_method("_clic_monitor"):
		push_warning("SHIFTO: ZoomCamera non compatibile")
		return false

	# Una cattura per ciascun nodo monitor (nove in totale). I tre
	# schermi delle celle condividono la stessa cattura. Cosi' un monitor
	# non cattura per errore la cornice di un altro, anche se vicinissima.
	main.visibility_layer = livello_main_originale | LIVELLI_MONITOR
	var indice_livello: int = 1
	for i in range(NOMI.size()):
		var nome: String = NOMI[i]
		if catture.has(nome):
			continue
		var zona: Rect2 = RETTANGOLI[i]
		if nome == "Interno_Celle":
			zona = zona.merge(RETTANGOLI[4]).merge(RETTANGOLI[5])
		var livello: int = 1 << indice_livello
		indice_livello += 1
		var originale: Node = monitor.get_node(NodePath(nome))
		_imposta_livello(originale, livello)
		var clic: Area2D = originale.get_node("ZoomClick") as Area2D
		clic.input_pickable = false

		var cattura := SubViewport.new()
		cattura.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		cattura.name = "Cattura_" + nome
		cattura.size = Vector2i(zona.size)
		cattura.transparent_bg = true
		cattura.disable_3d = true
		cattura.gui_disable_input = true
		cattura.physics_object_picking = false
		cattura.world_2d = get_viewport().find_world_2d()
		cattura.canvas_cull_mask = livello
		cattura.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(cattura)
		cattura.canvas_transform = Transform2D(0.0, -zona.position)
		catture[nome] = cattura
		zone_cattura[nome] = zona

	for i in range(RETTANGOLI.size()):
		var r: Rect2 = RETTANGOLI[i]
		var vista := Sprite2D.new()
		vista.name = "Vista_Monitor_%d" % (i + 1)
		vista.visibility_layer = LIVELLO_VISTA
		vista.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var cattura: SubViewport = catture[NOMI[i]]
		var zona: Rect2 = zone_cattura[NOMI[i]]
		vista.texture = cattura.get_texture()
		vista.region_enabled = true
		vista.region_rect = Rect2(r.position - zona.position, r.size)
		vista.region_filter_clip_enabled = true
		vista.position = r.get_center()
		monitor.add_child(vista)
		viste.append(vista)

		# Nuova zona mouse, NON una collisione dei personaggi.
		var area := Area2D.new()
		area.name = "ZoomClick"
		area.collision_layer = 1 << 19
		area.collision_mask = 0
		area.monitoring = false
		area.monitorable = false
		area.input_pickable = true
		vista.add_child(area)
		var collisione := CollisionShape2D.new()
		var forma := RectangleShape2D.new()
		forma.size = r.size
		collisione.shape = forma
		area.add_child(collisione)
		# Stessa funzione di zoom originale. Il bersaglio e' la copia visiva.
		area.input_event.connect(Callable(camera, "_clic_monitor").bind(area))

		if evasione_a != null:
			if NOMI[i] == "Interno_Celle":
				area.input_event.connect(Callable(evasione_a, "_on_celle_input_event"))
			elif NOMI[i] == "Angolo":
				area.input_event.connect(Callable(evasione_a, "_on_angolo_input_event"))

	get_viewport().canvas_cull_mask = maschera_originale & ~LIVELLI_MONITOR
	attivo = true
	return true


func _mescola_gruppo(gruppo: Array[int]) -> void:
	# Mescola le destinazioni precedenti, garantendo che nessuno dei
	# quattro schermi resti nella posizione occupata prima del collasso.
	var prima: Array[int] = []
	for i in gruppo:
		prima.append(destinazioni[i])
	var nuova: Array[int] = prima.duplicate()
	for _tentativo in range(24):
		nuova.shuffle()
		var valida := true
		for k in range(prima.size()):
			if nuova[k] == prima[k]:
				valida = false
				break
		if valida:
			for k in range(gruppo.size()):
				destinazioni[gruppo[k]] = nuova[k]
			return
	# Fallback deterministico: rotazione delle destinazioni.
	for k in range(gruppo.size()):
		destinazioni[gruppo[k]] = prima[(k + 1) % prima.size()]


func mescola() -> void:
	if not abilitato:
		return
	if not attivo and not _prepara():
		return

	# Le forme sono volutamente diverse: raggruppa verticali e quasi quadrati
	# per non far sovrapporre gli schermi e non renderli illeggibili.
	var verticali: Array[int] = [1, 3, 4, 5]
	var quadrati: Array[int] = [0, 6, 7, 8, 9, 10]
	_mescola_gruppo(verticali)
	_mescola_gruppo(quadrati)

	var candidati: Array[int] = [0, 1, 3, 4, 5, 6, 7, 8, 9, 10]
	candidati.shuffle()
	for i in range(viste.size()):
		var sorgente: Rect2 = RETTANGOLI[i]
		var posto: Rect2 = POSTI[destinazioni[i]]
		var fattore: float = minf(posto.size.x / sorgente.size.x, posto.size.y / sorgente.size.y)
		var vista: Sprite2D = viste[i]
		vista.position = posto.get_center()
		# Non scala i corpi originali. La zona click segue la copia visiva.
		vista.scale = Vector2.ONE * fattore
		vista.rotation_degrees = 180.0 if i == 2 or i == candidati[0] or i == candidati[1] else 0.0

	# In caso di nuovo collasso da uno zoom, torna alla panoramica.
	camera.call("torna_normale")


func _exit_tree() -> void:
	if attivo and is_instance_valid(get_viewport()):
		get_viewport().canvas_cull_mask = maschera_originale
