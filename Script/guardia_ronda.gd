extends AnimatedSprite2D

# SHIFTO - Guardia esterna, monitor Entrate_Progione.
# Riutilizza i 24 fotogrammi GIA' disegnati: ogni frame include
# la posizione della guardia nel corridoio. NON spostare il nodo.
# Punti di sosta: fondo del corridoio, lato sinistro, lato destro.

@export var fotogrammi_al_secondo: float = 5.0
@export var camminata_min: float = 6.0
@export var camminata_max: float = 14.0
@export var sosta_min: float = 2.5
@export var sosta_max: float = 6.0

const FRAME_CELLE = [2, 8, 18]
# Cella A a sinistra nel corridoio; regolabile nell'Inspector.
@export var frame_cella_a: int = 8
@onready var piedi_a: CanvasItem = get_node_or_null("../../Interno_Celle/piedi") as CanvasItem
var sorveglia_a: bool = false

var totale_fotogrammi: int = 0
var accumulatore: float = 0.0
var attesa_prossima_sosta: float = 0.0
var durata_sosta: float = 0.0
var ultima_cella: int = -1
var prossima_cella: int = -1


func _ready() -> void:
	if sprite_frames == null or not sprite_frames.has_animation("default"):
		push_warning("SHIFTO: mancano i fotogrammi della guardia esterna")
		set_process(false)
		return

	totale_fotogrammi = sprite_frames.get_frame_count("default")
	if totale_fotogrammi == 0:
		set_process(false)
		return

	animation = &"default"
	stop()
	frame = 0
	_scegli_altra_cella()
	attesa_prossima_sosta = randf_range(camminata_min, camminata_max)


func _process(delta: float) -> void:
	# Il nascondiglio ha priorita' rispetto alla normale ronda.
	if is_instance_valid(piedi_a) and piedi_a.visible:
		if not sorveglia_a:
			sorveglia_a = true
			durata_sosta = 0.0
			accumulatore = 0.0
		var destinazione: int = clampi(frame_cella_a, 0, totale_fotogrammi - 1)
		if frame != destinazione:
			accumulatore += delta
			var passo: float = 1.0 / maxf(fotogrammi_al_secondo, 0.1)
			while accumulatore >= passo and frame != destinazione:
				accumulatore -= passo
				frame = (frame + 1) % totale_fotogrammi
		if frame == destinazione:
			durata_sosta = 1.0
			accumulatore = 0.0
		return
	if sorveglia_a:
		sorveglia_a = false
		durata_sosta = 0.0
		accumulatore = 0.0
		ultima_cella = FRAME_CELLE.find(frame_cella_a)
		_scegli_altra_cella()
		attesa_prossima_sosta = randf_range(camminata_min, camminata_max)
	# La guardia si ferma SOLO sul fotogramma che corrisponde
	# a una delle celle, mai in un punto arbitrario del percorso.
	if durata_sosta > 0.0:
		durata_sosta -= delta
		if durata_sosta <= 0.0:
			durata_sosta = 0.0
			_scegli_altra_cella()
			attesa_prossima_sosta = randf_range(camminata_min, camminata_max)
		return

	attesa_prossima_sosta -= delta
	accumulatore += delta
	var durata_fotogramma: float = 1.0 / maxf(fotogrammi_al_secondo, 0.1)

	while accumulatore >= durata_fotogramma:
		accumulatore -= durata_fotogramma
		frame = (frame + 1) % totale_fotogrammi

		if (attesa_prossima_sosta <= 0.0
				and prossima_cella >= 0
				and frame == FRAME_CELLE[prossima_cella]):
			ultima_cella = prossima_cella
			durata_sosta = randf_range(sosta_min, sosta_max)
			accumulatore = 0.0
			return


func _scegli_altra_cella() -> void:
	# Non scegliere due volte consecutive la stessa postazione.
	var candidate: Array[int] = []
	for i in range(FRAME_CELLE.size()):
		if i != ultima_cella and FRAME_CELLE[i] < totale_fotogrammi:
			candidate.append(i)

	if candidate.is_empty():
		prossima_cella = -1
		return

	prossima_cella = candidate.pick_random()
