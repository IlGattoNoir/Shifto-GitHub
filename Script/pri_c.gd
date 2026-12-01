extends CharacterBody2D

# SHIFTO - PRIGIONIERO C (CAMMINATA FLUIDA)
# Script COMPLETAMENTE INDIPENDENTE: NON modifica A, scene, sprite o collisioni.
# Camminata a percorsi casuali (1-3 tratti), sbarre, pipi e letto.
# Azione speciale casuale: C_Sospettoso, senza toccare le routine collaudate.
# Sequenza letto uguale alla versione corretta di A: 7->0, frame 1,
# apertura occhi frame 0, risveglio 0->7, pausa in piedi e uscita dal bordo.

@export var velocita: float = 14.0
@export var posizione_letto: Vector2 = Vector2(193.5, 64.2)
@export var attesa_nascondiglio_min: float = 45.0
@export var attesa_nascondiglio_max: float = 80.0
@export var sonno_min: float = 30.0
@export var sonno_max: float = 60.0
@export var raggio_verticale: float = 25.0
@export var raggio_orizzontale: float = 25.0
@export var offset_sbarre: Vector2 = Vector2(224.0, 0.0)
@export_enum("Nervoso", "Pensieroso") var personalita: int = 1

# Solo per B: il nodo PrigB_Letto dello ZIP originale e' decentrato.
# Se hai gia' sistemato il letto a mano, disattiva questa opzione nell'Inspector.
@export var riallinea_letto: bool = false

@onready var prigioniero: AnimatedSprite2D = $Prigionierio_A
@onready var forma_collisione: CollisionShape2D = $CollisionShape2D
@onready var muri_cella: StaticBody2D = $"../Muri3"
@onready var oggetti_cella: StaticBody2D = $"../Oggetti_Coll3"
@onready var marker_letto: Node2D = $"../PercorsoLetto_C"
@onready var punto_sbarre: Marker2D = $"../PuntoSbarre"
@onready var punto_wc: Marker2D = $"../PuntoWC_C"
@onready var anim_pipi: AnimatedSprite2D = $"../Pipi_C"
@onready var anim_letto: AnimatedSprite2D = $"../PrigC_Letto"
@onready var anim_sospettoso: AnimatedSprite2D = $C_Sospettoso  # NUOVO

@onready var piedi: Sprite2D = $"../piedi_C"
@export var nascondiglio_min: float = 8.0
@export var nascondiglio_max: float = 14.0

const ANIM_LETTO: StringName = &"si_sdraia"
const FRAME_OCCHI_CHIUSI: int = 1

# La posizione di A gia' collaudata usa questo allineamento grafico.
const OFFSET_GRAFICO_LETTO: Vector2 = Vector2(-192.0, -63.0)

const PercorsoLettoComune = preload("res://Script/percorso_letto_comune.gd")
var percorso_letto = PercorsoLettoComune.new()
var letto_pronto: bool = false

enum Stato {
	CAMMINA, PAUSA, VA_ALLE_SBARRE, OSSERVA,
	VA_AL_WC, FA_PIPI,
	VA_AL_LETTO, SI_SDRAIA, DORME, APRE_GLI_OCCHI,
	SI_ALZA, FINE_ALZATA, ESCE_DAL_LETTO,
	SOSPETTOSO, # Indice 13 preservato
	NASCONDIGLIO
}

var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var stato: Stato = Stato.PAUSA
var direzione: Vector2 = Vector2.ZERO
var tempo: float = 0.0
var attesa_wc: float = 0.0
var attesa_letto: float = 0.0
var attesa_nascondiglio: float = 0.0
var nascondiglio_richiesto: bool = false
var attesa_sospetto: float = 0.0  # NUOVO
var durata_percorso_wc: float = 0.0
var posizione_iniziale: Vector2 = Vector2.ZERO
var centro_iniziale: Vector2 = Vector2.ZERO
var direzione_bloccata: Vector2 = Vector2.ZERO
var tempo_blocco: float = 0.0
var tratti_rimanenti: int = 0


