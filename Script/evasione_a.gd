extends Node

signal evasione_riuscita(prigioniero: String)

var registro_eventi: Array[String] = []
var evaso: bool = false
var catturato: bool = false
var generazione: int = 0
var movimento_condotto: Tween
@export var attesa_min: float = 75.0
@export var attesa_max: float = 105.0
@export var preparazione_minima: float = 12.0
@export var soglia_intenzione: float = 60.0
@export var durata_attraversamento: float = 8.0

@onready var radio: Node = $"../Radio"
@onready var sonno: Node = $"../indicatore_sonno"

@onready var prigioniero_a: CharacterBody2D = $"../Monitor/Interno_Celle/Pri_A"
@onready var pipi_a: AnimatedSprite2D = $"../Monitor/Interno_Celle/Pipi_A"
@onready var letto_a: AnimatedSprite2D = $"../Monitor/Interno_Celle/PrigA_Letto"
@onready var guardia: AnimatedSprite2D = $"../Monitor/Entrate_Progione/Guardia"
@onready var guardia_terra: Sprite2D = $"../Monitor/Entrate_Progione/Guardia_Terra"
@onready var guardia_dorme: AnimatedSprite2D = $"../Monitor/Entrate_Progione/Guardia_Dorme"
@onready var passante: AnimatedSprite2D = $"../Monitor/Angolo/Control/Passante_Angolo"
@onready var audio_tonfo: AudioStreamPlayer = $Audio_Tonfo

@onready var entrata_condotto: AnimatedSprite2D = get_node_or_null("../Monitor/Scatole/A_Entrata_Condotto") as AnimatedSprite2D
@onready var dentro_condotto: AnimatedSprite2D = get_node_or_null("../Monitor/Condotto/Maschera_Condotto/A_Nel_Condotto") as AnimatedSprite2D
@onready var punto_inizio: Marker2D = get_node_or_null("../Monitor/Condotto/Punto_Inizio") as Marker2D
@onready var punto_fine: Marker2D = get_node_or_null("../Monitor/Condotto/Punto_Fine") as Marker2D
@onready var uscita_condotto: AnimatedSprite2D = get_node_or_null("../Monitor/Uscita/A_Uscita_Condotto") as AnimatedSprite2D

var evasione_in_corso: bool = false
var zona_fuga: String = ""

# Stato privato del gestore: nessun HUD aggiuntivo.
var intenzione: float = 0.0
var trascorso: float = 0.0
var limite_attesa: float = 0.0
var accumulo: float = 0.0
var offende_prima: bool = false

# Stati di pri_a.gd: CAMMINA, PAUSA, VA_ALLE_SBARRE, OSSERVA.
# Non iniziare la fuga mentre A dorme, usa il WC o fa il gestaccio.
const STATI_PRONTI = [0, 1, 2, 3]
const STATO_OFFENDE = 13

func _ready() -> void:
	pass
	aggiorna_riferimenti_condotto()
	guardia_terra.hide()
	prepara_animazione(entrata_condotto, "Scatole/A_Entrata_Condotto")
	prepara_animazione(dentro_condotto, "Condotto/Maschera_Condotto/A_Nel_Condotto", true)
	prepara_animazione(uscita_condotto, "Uscita/A_Uscita_Condotto")
	passante.connect("passaggio_finito", fine_angolo)
	intenzione = randf_range(10.0, 20.0)
	limite_attesa = randf_range(attesa_min, attesa_max)

func _process(delta: float) -> void:
	if evasione_in_corso:
		return
	trascorso += delta
	accumulo += delta
	while accumulo >= 1.0 and not evasione_in_corso:
		accumulo -= 1.0
		valuta_fuga()

