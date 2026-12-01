extends Node

@export var attesa_min: float = 25.0
@export var attesa_max: float = 45.0

@onready var evasione: Node = $"../Evasione_A"
@onready var b: Node = $"../Sabotaggio_B"
@onready var rapporto: Node = $"../Sistema_Rapporto"

@onready var radio: Node = $"../Radio"
@onready var sonno: Node = $"../indicatore_sonno"

@onready var pri_a: CharacterBody2D = $"../Monitor/Interno_Celle/Pri_A"
@onready var pri_b: CharacterBody2D = $"../Monitor/Interno_Celle/Pri_B"

@onready var piedi: CanvasItem = $"../Monitor/Interno_Celle/piedi"

@onready var guardia: AnimatedSprite2D = $"../Monitor/Entrate_Progione/Guardia"
@onready var dorme: AnimatedSprite2D = $"../Monitor/Entrate_Progione/Guardia_Dorme"

const AGGRESSIONE = 0
const GUARDIA_DORME = 1
const NASCONDIGLIO = 2

const STATI_A = [0, 1, 2, 3]
const STATI_B = [1, 3, 8, 13]

var ultimo_prigioniero: String = ""
var ultimo_trucco_a: int = -1

var prossimo: String = ""
var trucco_a: int = -1

var attesa: float = 0.0
var fuga_osservata: bool = false

var probabilita_originale: float = 0.30

var nascondiglio_valutato: bool = false
var tenta_dal_letto: bool = false
var attesa_nascosto: float = 0.0
var attesa_occasione: float = 0.0


func _ready() -> void:
	probabilita_originale = float(
		pri_a.get("probabilita_nascondiglio")
	)

	# Disattiviamo solamente i timer autonomi delle fughe.
	# Animazioni, camminate e funzioni di cattura restano attive.
	evasione.set_process(false)
	b.set_process(false)

	scegli_prossimo()



func scegli_prossimo() -> void:
	var candidati: Array[String] = ["A", "B"]


	candidati.erase(ultimo_prigioniero)

	prossimo = candidati.pick_random()

	attesa = randf_range(attesa_min, attesa_max)
	attesa_occasione = 0.0

	trucco_a = -1

	nascondiglio_valutato = false
	tenta_dal_letto = false
	attesa_nascosto = 0.0

	pri_a.set(
		"probabilita_nascondiglio",
		probabilita_originale
	)

	if prossimo == "A":
		var trucchi: Array[int] = [
			AGGRESSIONE,
			GUARDIA_DORME,
			NASCONDIGLIO
		]

		trucchi.erase(ultimo_trucco_a)

		trucco_a = trucchi.pick_random()

		if trucco_a == NASCONDIGLIO:
			pri_a.set(
				"probabilita_nascondiglio",
				0.65
			)



func _process(delta: float) -> void:

	if bool(evasione.get("evaso")):
		return

	# Una fuga e' gia' in corso.
	if bool(evasione.get("evasione_in_corso")):

		if not fuga_osservata:
			fuga_osservata = true

			if bool(b.get("attivo")):
				ultimo_prigioniero = "B"
			elif bool(get_node("../Evasione_C").get("attivo")):
				ultimo_prigioniero = "C"
			else:
				ultimo_prigioniero = "A"
				ultimo_trucco_a = trucco_a

			pri_a.set(
				"probabilita_nascondiglio",
				probabilita_originale
			)


		return

	# La fuga precedente e' terminata.
	if fuga_osservata:
		fuga_osservata = false
		scegli_prossimo()
		return

	if bool(b.get("preparando")):
		return

	if bool(rapporto.get("intervento_fx")):
		return

	if bool(rapporto.get("modulo_aperto")):
		return

	# A approfitta maggiormente delle distrazioni.
	var ritmo: float = 1.0

	if prossimo == "A":

		if bool(radio.get("accesa")):
			ritmo += 0.35

		if bool(sonno.get("svenuto")):
			ritmo += 0.75

		elif float(sonno.get("livello")) < 30.0:
			ritmo += 0.25

		var ora: int = int(
			Time.get_time_dict_from_system()["hour"]
		)

		if ora >= 22 or ora < 6:
			ritmo += 0.15

	elif prossimo == "B" or prossimo == "C":
		# Anche il sabotatore e il fantasma sfruttano un osservatore distratto.
		if bool(sonno.get("svenuto")):
			ritmo += 0.45 if prossimo == "B" else 0.60
		elif float(sonno.get("livello")) < 30.0:
			ritmo += 0.15 if prossimo == "B" else 0.20
		if prossimo == "C" and bool(radio.get("accesa")):
			ritmo += 0.20

	attesa -= delta * ritmo

	if attesa > 0.0:
		attesa_occasione = 0.0
		return

	attesa_occasione += delta
	if prossimo == "A" and attesa_occasione > 55.0 and not piedi.visible:
		var alternative: Array[int] = [AGGRESSIONE, GUARDIA_DORME, NASCONDIGLIO]
		alternative.erase(trucco_a)
		alternative.erase(ultimo_trucco_a)
		if not alternative.is_empty():
			trucco_a = alternative.pick_random()
			pri_a.set("probabilita_nascondiglio", 0.65 if trucco_a == NASCONDIGLIO else probabilita_originale)
			nascondiglio_valutato = false
			tenta_dal_letto = false
		attesa_occasione = 0.0

	match prossimo:

		"A":
			gestisci_a(delta)

		"B":
			gestisci_b()

		"C":
			get_node("../Evasione_C").call("avvia_fuga")