func _ready() -> void:
	rng.randomize()
	piedi.hide()
	posizione_iniziale = position
	centro_iniziale = forma_collisione.global_position
	anim_pipi.stop()
	anim_pipi.hide()
	anim_letto.stop()
	anim_letto.hide()
	anim_sospettoso.stop()  # NUOVO
	anim_sospettoso.hide()  # NUOVO

	if riallinea_letto:
		# Correzione SOLO a runtime: non riscrive main.tscn.
		anim_letto.position = posizione_letto + OFFSET_GRAFICO_LETTO

	if not anim_letto.sprite_frames.has_animation(ANIM_LETTO):
		push_error("PrigC: animazione letto mancante: " + str(ANIM_LETTO))
		set_physics_process(false)
		return
	anim_letto.sprite_frames.set_animation_loop(ANIM_LETTO, false)

	# UN SOLO ALGORITMO per OGNI spostamento: centro della CollisionShape2D.
	# Non disattiviamo la collisione per attraversare materassi o lavandini.
	forma_collisione.disabled = false
	letto_pronto = percorso_letto.configura(self, forma_collisione, muri_cella, oggetti_cella, marker_letto)
	if not letto_pronto:
		push_warning("PrigC: percorso letto non disponibile, le altre azioni restano attive")

	attesa_wc = rng.randf_range(8.0, 18.0)
	attesa_letto = rng.randf_range(75.0, 120.0)  # C riposa molto piu tardi
	attesa_sospetto = rng.randf_range(10.0, 20.0)  # NUOVO
	attesa_nascondiglio = rng.randf_range(28.0, 48.0)
	scegli_azione()


