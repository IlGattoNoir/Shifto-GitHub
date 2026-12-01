extends CharacterBody2D

# SHIFTO - PRIGIONIERO A
# Versione TEST: identica alla base funzionante, con in piu' l'azione A_Offende.
# Richiede AnimatedSprite2D "A_Offende" come figlio diretto di Pri_A,
# con un'animazione chiamata "default".

@export var velocita: float = 18.0
@export var posizione_letto: Vector2 = Vector2(-32.0, 44.0)
@export var attesa_nascondiglio_min: float = 45.0
@export var attesa_nascondiglio_max: float = 75.0
@export var sonno_min: float = 30.0
@export var sonno_max: float = 60.0
@export var distanza_bordo_letto: float = 14.0  # Evita di camminare sopra il materasso
@export_range(0.0, 1.0, 0.05) var probabilita_nascondiglio: float = 0.30
@export var nascondiglio_min: float = 8.0
@export var nascondiglio_max: float = 15.0

@onready var prigioniero: AnimatedSprite2D = $Prigionierio_A
@onready var forma_collisione: CollisionShape2D = $CollisionShape2D
@onready var punto_sbarre: Marker2D = $"../PuntoSbarre"
@onready var punto_wc: Marker2D = $"../PuntoWC_A"
@onready var anim_pipi: AnimatedSprite2D = $"../Pipi_A"
@onready var anim_letto: AnimatedSprite2D = $"../PrigA_Letto"
@onready var anim_offende: AnimatedSprite2D = $A_Offende  # NUOVO
@onready var piedi: Sprite2D = get_node_or_null("../piedi") as Sprite2D

const ANIM_LETTO: StringName = &"default"

enum Stato {
	CAMMINA, PAUSA, VA_ALLE_SBARRE, OSSERVA,
	VA_AL_WC, FA_PIPI,
	VA_AL_LETTO, SI_SDRAIA, DORME, APRE_GLI_OCCHI, SI_ALZA, FINE_ALZATA, ESCE_DAL_LETTO,
	OFFENDE,  # Indice originale 13, invariato
	NASCONDIGLIO
}

var stato: Stato = Stato.PAUSA
var direzione: Vector2 = Vector2.ZERO
var normale_ostacolo: Vector2 = Vector2.ZERO
var tempo: float = 0.0
var attesa_wc: float = 0.0
var attesa_letto: float = 0.0
var attesa_nascondiglio: float = 0.0
var nascondiglio_richiesto: bool = false
var attesa_offesa: float = 0.0  # NUOVO
var durata_percorso_wc: float = 0.0
var posizione_prima_del_letto: Vector2 = Vector2.ZERO
var posizione_bordo_letto: Vector2 = Vector2.ZERO


func _ready() -> void:
	if is_instance_valid(piedi):
		piedi.hide()
	anim_pipi.hide()
	anim_pipi.stop()
	anim_letto.hide()
	anim_letto.stop()
	anim_offende.hide()  # NUOVO
	anim_offende.stop()  # NUOVO
	# Negli SpriteFrames originali A il letto e' in loop:
	# fermiamo SOLO quella animazione durante il gioco.
	anim_letto.sprite_frames.set_animation_loop(ANIM_LETTO, false)
	attesa_wc = randf_range(8.0, 16.0)
	attesa_letto = randf_range(12.0, 22.0)
	attesa_offesa = randf_range(10.0, 20.0)  # NUOVO
	attesa_nascondiglio = randf_range(12.0, 28.0)
	scegli_azione()


