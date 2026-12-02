extends Node

# Le catture usano mondi 2D indipendenti e copie soltanto grafiche.
# La simulazione e i percorsi rimangono nella scena originale.
@export var abilitato: bool = true


# Ritagli in coordinate originali di Main, ricavati dagli atlas reali.
# 0 triangolo, 1 angolo, 2 condotto, 3/4/5 celle, 6 esterno,
# 7 uscita, 8 scatole, 9 corridoio, 10 armadietti. Include un margine trasparente di 2 px.
const RETTANGOLI = [
	Rect2(512, 129, 250, 250),
	Rect2(112, 187, 69, 231),
	Rect2(236, 359, 200, 72),
	Rect2(914, 24, 81, 211),
	Rect2(1028, 24, 81, 211),
	Rect2(1138, 24, 81, 211),
	Rect2(362, 71, 174, 177),
	Rect2(168, 2, 177, 177),
	Rect2(230, 191, 141, 140),
	Rect2(659, 40, 218, 169),
	Rect2(802, 248, 212, 212),
]
# Destinazioni disgiunte anche quando le sagome vengono scambiate.
# La zona centrale termina sopra la testa del guardiano in panoramica.
const POSTI = [
	Rect2(554, 174, 196, 172),
	Rect2(112, 187, 69, 231),
	Rect2(236, 359, 200, 72),
	Rect2(915, 24, 81, 211),
	Rect2(1029, 24, 81, 211),
	Rect2(1139, 24, 81, 211),
	Rect2(372, 71, 164, 177),
	Rect2(168, 2, 177, 177),
	Rect2(230, 191, 141, 140),
	Rect2(635, 2, 260, 170),
	Rect2(802, 248, 212, 212),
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
var attivo: bool = false
var copie_grafiche: Dictionary = {}
var colori_originali: Dictionary = {}
var clic_originali: Dictionary = {}


func _ready() -> void:
	# Aggiorna le copie dopo gli script dei detenuti e dei monitor.
	process_priority = 100


func _process(_delta: float) -> void:
	if attivo:
		_sincronizza_copie()


func _crea_copia(originale: Node, genitore: Node) -> void:
	# Niente script, audio, collisioni o logica duplicata.
	var copia: CanvasItem
	if originale is AnimatedSprite2D or originale is Sprite2D:
		copia = Sprite2D.new()
	elif originale is Control:
		copia = Control.new()
		(copia as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	elif originale is CharacterBody2D or originale is Node2D:
		if originale is CollisionObject2D and not (originale is CharacterBody2D):
			return
		if originale is CollisionShape2D or originale is Marker2D:
			return
		copia = Node2D.new()
	else:
		return

	genitore.add_child(copia)
	copie_grafiche[originale] = copia
	for figlio in originale.get_children():
		_crea_copia(figlio, copia)


func _sincronizza_copie() -> void:
	for chiave in copie_grafiche:
		var originale: CanvasItem = chiave as CanvasItem
		var copia: CanvasItem = copie_grafiche[chiave] as CanvasItem
		if not is_instance_valid(originale) or not is_instance_valid(copia):
			continue

		copia.visible = originale.visible
		# L'alpha azzerato riguarda soltanto la rappresentazione originale.
		copia.modulate = colori_originali.get(originale, originale.modulate)
		copia.self_modulate = originale.self_modulate
		copia.z_index = originale.z_index
		copia.z_as_relative = originale.z_as_relative
		copia.show_behind_parent = originale.show_behind_parent
		copia.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		copia.material = originale.material
		copia.use_parent_material = originale.use_parent_material

		if originale is Node2D and copia is Node2D:
			(copia as Node2D).transform = (originale as Node2D).transform
		elif originale is Control and copia is Control:
			var controllo: Control = originale as Control
			var duplicato: Control = copia as Control
			duplicato.size = controllo.size
			duplicato.position = controllo.position
			duplicato.pivot_offset = controllo.pivot_offset
			duplicato.rotation = controllo.rotation
			duplicato.scale = controllo.scale
			duplicato.clip_contents = controllo.clip_contents

		if originale is AnimatedSprite2D:
			var animato: AnimatedSprite2D = originale as AnimatedSprite2D
			var sprite: Sprite2D = copia as Sprite2D
			var frames: SpriteFrames = animato.sprite_frames
			if frames != null and frames.has_animation(animato.animation):
				if animato.frame < frames.get_frame_count(animato.animation):
					sprite.texture = frames.get_frame_texture(animato.animation, animato.frame)
			sprite.centered = animato.centered
			sprite.offset = animato.offset
			sprite.flip_h = animato.flip_h
			sprite.flip_v = animato.flip_v
		elif originale is Sprite2D:
			var sorgente: Sprite2D = originale as Sprite2D
			var destinazione: Sprite2D = copia as Sprite2D
			destinazione.texture = sorgente.texture
			destinazione.centered = sorgente.centered
			destinazione.offset = sorgente.offset
			destinazione.flip_h = sorgente.flip_h
			destinazione.flip_v = sorgente.flip_v
			destinazione.hframes = sorgente.hframes
			destinazione.vframes = sorgente.vframes
			destinazione.frame = sorgente.frame
			destinazione.region_enabled = sorgente.region_enabled
			destinazione.region_rect = sorgente.region_rect
			destinazione.region_filter_clip_enabled = sorgente.region_filter_clip_enabled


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

	# Una cattura indipendente per monitor; le tre celle condividono la loro.
	for i in range(NOMI.size()):
		var nome: String = NOMI[i]
		if catture.has(nome):
			continue
		var zona: Rect2 = RETTANGOLI[i]
		if nome == "Interno_Celle":
			zona = zona.merge(RETTANGOLI[4]).merge(RETTANGOLI[5])
		var originale: CanvasItem = monitor.get_node(NodePath(nome)) as CanvasItem
		var clic: Area2D = originale.get_node("ZoomClick") as Area2D

		var cattura := SubViewport.new()
		cattura.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		cattura.name = "Cattura_" + nome
		cattura.size = Vector2i(zona.size)
		cattura.transparent_bg = true
		cattura.disable_3d = true
		cattura.gui_disable_input = true
		cattura.physics_object_picking = false
		cattura.world_2d = World2D.new()
		cattura.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(cattura)

		var origine := Node2D.new()
		origine.position = -zona.position
		cattura.add_child(origine)
		_crea_copia(originale, origine)
		catture[nome] = cattura
		zone_cattura[nome] = zona
		colori_originali[originale] = originale.modulate
		clic_originali[clic] = clic.input_pickable

	# Prima aggiorna tutte le copie, poi nasconde le immagini originali.
	_sincronizza_copie()
	for originale in colori_originali:
		var sprite: CanvasItem = originale as CanvasItem
		var colore: Color = sprite.modulate
		colore.a = 0.0
		sprite.modulate = colore
	for clic in clic_originali:
		(clic as Area2D).input_pickable = false

	for i in range(RETTANGOLI.size()):
		var r: Rect2 = RETTANGOLI[i]
		var vista := Sprite2D.new()
		vista.name = "Vista_Monitor_%d" % (i + 1)
		vista.visibility_layer = 1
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
	for originale in colori_originali:
		if is_instance_valid(originale):
			(originale as CanvasItem).modulate = colori_originali[originale]
	for clic in clic_originali:
		if is_instance_valid(clic):
			(clic as Area2D).input_pickable = clic_originali[clic]