func _physics_process(delta: float) -> void:
	attesa_wc = maxf(0.0, attesa_wc - delta)
	attesa_letto = maxf(0.0, attesa_letto - delta)
	attesa_nascondiglio = maxf(0.0, attesa_nascondiglio - delta)
	attesa_sospetto = maxf(0.0, attesa_sospetto - delta)  # NUOVO
	tempo_blocco = maxf(0.0, tempo_blocco - delta)

	match stato:
		Stato.VA_AL_WC:
			orienta_da_percorso()
			var esito_wc: int = percorso_letto.avanza(delta, velocita)
			if esito_wc == PercorsoLettoComune.Esito.ARRIVATO:
				stato = Stato.FA_PIPI
				tempo = rng.randf_range(5.0, 9.0)
				prigioniero.stop()
				prigioniero.hide()
				anim_pipi.frame = 0
				anim_pipi.show()
				if anim_pipi.sprite_frames.has_animation(&"pipi"):
					anim_pipi.play(&"pipi")
				else:
					anim_pipi.play(&"default")
			elif esito_wc == PercorsoLettoComune.Esito.BLOCCATO:
				attesa_wc = rng.randf_range(35.0, 65.0)
				fermati(rng.randf_range(0.8, 1.4))

		Stato.FA_PIPI:
			tempo -= delta
			if tempo <= 0.0:
				anim_pipi.stop()
				anim_pipi.hide()
				prigioniero.show()
				prigioniero.rotation = 0.0
				attesa_wc = rng.randf_range(75.0, 130.0)
				fermati(rng.randf_range(0.8, 1.5))

		Stato.VA_AL_LETTO:
			orienta_da_percorso()
			var esito_letto: int = percorso_letto.avanza(delta, velocita)
			if esito_letto == PercorsoLettoComune.Esito.ARRIVATO:
				prigioniero.stop()
				prigioniero.hide()
				if nascondiglio_richiesto:
					nascondiglio_richiesto = false
					piedi.show()
					attesa_nascondiglio = rng.randf_range(attesa_nascondiglio_min, attesa_nascondiglio_max)
					tempo = rng.randf_range(nascondiglio_min, nascondiglio_max)
					stato = Stato.NASCONDIGLIO
					return
				anim_letto.show()
				anim_letto.play_backwards(ANIM_LETTO)
				stato = Stato.SI_SDRAIA
			elif esito_letto == PercorsoLettoComune.Esito.BLOCCATO:
				if nascondiglio_richiesto:
					nascondiglio_richiesto = false
					attesa_nascondiglio = rng.randf_range(8.0, 15.0)
				# Fallisce il tentativo, NON attraversa il letto e NON si teletrasporta.
				attesa_letto = rng.randf_range(45.0, 85.0)
				fermati(rng.randf_range(0.8, 1.5))

		Stato.NASCONDIGLIO:
			tempo -= delta
			if tempo <= 0.0:
				piedi.hide()
				prigioniero.show()
				prigioniero.rotation = 0.0
				prigioniero.play(&"default")
				if percorso_letto.inizia_uscita():
					stato = Stato.ESCE_DAL_LETTO
				else:
					fermati(rng.randf_range(1.0, 2.0))

		Stato.SI_SDRAIA:
			if not anim_letto.is_playing():
				anim_letto.stop()
				anim_letto.set_frame_and_progress(FRAME_OCCHI_CHIUSI, 0.0)
				stato = Stato.DORME
				tempo = rng.randf_range(sonno_min, sonno_max)

		Stato.DORME:
			tempo -= delta
			if tempo <= 0.0:
				anim_letto.set_frame_and_progress(0, 0.0)
				stato = Stato.APRE_GLI_OCCHI
				tempo = 0.5

		Stato.APRE_GLI_OCCHI:
			tempo -= delta
			if tempo <= 0.0:
				anim_letto.play(ANIM_LETTO)
				stato = Stato.SI_ALZA

		Stato.SI_ALZA:
			if not anim_letto.is_playing():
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
				if percorso_letto.inizia_uscita():
					stato = Stato.ESCE_DAL_LETTO
				else:
					attesa_letto = rng.randf_range(55.0, 100.0)
					fermati(rng.randf_range(1.3, 2.3))

		Stato.ESCE_DAL_LETTO:
			orienta_da_percorso()
			var esito_uscita: int = percorso_letto.avanza(delta, velocita)
			if esito_uscita != PercorsoLettoComune.Esito.IN_CORSO:
				prigioniero.rotation = 0.0
				attesa_letto = rng.randf_range(55.0, 100.0)
				fermati(rng.randf_range(1.3, 2.3))

		Stato.CAMMINA:
			orienta_da_percorso()
			var esito_pass: int = percorso_letto.avanza(delta, velocita)
			if esito_pass == PercorsoLettoComune.Esito.ARRIVATO:
				if tratti_rimanenti > 0:
					cambia_direzione()
				else:
					scegli_azione()
			elif esito_pass == PercorsoLettoComune.Esito.BLOCCATO:
				tratti_rimanenti = 0
				fermati(rng.randf_range(0.6, 1.5))

		Stato.VA_ALLE_SBARRE:
			orienta_da_percorso()
			var esito_sbarre: int = percorso_letto.avanza(delta, velocita)
			if esito_sbarre == PercorsoLettoComune.Esito.ARRIVATO:
				osserva_sbarre()
			elif esito_sbarre == PercorsoLettoComune.Esito.BLOCCATO:
				fermati(rng.randf_range(0.7, 1.3))

		Stato.SOSPETTOSO:  # NUOVO: esegue l'azione senza spostarsi
			tempo -= delta
			if tempo <= 0.0:
				anim_sospettoso.stop()
				anim_sospettoso.hide()
				prigioniero.show()
				attesa_sospetto = rng.randf_range(35.0, 65.0)
				fermati(rng.randf_range(0.7, 1.5))

		Stato.PAUSA, Stato.OSSERVA:
			tempo -= delta
			if tempo <= 0.0:
				scegli_azione()


func autorizza_nascondiglio_globale() -> bool:
	var regia: Node = get_node_or_null("../../../Regista_Fughe")
	if regia == null or not regia.has_method("autorizza_nascondiglio"):
		return true
	return bool(regia.call("autorizza_nascondiglio", "C"))