func _physics_process(delta: float) -> void:
	attesa_wc = maxf(0.0, attesa_wc - delta)
	attesa_letto = maxf(0.0, attesa_letto - delta)
	attesa_nascondiglio = maxf(0.0, attesa_nascondiglio - delta)
	attesa_offesa = maxf(0.0, attesa_offesa - delta)  # NUOVO

	match stato:
		Stato.VA_AL_WC:
			durata_percorso_wc -= delta
			if durata_percorso_wc <= 0.0:
				attesa_wc = randf_range(20.0, 35.0)
				fermati(randf_range(0.7, 1.3))
				return

			# Misuriamo la distanza dalla collisione, lungo il percorso.
			var verso_wc: Vector2 = punto_wc.global_position - forma_collisione.global_position
			if verso_wc.length() <= 6.0:
				stato = Stato.FA_PIPI
				tempo = randf_range(5.0, 9.0)
				prigioniero.stop()
				prigioniero.hide()
				anim_pipi.frame = 0
				anim_pipi.show()
				anim_pipi.play(&"pipi")
			else:
				direzione = verso_wc.normalized()
				orienta_prigioniero()
				prigioniero.play(&"default")
				var urto = move_and_collide(direzione * velocita * delta)
				if urto != null:
					normale_ostacolo = urto.get_normal()
					attesa_wc = randf_range(30.0, 60.0)
					fermati(randf_range(0.7, 1.3))

		Stato.FA_PIPI:
			tempo -= delta
			if tempo <= 0.0:
				anim_pipi.stop()
				anim_pipi.hide()
				prigioniero.show()
				prigioniero.rotation = 0.0
				attesa_wc = randf_range(75.0, 130.0)
				fermati(randf_range(0.8, 1.5))

		Stato.VA_AL_LETTO:
			# La camminata si ferma al bordo: l'animazione letto gestisce il resto.
			if vai_al_letto(posizione_bordo_letto, delta):
				if is_instance_valid(piedi) and (nascondiglio_richiesto or (randf() < probabilita_nascondiglio and autorizza_nascondiglio_globale())):
					nascondiglio_richiesto = false
					attesa_nascondiglio = randf_range(attesa_nascondiglio_min, attesa_nascondiglio_max)
					prigioniero.stop()
					prigioniero.hide()
					piedi.show()
					tempo = randf_range(nascondiglio_min, nascondiglio_max)
					stato = Stato.NASCONDIGLIO
					return
				prigioniero.hide()
				anim_letto.show()
				# Il foglio originale va da SDRAIATO (frame 0) a IN PIEDI (frame 7).
				# Per sdraiarsi lo riproduciamo al contrario, 7 -> 0.
				anim_letto.play_backwards(ANIM_LETTO)
				stato = Stato.SI_SDRAIA

		Stato.NASCONDIGLIO:
			tempo -= delta
			if tempo <= 0.0:
				if is_instance_valid(piedi):
					piedi.hide()
				prigioniero.show()
				prigioniero.rotation = 0.0
				prigioniero.play(&"default")
				stato = Stato.ESCE_DAL_LETTO

		Stato.SI_SDRAIA:
			if not anim_letto.is_playing():
				# Il frame 1 e' il fermo immagine sdraiato con occhi chiusi.
				anim_letto.stop()
				anim_letto.set_frame_and_progress(1, 0.0)
				stato = Stato.DORME
				tempo = randf_range(sonno_min, sonno_max)

		Stato.DORME:
			tempo -= delta
			if tempo <= 0.0:
				# Prima apre gli occhi, senza cambiare posa.
				anim_letto.set_frame_and_progress(0, 0.0)
				stato = Stato.APRE_GLI_OCCHI
				tempo = 0.5

		Stato.APRE_GLI_OCCHI:
			tempo -= delta
			if tempo <= 0.0:
				# Solo ora si alza, riproducendo i frame 0 -> 7.
				anim_letto.play(ANIM_LETTO)
				stato = Stato.SI_ALZA

		Stato.SI_ALZA:
			if not anim_letto.is_playing():
				# Mostra anche l'ultima posa in piedi prima di tornare alla camminata.
				anim_letto.stop()
				anim_letto.frame = anim_letto.sprite_frames.get_frame_count(ANIM_LETTO) - 1
				tempo = 0.35
				stato = Stato.FINE_ALZATA

		Stato.FINE_ALZATA:
			tempo -= delta
			if tempo <= 0.0:
				anim_letto.hide()
				prigioniero.show()
				prigioniero.rotation = 0.0
				prigioniero.play(&"default")
				stato = Stato.ESCE_DAL_LETTO

		Stato.ESCE_DAL_LETTO:
			if vai_al_letto(posizione_prima_del_letto, delta):
				forma_collisione.set_deferred("disabled", false)
				prigioniero.rotation = 0.0
				attesa_letto = randf_range(45.0, 85.0)
				fermati(randf_range(1.0, 2.0))

		Stato.CAMMINA:
			tempo -= delta
			var urto = move_and_collide(direzione * velocita * delta)
			if urto != null:
				normale_ostacolo = urto.get_normal()
				fermati(randf_range(0.5, 1.2))
			elif tempo <= 0.0:
				scegli_azione()

		Stato.VA_ALLE_SBARRE:
			var verso: Vector2 = punto_sbarre.global_position - prigioniero.global_position
			if verso.length() < 6.0:
				osserva_sbarre()
			else:
				direzione = verso.normalized()
				orienta_prigioniero()
				var urto = move_and_collide(direzione * velocita * delta)
				if urto != null:
					normale_ostacolo = urto.get_normal()
					fermati(randf_range(0.7, 1.3))

		Stato.OFFENDE:  # NUOVO - gestaccio senza camminare
			tempo -= delta
			if tempo <= 0.0:
				anim_offende.stop()
				anim_offende.hide()
				prigioniero.show()
				attesa_offesa = randf_range(35.0, 65.0)
				fermati(randf_range(0.7, 1.5))

		Stato.PAUSA, Stato.OSSERVA:
			tempo -= delta
			if tempo <= 0.0:
				scegli_azione()