func valuta_fuga() -> void:
	var radio_accesa: bool = bool(radio.get("accesa"))
	var addormentato: bool = bool(sonno.get("svenuto"))
	var lucidita: float = float(sonno.get("livello"))
	var guardia_in_sosta: bool = not guardia_dorme.visible and float(guardia.get("durata_sosta")) > 0.0
	var stato_a: int = int(prigioniero_a.get("stato"))
	var offende: bool = stato_a == STATO_OFFENDE
	var ora: int = int(Time.get_time_dict_from_system()["hour"])

	var aumento: float = 0.45
	if radio_accesa:
		aumento += 0.8
	if addormentato:
		aumento += 2.6
	elif lucidita < 30.0:
		aumento += 0.6
	if guardia_in_sosta:
		aumento -= 0.5
	else:
		aumento += 0.35
	if ora >= 22 or ora < 6:
		aumento += 0.25
	# Un solo incremento all'inizio di ogni gestaccio, non ogni secondo.
	if offende and not offende_prima:
		aumento += 12.0
	offende_prima = offende
	intenzione = clampf(intenzione + aumento, 0.0, 100.0)


	if trascorso < preparazione_minima or stato_a not in STATI_PRONTI:
		return

	# Il limite evita un turno senza eventi, ma non interrompe le azioni di A.
	if trascorso >= limite_attesa:
		avvia_evasione()
		return

	# Prima del limite serve un'occasione, intenzione alta e un tiro casuale.
	if guardia_in_sosta or intenzione < soglia_intenzione:
		return
	var probabilita: float = lerpf(0.08, 0.22, clampf((intenzione - soglia_intenzione) / maxf(100.0 - soglia_intenzione, 1.0), 0.0, 1.0))
	if randf() < probabilita:
		avvia_evasione()

func avvia_evasione() -> void:
	if evasione_in_corso:
		return
	generazione += 1
	var id_fuga: int = generazione
	evasione_in_corso = true
	registro_eventi.clear()
	registra_evento("CELL VACATED")
	zona_fuga = "TRIANGOLO"
	var fuga_silenziosa: bool = guardia_dorme.visible
	fai_scomparire_a()
	guardia.set_process(false)
	guardia.stop()
	guardia.hide()
	if fuga_silenziosa:
		registra_evento("GUARD ASLEEP")
		guardia_terra.hide()
	else:
		registra_evento("GUARD ASSAULTED")
		guardia_dorme.stop()
		guardia_dorme.hide()
		guardia_terra.show()
		audio_tonfo.play()
	await get_tree().create_timer(randf_range(3.0, 6.0), false).timeout
	if not fuga_valida(id_fuga):
		return
	zona_fuga = "ANGOLO"
	registra_evento("CORNER")
	passante.call("attraversa")

func fai_scomparire_a() -> void:
	get_node("../Monitor/Interno_Celle/piedi").hide()
	prigioniero_a.set_physics_process(false)
	prigioniero_a.set_process(false)
	prigioniero_a.velocity = Vector2.ZERO
	prigioniero_a.hide()
	# Ferma anche le animazioni e gli audio figli del solo A.
	ferma_sprite_audio(prigioniero_a)
	pipi_a.stop()
	pipi_a.hide()
	letto_a.stop()
	letto_a.hide()
	var collisione: CollisionShape2D = prigioniero_a.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if collisione != null:
		collisione.set_deferred("disabled", true)

func ferma_sprite_audio(nodo: Node) -> void:
	for figlio in nodo.get_children():
		if figlio is AnimatedSprite2D or figlio is AudioStreamPlayer:
			figlio.stop()
		ferma_sprite_audio(figlio)

