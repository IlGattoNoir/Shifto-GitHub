extends Node

@export var volume_suoni: float = -15.0
@export var apparizioni_false: bool = true
@export var durata_risata: float = 5.0
@export var pitch_finale_risata: float = 0.45
const RISATA = preload("res://Musica&Sfx/risate.mp3")

const SUONI = [
	preload("res://Musica&Sfx/passi (1).mp3"),
	preload("res://Musica&Sfx/corpo a terra.mp3"),
	preload("res://Musica&Sfx/condotto.mp3"),
	preload("res://Musica&Sfx/Interferenza.mp3"),
	preload("res://Musica&Sfx/Smucina.mp3")
]

@onready var stress_hud: Node = $"../indicatore_stress"
@onready var sonno: Node = $"../indicatore_sonno"
@onready var evasione: Node = $"../Evasione_A"
@onready var b: Node = $"../Sabotaggio_B"
@onready var c: Node = $"../Evasione_C"
@onready var regista: Node = $"../Regista_Fughe"
@onready var rapporto: Node = $"../Sistema_Rapporto"

var audio: AudioStreamPlayer
var attesa: float = -1.0
var fascia: int = 0
var ultimo_suono: int = -1
var durata_fantasma: float = 0.0
var effetto_risata: Tween
var disegni_allucinazioni: Array[CanvasItem] = []
var disegno_attivo: CanvasItem
var ultima_allucinazione: CanvasItem
var test_visivo_attivo: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	audio = AudioStreamPlayer.new()
	audio.volume_db = volume_suoni
	add_child(audio)
	# Disegni posizionati nell'editor: nessuna coordinata imposta da codice.
	for nodo in get_parent().find_children("*", "", true, false):
		if not (nodo is Sprite2D or nodo is AnimatedSprite2D):
			continue
		if not String(nodo.name).to_lower().begins_with("allucinazione"):
			continue
		var sprite := nodo as CanvasItem
		if sprite is AnimatedSprite2D:
			(sprite as AnimatedSprite2D).stop()
		# I disegni direttamente sotto Main appartengono alla stanza,
		# non ai layer riservati alle catture dei monitor.
		if sprite.get_parent() == get_parent():
			sprite.visibility_layer = 1
			sprite.z_index = maxi(sprite.z_index, 10)
		sprite.hide()
		disegni_allucinazioni.append(sprite)

func bloccata() -> bool:
	return get_tree().paused or bool(sonno.get("svenuto")) or bool(rapporto.get("intervento_fx")) or bool(rapporto.get("modulo_aperto")) or bool(regista.get("partita_finita"))

func fuga_attiva() -> bool:
	return bool(evasione.get("evasione_in_corso")) or bool(b.get("preparando"))

func _process(delta: float) -> void:
	if bloccata():
		ferma_audio()
		rimuovi_apparizione()
		# Conserva l'attesa, cosi' le fughe non azzerano sempre il timer.
		return
	# Il test manuale dura anche se parte una fuga. Non altera i detenuti.
	if test_visivo_attivo:
		durata_fantasma -= delta
		if durata_fantasma <= 0.0:
			rimuovi_apparizione()
		return
	if fuga_attiva():
		rimuovi_apparizione()
		if float(stress_hud.get("stress")) < 50.0:
			ferma_audio()
			return
	if durata_fantasma > 0.0:
		durata_fantasma -= delta
		if durata_fantasma <= 0.0:
			durata_fantasma = -1.0
			rimuovi_apparizione()
	var stress: float = float(stress_hud.get("stress"))
	var nuova_fascia: int = 0
	if stress >= 90.0:
		nuova_fascia = 4
	elif stress >= 70.0:
		nuova_fascia = 3
	elif stress >= 50.0:
		nuova_fascia = 2
	elif stress >= 30.0:
		nuova_fascia = 1
	if nuova_fascia == 0:
		fascia = 0
		attesa = -1.0
		return
	if nuova_fascia != fascia or attesa < 0.0:
		var nuova_attesa: float = calcola_attesa(nuova_fascia)
		if fascia < 2 and nuova_fascia >= 2:
			nuova_attesa = randf_range(3.0, 6.0)
		attesa = nuova_attesa if attesa < 0.0 else minf(attesa, nuova_attesa)
		fascia = nuova_fascia
	attesa -= delta
	if attesa <= 0.0:
		if audio.playing or durata_fantasma > 0.0:
			return
		if apparizioni_false and fascia >= 3 and not fuga_attiva() and randf() < 0.30 and bool(regista.call("autorizza_allucinazione", true, stress)):
			falsa_testa()
			regista.call("segnala_allucinazione", true)
		elif bool(regista.call("autorizza_allucinazione", false, stress)):
			falso_rumore()
			regista.call("segnala_allucinazione", false)
		else:
			attesa = randf_range(1.0, 3.0)
			return
		attesa = calcola_attesa(fascia)