func gestisci_a(delta: float) -> void:

	var stato: int = int(pri_a.get("stato"))

	match trucco_a:

		AGGRESSIONE:

			# A non attacca mentre e' nascosto.
			if piedi.visible:
				return

			# La guardia deve essere sveglia.
			if dorme.visible or not guardia.visible:
				return

			if stato not in STATI_A:
				return

			if float(guardia.get("durata_sosta")) > 0.0:
				return


			evasione.call("avvia_evasione")

		GUARDIA_DORME:

			if piedi.visible:
				return

			if stato not in STATI_A:
				return

			# Aspetta una vera occasione.
			if not dorme.visible:
				return


			evasione.call("avvia_evasione")

		NASCONDIGLIO:

			gestisci_nascondiglio(delta)


func gestisci_nascondiglio(delta: float) -> void:

	if not piedi.visible:

		nascondiglio_valutato = false
		tenta_dal_letto = false

		# A cerca una nuova occasione per nascondersi.
		if int(pri_a.get("stato")) in STATI_A:
			pri_a.set(
				"attesa_nascondiglio",
				minf(float(pri_a.get("attesa_nascondiglio")), 5.0)
			)

		return

	if not nascondiglio_valutato:

		nascondiglio_valutato = true

		# Non tutti i nascondigli sono vere fughe.
		tenta_dal_letto = randf() < 0.55

		attesa_nascosto = randf_range(3.0, 6.0)

		if tenta_dal_letto:

			pri_a.set(
				"tempo",
				maxf(
					float(pri_a.get("tempo")),
					12.0
				)
			)

	if not tenta_dal_letto:
		return

	# Se la guardia si e' gia' addormentata,
	# A coglie immediatamente l'occasione.
	if dorme.visible:
		fuga_dal_nascondiglio()
		return

	# Aspetta che la guardia arrivi davanti alla cella.
	if guardia.frame != int(guardia.get("frame_cella_a")):
		return

	if not bool(guardia.get("sorveglia_a")):
		return

	attesa_nascosto -= delta

	if attesa_nascosto > 0.0:
		return

	addormenta_guardia_nascondiglio()

	fuga_dal_nascondiglio()


func addormenta_guardia_nascondiglio() -> void:

	if dorme.visible:
		return

	# Eccezione alla regola originale:
	# la guardia si assopisce durante la sorveglianza.
	rapporto.set(
		"ronda_attiva_prima",
		guardia.is_processing()
	)

	rapporto.set(
		"ronda_visibile_prima",
		guardia.visible
	)

	guardia.set_process(false)
	guardia.hide()

	rapporto.set("guardia_addormentata", true)

	dorme.show()
	dorme.play("default")

	rapporto.set(
		"attesa",
		randf_range(
			float(rapporto.get("durata_sonno_min")),
			float(rapporto.get("durata_sonno_max"))
		)
	)



func fuga_dal_nascondiglio() -> void:

	piedi.hide()

	# Posizione sicura per il successivo arresto.
	pri_a.position = pri_a.get("posizione_prima_del_letto")


	evasione.call("avvia_evasione")

	evasione.call("registra_evento", "HID UNDER BED")


func gestisci_b() -> void:

	var stato: int = int(pri_b.get("stato"))

	if stato not in STATI_B:
		return

	if bool(b.get("attivo")):
		return

	if bool(b.get("preparando")):
		return


	# Piccola attesa in caso di preparazione fallita.
	attesa = 1.0

	b.call("avvia_fuga")