func fine_angolo() -> void:
	var id_fuga: int = generazione
	if not fuga_valida(id_fuga):
		return
	aggiorna_riferimenti_condotto()
	zona_fuga = "TRANSITO"
	# Non simulare il passaggio se manca un asset: mantiene il percorso fino all'Angolo.
	if not animazione_valida(entrata_condotto) or not animazione_valida(dentro_condotto) or not animazione_valida(uscita_condotto):
		push_warning("EVASIONE A: verifica i tre sprite e la loro animazione default.")
		return

	if not is_instance_valid(punto_inizio) or not is_instance_valid(punto_fine):
		push_warning("EVASIONE A: mancano Punto_Inizio o Punto_Fine nel Condotto.")
		return

	await get_tree().create_timer(randf_range(1.0, 2.0), false).timeout
	if not fuga_valida(id_fuga):
		return
	zona_fuga = "SCATOLE"
	registra_evento("STORAGE ROOM - VENT ENTRY")
	await riproduci_fase(entrata_condotto, id_fuga)
	if not fuga_valida(id_fuga):
		return

	zona_fuga = "TRANSITO"
	await get_tree().create_timer(randf_range(1.0, 2.0), false).timeout
	if not fuga_valida(id_fuga):
		return
	zona_fuga = "CONDOTTO"
	registra_evento("VENTILATION")
	await attraversa_condotto(id_fuga)
	if not fuga_valida(id_fuga):
		return

	zona_fuga = "TRANSITO"
	await get_tree().create_timer(randf_range(1.0, 2.0), false).timeout
	if not fuga_valida(id_fuga):
		return
	zona_fuga = "USCITA"
	registra_evento("EXIT")
	await riproduci_fase(uscita_condotto, id_fuga)
	if not fuga_valida(id_fuga):
		return


	evaso = true
	zona_fuga = "EVASO"
	registra_evento("ESCAPED")
	evasione_riuscita.emit("A")

func animazione_valida(sprite: AnimatedSprite2D) -> bool:
	if not is_instance_valid(sprite) or sprite.sprite_frames == null:
		return false
	if not sprite.sprite_frames.has_animation("default"):
		return false
	return sprite.sprite_frames.get_frame_count("default") > 0 and sprite.sprite_frames.get_animation_speed("default") > 0.0

func prepara_animazione(sprite: AnimatedSprite2D, percorso: String, loop: bool = false) -> void:
	if not animazione_valida(sprite):
		push_warning("EVASIONE A: sprite mancante o animazione default non valida: Monitor/" + percorso)
		return
	# Copia privata delle risorse: non modifica animazioni condivise con altri nodi.
	sprite.sprite_frames = sprite.sprite_frames.duplicate() as SpriteFrames
	sprite.sprite_frames.set_animation_loop("default", loop)
	sprite.stop()
	sprite.hide()

func riproduci_fase(sprite: AnimatedSprite2D, id_fuga: int) -> void:
	sprite.stop()
	sprite.animation = "default"
	sprite.set_frame_and_progress(0, 0.0)
	sprite.show()
	sprite.play("default")
	while sprite.is_playing() and fuga_valida(id_fuga):
		await get_tree().process_frame
	if not fuga_valida(id_fuga):
		return
	sprite.hide()
	sprite.stop()

func attraversa_condotto(id_fuga: int) -> void:
	# I Marker sono figli di Condotto, lo sprite e' figlio della maschera.
	# Coordinate globali per conservare le posizioni anche con genitori diversi.
	dentro_condotto.sprite_frames.set_animation_loop("default", true)
	dentro_condotto.stop()
	dentro_condotto.animation = "default"
	dentro_condotto.set_frame_and_progress(0, 0.0)
	dentro_condotto.global_position = punto_inizio.global_position
	dentro_condotto.show()
	dentro_condotto.play("default")

	movimento_condotto = create_tween()
	movimento_condotto.set_trans(Tween.TRANS_LINEAR)
	movimento_condotto.tween_property(dentro_condotto, "global_position", punto_fine.global_position, maxf(durata_attraversamento, 0.1))
	while fuga_valida(id_fuga) and movimento_condotto.is_running():
		await get_tree().process_frame
	if not fuga_valida(id_fuga):
		return

	dentro_condotto.hide()
	dentro_condotto.stop()

func registra_evento(evento: String) -> void:
	registro_eventi.append(evento)

# Compatibilita' con Mescola_Monitor: i click non avviano piu' fughe.
func _on_celle_input_event(_viewport: Node, _event: InputEvent, _shape_idx: int) -> void:
	pass