func calcola_attesa(livello: int) -> float:
	match livello:
		4: return randf_range(4.0, 8.0)
		3: return randf_range(6.0, 12.0)
		2: return randf_range(10.0, 18.0)
		_: return randf_range(18.0, 30.0)

func falso_rumore() -> void:
	if audio.playing:
		return
	var candidati: Array[int] = [0, 1, 2, 3, 4]
	if float(stress_hud.get("stress")) >= 50.0:
		candidati.append(5)
	candidati.erase(ultimo_suono)
	ultimo_suono = candidati.pick_random()
	if ultimo_suono == 5:
		risata_distorta()
		return
	audio.stream = SUONI[ultimo_suono]
	audio.pitch_scale = randf_range(0.94, 1.06)
	audio.volume_db = volume_suoni
	audio.play()

func rimuovi_apparizione() -> void:
	if is_instance_valid(disegno_attivo):
		if disegno_attivo is AnimatedSprite2D:
			(disegno_attivo as AnimatedSprite2D).stop()
		disegno_attivo.hide()
		disegno_attivo = null
	elif durata_fantasma != 0.0 and not bool(c.get("attivo")):
		c.call("nascondi_teste")
	durata_fantasma = 0.0
	test_visivo_attivo = false

func falsa_testa(solo_disegni: bool = false) -> void:
	if not solo_disegni and (fuga_attiva() or bool(c.get("attivo")) or durata_fantasma > 0.0):
		return
	var disponibili: Array[CanvasItem] = []
	var stanza: Array[CanvasItem] = []
	for sprite in disegni_allucinazioni:
		if not is_instance_valid(sprite):
			continue
		if sprite is Sprite2D and (sprite as Sprite2D).texture == null:
			push_warning("SHIFTO: texture mancante: " + String(sprite.name))
			continue
		if sprite is AnimatedSprite2D:
			var anim := sprite as AnimatedSprite2D
			if anim.sprite_frames == null:
				push_warning("SHIFTO: SpriteFrames mancanti: " + String(sprite.name))
				continue
			if not anim.sprite_frames.has_animation(anim.animation) or anim.sprite_frames.get_frame_count(anim.animation) == 0:
				push_warning("SHIFTO: selezionare un'animazione con frame: " + String(sprite.name))
				continue
		disponibili.append(sprite)
		if sprite.get_parent() == get_parent():
			stanza.append(sprite)
	if solo_disegni and disponibili.is_empty():
		push_warning("SHIFTO: J - nessun disegno valido. Controllare nome e frame.")
		return
	if solo_disegni and durata_fantasma > 0.0:
		rimuovi_apparizione()
	# Preferisce i disegni della stanza; conserva anche le false teste di C.
	if not disponibili.is_empty() and (solo_disegni or randf() < 0.80):
		if not stanza.is_empty():
			disponibili = stanza
		if disponibili.size() > 1:
			disponibili.erase(ultima_allucinazione)
		disegno_attivo = disponibili.pick_random()
		ultima_allucinazione = disegno_attivo
		if disegno_attivo is AnimatedSprite2D:
			var anim := disegno_attivo as AnimatedSprite2D
			anim.stop()
			anim.set_frame_and_progress(0, 0.0)
			anim.play(anim.animation)
		disegno_attivo.show()
		test_visivo_attivo = solo_disegni
		durata_fantasma = 3.0 if solo_disegni else randf_range(0.7, 1.2)
	else:
		var candidati: Array[String] = ["Scatole", "Armadietti", "Corridoio", "Uscita"]
		c.call("mostra_testa", candidati.pick_random())
		durata_fantasma = randf_range(0.7, 1.2)

func ferma_audio() -> void:
	if effetto_risata != null and effetto_risata.is_valid():
		effetto_risata.kill()
	effetto_risata = null
	audio.stop()
	audio.pitch_scale = 1.0
	audio.volume_db = volume_suoni

func risata_distorta() -> void:
	ferma_audio()
	audio.stream = RISATA
	audio.pitch_scale = 1.0
	audio.play()
	var durata: float = maxf(1.0, durata_risata)
	var basso: float = pitch_finale_risata if float(stress_hud.get("stress")) >= 70.0 else 0.70
	effetto_risata = create_tween()
	effetto_risata.tween_property(audio, "pitch_scale", clampf(basso, 0.2, 1.0), durata - 0.5)
	effetto_risata.tween_property(audio, "volume_db", -45.0, 0.5)
	effetto_risata.tween_callback(fine_risata)

func fine_risata() -> void:
	audio.stop()
	audio.pitch_scale = 1.0
	audio.volume_db = volume_suoni
	effetto_risata = null