func scegli_azione() -> void:
	# Finto indizio autonomo: raggiunge il letto con il percorso collaudato.
	if letto_pronto and attesa_nascondiglio <= 0.0 and autorizza_nascondiglio_globale():
		if percorso_letto.inizia_ingresso():
			nascondiglio_richiesto = true
			stato = Stato.VA_AL_LETTO
			prigioniero.play(&"default")
			return
		attesa_nascondiglio = rng.randf_range(8.0, 15.0)
	# Ogni prigioniero ha il proprio RNG e decide cosa fare a ogni pausa.
	if letto_pronto and attesa_wc <= 0.0 and rng.randf() < 0.26:
		# Il marker puo essere accanto a un mobile: scegli un centro libero
		# entro 10 px. Il movimento passa sempre dalla navigazione comune.
		if percorso_letto.inizia_destinazione(punto_wc.global_position, 10.0):
			stato = Stato.VA_AL_WC
			prigioniero.play(&"default")
			return
		attesa_wc = rng.randf_range(25.0, 45.0)

	if letto_pronto and attesa_letto <= 0.0 and rng.randf() < 0.12:
		if percorso_letto.inizia_ingresso():
			stato = Stato.VA_AL_LETTO
			prigioniero.play(&"default")
			return
		# Se non c'e' percorso sicuro, continua con le altre azioni.
		attesa_letto = rng.randf_range(30.0, 55.0)

	# NUOVO: azione casuale durante la routine, mai mentre dorme o fa pipi.
	if attesa_sospetto <= 0.0 and rng.randf() < 0.22:
		stato = Stato.SOSPETTOSO
		tempo = rng.randf_range(2.0, 5.0)
		prigioniero.stop()
		prigioniero.hide()
		anim_sospettoso.rotation = 0.0  # Fronte camera, NON ruotato come la camminata
		anim_sospettoso.frame = 0
		anim_sospettoso.show()
		anim_sospettoso.play(&"default")
		return

	var scelta: float = rng.randf()
	if scelta < 0.46:
		fermati(rng.randf_range(2.0, 4.5))
	elif scelta < 0.64:
		var sbarre_pos: Vector2 = punto_sbarre.global_position + offset_sbarre
		if percorso_letto.inizia_destinazione(sbarre_pos, 14.0):
			stato = Stato.VA_ALLE_SBARRE
			prigioniero.play(&"default")
		else:
			fermati(rng.randf_range(0.8, 1.8))
	else:
		# Decide 1-3 tratti di cammino, cambiando direzione a ogni tratto.
		tratti_rimanenti = rng.randi_range(1, 3)
		cambia_direzione()


func cambia_direzione() -> void:
	# 1-3 tratti casuali ma OGNI segmento deve essere raggiungibile,
	# senza attraversare letto, WC, lavandino o muri.
	if percorso_letto.inizia_passeggiata(rng, centro_iniziale,
			raggio_orizzontale, raggio_verticale):
		tratti_rimanenti -= 1
		stato = Stato.CAMMINA
		prigioniero.play(&"default")
	else:
		tratti_rimanenti = 0
		fermati(rng.randf_range(0.8, 1.8))


func fluidifica_percorso() -> void:
	# Stessa identica correzione applicata a B: salta i gradini della griglia
	# soltanto se la CollisionShape2D puo' percorrere il tratto diretto.
	var punti: PackedVector2Array = percorso_letto._percorso
	var indice: int = percorso_letto._indice_punto
	if punti.is_empty() or indice >= punti.size() - 1:
		return

	var centro: Vector2 = forma_collisione.global_position
	for i in range(punti.size() - 1, indice, -1):
		var spostamento: Vector2 = punti[i] - centro
		if spostamento.length() < 0.1:
			continue
		if not test_move(global_transform, spostamento):
			percorso_letto._indice_punto = i
			return


func orienta_da_percorso() -> void:
	fluidifica_percorso()
	var verso: Vector2 = percorso_letto.prossimo_verso()
	if verso.length() > 0.01:
		direzione = verso.normalized()
		orienta_prigioniero()
		prigioniero.play(&"default")


func fermati(secondi: float) -> void:
	stato = Stato.PAUSA
	direzione = Vector2.ZERO
	tempo = secondi
	prigioniero.stop()
	prigioniero.frame = 0


func osserva_sbarre() -> void:
	stato = Stato.OSSERVA
	tempo = rng.randf_range(3.0, 6.0)
	prigioniero.stop()
	prigioniero.frame = 0


func orienta_prigioniero() -> void:
	prigioniero.rotation = direzione.angle() + PI / 2.0