func _on_angolo_input_event(_viewport: Node, _event: InputEvent, _shape_idx: int) -> void:
	pass


func aggiorna_riferimenti_condotto() -> void:
	var condotto: Node = get_node_or_null("../Monitor/Condotto")
	if condotto == null:
		return
	var precedente: AnimatedSprite2D = dentro_condotto
	dentro_condotto = condotto.get_node_or_null("Maschera_Condotto/A_Nel_Condotto") as AnimatedSprite2D
	if dentro_condotto == null:
		dentro_condotto = condotto.find_child("A_Nel_Condotto", true, false) as AnimatedSprite2D
	if dentro_condotto == null:
		dentro_condotto = condotto.find_child("A-Nel_Condotto", true, false) as AnimatedSprite2D
	punto_inizio = condotto.get_node_or_null("Punto_Inizio") as Marker2D
	punto_fine = condotto.get_node_or_null("Punto_Fine") as Marker2D
	if punto_inizio == null:
		punto_inizio = condotto.find_child("Punto_Inizio", true, false) as Marker2D
	if punto_fine == null:
		punto_fine = condotto.find_child("Punto_Fine", true, false) as Marker2D
	if dentro_condotto != precedente and is_instance_valid(dentro_condotto):
		prepara_animazione(dentro_condotto, "Condotto/A_Nel_Condotto", true)


# Arresto cancellabile: nessuna fase vecchia può ripartire dopo la cattura.
func fuga_valida(id_fuga: int) -> bool:
	return id_fuga == generazione and evasione_in_corso and not evaso and not catturato

func cattura_a(zona: String) -> bool:
	var c: Node = get_node_or_null("../Evasione_C")
	if c != null and bool(c.get("attivo")):
		return bool(c.call("cattura_c", zona))
	var b: Node = get_node_or_null("../Sabotaggio_B")
	if b != null and bool(b.get("attivo")):
		return bool(b.call("cattura_b", zona))
	if not fuga_valida(generazione):
		return false
	if zona != "AUTO" and (zona != zona_fuga or zona == "TRANSITO"):
		return false
	catturato = true
	generazione += 1
	zona_fuga = "CATTURATO"
	passante.call("annulla_passaggio")
	if movimento_condotto != null and movimento_condotto.is_valid():
		movimento_condotto.kill()
	for sprite in [entrata_condotto, dentro_condotto, uscita_condotto]:
		if is_instance_valid(sprite):
			sprite.stop()
			sprite.hide()
	audio_tonfo.stop()
	registra_evento("CAPTURED")
	return true

func ripristina_a() -> void:
	var c: Node = get_node_or_null("../Evasione_C")
	if c != null and bool(c.get("attivo")):
		c.call("ripristina_c")
		return
	var b: Node = get_node_or_null("../Sabotaggio_B")
	if b != null and bool(b.get("attivo")):
		b.call("ripristina_b")
		return
	if not catturato:
		return
	# La fuga parte solo dagli stati normali: la posizione di A è ancora nella sua cella.
	prigioniero_a.velocity = Vector2.ZERO
	prigioniero_a.show()
	var camminata: AnimatedSprite2D = prigioniero_a.get_node("Prigionierio_A")
	camminata.show()
	prigioniero_a.call("fermati", 2.0)
	var collisione: CollisionShape2D = prigioniero_a.get_node("CollisionShape2D")
	collisione.set_deferred("disabled", false)
	prigioniero_a.set_process(true)
	prigioniero_a.set_physics_process(true)
	guardia_terra.hide()
	guardia_dorme.stop()
	guardia_dorme.hide()
	guardia.show()
	guardia.set_process(true)
	intenzione = randf_range(10.0, 20.0)
	trascorso = 0.0
	accumulo = 0.0
	offende_prima = false
	limite_attesa = randf_range(attesa_min, attesa_max)
	zona_fuga = ""
	evaso = false
	catturato = false
	evasione_in_corso = false