func autorizza_nascondiglio_globale() -> bool:
	var regia: Node = get_node_or_null("../../../Regista_Fughe")
	if regia == null or not regia.has_method("autorizza_nascondiglio"):
		return true
	return bool(regia.call("autorizza_nascondiglio", "A"))


func scegli_azione() -> void:
	# Il nascondiglio ambientale ha un timer indipendente dalla fuga.
	if attesa_nascondiglio <= 0.0 and autorizza_nascondiglio_globale():
		nascondiglio_richiesto = true
		inizia_letto()
		return
	# Il WC e il letto diventano opzioni casuali, NON obbligatorie.
	if attesa_wc <= 0.0 and randf() < 0.28:
		stato = Stato.VA_AL_WC
		durata_percorso_wc = 12.0
		prigioniero.play(&"default")
		return

	if attesa_letto <= 0.0 and randf() < 0.24:
		inizia_letto()
		return

	# NUOVO - il gestaccio e' una possibilita' in piu', non interrompe altre azioni.
	if attesa_offesa <= 0.0 and randf() < 0.22:
		stato = Stato.OFFENDE
		tempo = randf_range(2.0, 3.5)
		prigioniero.stop()
		prigioniero.hide()
		anim_offende.rotation = 0.0
		anim_offende.frame = 0
		anim_offende.show()
		anim_offende.play(&"default")
		return

	var scelta: float = randf()
	if scelta < 0.30:
		fermati(randf_range(1.5, 3.5))
	elif scelta < 0.48:
		stato = Stato.VA_ALLE_SBARRE
		prigioniero.play(&"default")
	else:
		var possibili: Array[Vector2] = [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]
		var valide: Array[Vector2] = []
		for verso in possibili:
			if normale_ostacolo == Vector2.ZERO or verso.dot(normale_ostacolo) >= 0.0:
				valide.append(verso)
		if valide.is_empty():
			valide = possibili
		direzione = valide.pick_random()
		normale_ostacolo = Vector2.ZERO
		stato = Stato.CAMMINA
		tempo = randf_range(0.9, 1.8)
		orienta_prigioniero()
		prigioniero.play(&"default")


func fermati(secondi: float) -> void:
	stato = Stato.PAUSA
	tempo = secondi
	prigioniero.stop()
	prigioniero.frame = 0


func osserva_sbarre() -> void:
	stato = Stato.OSSERVA
	tempo = randf_range(3.0, 5.0)
	prigioniero.stop()
	prigioniero.frame = 0


func orienta_prigioniero() -> void:
	prigioniero.rotation = direzione.angle() + PI / 2.0


func vai_al_letto(destino: Vector2, delta: float) -> bool:
	var verso: Vector2 = destino - position
	if verso.length() <= 0.5:
		position = destino
		prigioniero.stop()
		return true
	prigioniero.rotation = verso.angle() + PI / 2.0
	prigioniero.play(&"default")
	position = position.move_toward(destino, velocita * delta)
	return false


func inizia_letto() -> void:
	posizione_prima_del_letto = position
	# Punto di arresto a 14 px dal centro del letto, lungo il lato da cui arriva.
	var distanza: Vector2 = posizione_prima_del_letto - posizione_letto
	if distanza.length() > 0.1:
		posizione_bordo_letto = posizione_letto + distanza.normalized() * maxf(0.0, distanza_bordo_letto)
	else:
		posizione_bordo_letto = posizione_letto
	forma_collisione.set_deferred("disabled", true)
	stato = Stato.VA_AL_LETTO
	prigioniero.play(&"default")
