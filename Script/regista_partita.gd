extends "res://Script/regista_fughe.gd"

@export var durata_turno_minuti: float = 12.0
@export var massimo_ammonizioni: int = 3
@export var numero_detenuti: int = 3
@export var penalita_evasione: float = 30.0

@onready var stress_hud: Node = $"../indicatore_stress"

var evasi: Array[String] = []

var rapporto_pendente: String = ""
var registro_pendente: Array[String] = []

var partita_finita: bool = false
var tempo_rimanente: float = 0.0
var avviso_evasione: Panel
var testo_avviso_evasione: Label

# Intervalli minimi in tempo reale di turno, non orari obbligatori.
var prossima_fuga_non_prima: float = 25.0
var pannello_aiuto: Panel
var testo_aiuto: Label
var ultimo_hud: int = -1
var attesa_hud: float = 0.0
@onready var hud_lucidita: AnimatedSprite2D = $"../indicatore_sonno"
@onready var hud_fatica: AnimatedSprite2D = $"../indicatore_stanchezza"
@onready var hud_stress: AnimatedSprite2D = $"../indicatore_stress"

# REGIA GLOBALE: gli indizi non sono evasioni e non toccano il registro.
@export var intervallo_indizi_min: float = 5.0
@export var intervallo_indizi_max: float = 9.0
@export var quiete_min: float = 24.0
@export var quiete_max: float = 36.0
@onready var pri_c_globale: CharacterBody2D = $"../Monitor/Interno_Celle/Pri_C"
@onready var piedi_b_globale: CanvasItem = $"../Monitor/Interno_Celle/piedi_B"
@onready var piedi_c_globale: CanvasItem = $"../Monitor/Interno_Celle/piedi_C"
var tempo_globale: float = 0.0
var prossimo_indizio: float = 0.0
var prossima_richiesta: float = 0.0
var ultimo_nascosto: String = ""
var visibilita_precedente: Dictionary = {}
var guardia_dormiva: bool = false


func indizi_bloccati() -> bool:
	return partita_finita or get_tree().paused or bool(rapporto.get("modulo_aperto")) or bool(rapporto.get("intervento_fx"))


func numero_nascosti() -> int:
	var totale: int = 0
	for sprite in [piedi, piedi_b_globale, piedi_c_globale]:
		if sprite.visible:
			totale += 1
	return totale


func segnala_indizio() -> void:
	prossimo_indizio = maxf(prossimo_indizio, tempo_globale + intervallo_indizi_polish())
	prossima_richiesta = tempo_globale + intervallo_quiete_polish()


func autorizza_nascondiglio(nome: String) -> bool:
	if indizi_bloccati() or evasi.has(nome):
		return false
	# La strategia reale di A non dipende dal timer dei falsi indizi.
	var strategia_a: bool = nome == "A" and prossimo == "A" and trucco_a == NASCONDIGLIO and attesa <= 0.0 and not bool(evasione.get("evasione_in_corso"))
	if not strategia_a:
		if tempo_globale < prossimo_indizio or numero_nascosti() >= 2:
			return false
		# Non mandare al letto un detenuto gia' pronto per la sua vera fuga.
		if nome == prossimo and attesa <= 0.0 and not bool(evasione.get("evasione_in_corso")) and rapporto_pendente == "":
			return false
	# Prenota una breve finestra prima dell'arrivo al letto; nessun teletrasporto.
	prossimo_indizio = maxf(prossimo_indizio, tempo_globale + intervallo_indizi_polish())
	return true


func autorizza_sonno_guardia() -> bool:
	if indizi_bloccati():
		return false
	# La ronda si assopisce durante una sosta, non a meta' camminata.
	if not guardia.visible or float(guardia.get("durata_sosta")) <= 0.0:
		return false
	# Una vera occasione per A ha precedenza su una tregua ambientale.
	if prossimo == "A" and trucco_a == GUARDIA_DORME and attesa <= 0.0 and rapporto_pendente == "":
		return true
	return tempo_globale >= prossimo_indizio


func autorizza_allucinazione(visiva: bool, stress: float) -> bool:
	if indizi_bloccati() or bool(sonno.get("svenuto")):
		return false
	if visiva:
		return not bool(evasione.get("evasione_in_corso")) and not bool(b.get("preparando")) and tempo_globale >= prossimo_indizio
	# A stress medio/alto i rumori devono poter disturbare anche una vera fuga.
	return stress >= 50.0 or tempo_globale >= prossimo_indizio


func segnala_allucinazione(visiva: bool) -> void:
	if visiva:
		segnala_indizio()
	else:
		# Non ritardare la prossima risata al 50% per colpa di un nascondiglio.
		prossimo_indizio = maxf(prossimo_indizio, tempo_globale + randf_range(2.0, 4.0))
		prossima_richiesta = tempo_globale + intervallo_quiete_polish()


func aggiorna_regia_globale(delta: float) -> void:
	if indizi_bloccati():
		return
	tempo_globale += delta
	var sprite_per_nome: Dictionary = {"A": piedi, "B": piedi_b_globale, "C": piedi_c_globale}
	for nome in ["A", "B", "C"]:
		var sprite: CanvasItem = sprite_per_nome[nome]
		if sprite.visible and not bool(visibilita_precedente.get(nome, false)):
			ultimo_nascosto = nome
			segnala_indizio()
		visibilita_precedente[nome] = sprite.visible
	if dorme.visible and not guardia_dormiva:
		segnala_indizio()
	guardia_dormiva = dorme.visible
	# Una lunga quiete puo' anticipare il prossimo indizio fisico, ma solo
	# quando il detenuto e' libero di scegliere; non forza stati o animazioni.
	if tempo_globale < prossima_richiesta or tempo_globale < prossimo_indizio:
		return
	if numero_nascosti() >= 2 or bool(b.get("preparando")):
		return
	var detenuti: Dictionary = {"A": pri_a, "B": pri_b, "C": pri_c_globale}
	var candidati: Array[String] = []
	for nome in ["A", "B", "C"]:
		if evasi.has(nome) or nome == prossimo:
			continue
		var detenuto: CharacterBody2D = detenuti[nome]
		if not detenuto.is_physics_processing() or int(detenuto.get("stato")) not in [0, 1, 2, 3]:
			continue
		if nome != "A" and not bool(detenuto.get("letto_pronto")):
			continue
		candidati.append(nome)
	if candidati.size() > 1:
		candidati.erase(ultimo_nascosto)
	if candidati.is_empty():
		prossima_richiesta = tempo_globale + randf_range(3.0, 6.0)
		return
	var nome_scelto: String = candidati.pick_random()
	var scelto: CharacterBody2D = detenuti[nome_scelto]
	scelto.set("attesa_nascondiglio", minf(float(scelto.get("attesa_nascondiglio")), randf_range(0.0, 3.0)))
	prossima_richiesta = tempo_globale + intervallo_quiete_polish()



# Avviso di sicurezza reale: non rivela il detenuto o il percorso.
func crea_avviso_evasione() -> void:
	var livello := CanvasLayer.new()
	livello.layer = 10
	add_child(livello)
	avviso_evasione = Panel.new()
	avviso_evasione.mouse_filter = Control.MOUSE_FILTER_IGNORE
	livello.add_child(avviso_evasione)
	avviso_evasione.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	avviso_evasione.offset_left = -250.0
	avviso_evasione.offset_right = 250.0
	avviso_evasione.offset_top = 5.0
	avviso_evasione.offset_bottom = 37.0
	var stile := StyleBoxFlat.new()
	stile.bg_color = Color(0.13, 0.025, 0.025, 0.94)
	stile.border_color = Color(0.77, 0.20, 0.16)
	stile.set_border_width_all(1)
	avviso_evasione.add_theme_stylebox_override("panel", stile)
	testo_avviso_evasione = Label.new()
	testo_avviso_evasione.text = "ESCAPE DETECTED — REPORT REQUIRED"
	testo_avviso_evasione.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	testo_avviso_evasione.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	testo_avviso_evasione.add_theme_font_size_override("font_size", 18)
	testo_avviso_evasione.add_theme_color_override("font_color", Color(1.0, 0.76, 0.68))
	testo_avviso_evasione.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avviso_evasione.add_child(testo_avviso_evasione)
	testo_avviso_evasione.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	avviso_evasione.hide()


func aggiorna_avviso_evasione() -> void:
	if not is_instance_valid(avviso_evasione):
		return
	avviso_evasione.visible = (rapporto_pendente != "" and not partita_finita and not bool(sonno.get("svenuto")) and not bool(rapporto.get("modulo_aperto")) and not bool(rapporto.get("intervento_fx")))


func mantieni_cella_vuota(nome: String) -> void:
	# Il corpo, le animazioni esterne e i piedi non devono ricomparire.
	# Non toccare la cella degli altri detenuti o le false teste sui monitor.
	var celle: Node = get_node("../Monitor/Interno_Celle")
	var corpo := celle.get_node_or_null(NodePath("Pri_" + nome)) as CharacterBody2D
	if is_instance_valid(corpo):
		corpo.velocity = Vector2.ZERO
		corpo.set_physics_process(false)
		corpo.set_process(false)
		evasione.call("ferma_sprite_audio", corpo)
		corpo.hide()
		corpo.process_mode = Node.PROCESS_MODE_DISABLED
		var forma := corpo.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if is_instance_valid(forma):
			forma.set_deferred("disabled", true)
	var nome_piedi: String = "piedi" if nome == "A" else "piedi_" + nome
	for percorso in ["Pipi_" + nome, "Prig" + nome + "_Letto", nome_piedi]:
		var sprite := celle.get_node_or_null(NodePath(percorso)) as CanvasItem
		if is_instance_valid(sprite):
			if sprite is AnimatedSprite2D:
				(sprite as AnimatedSprite2D).stop()
			sprite.hide()


func _ready() -> void:
	tempo_rimanente = durata_turno_minuti * 60.0
	prossima_richiesta = intervallo_quiete_polish()

	super._ready()
	crea_avviso_evasione()
	crea_aiuto_hud()

	evasione.connect(
		"evasione_riuscita",
		registra_evasione
	)



func scegli_prossimo() -> void:

	var candidati: Array[String] = ["A", "B", "C"]

	# Tutti e tre i detenuti sono disponibili.

	for detenuto in evasi:
		candidati.erase(detenuto)

	# Evita ripetizioni, salvo quando rimane
	# un solo prigioniero disponibile.
	if candidati.size() > 1:
		candidati.erase(ultimo_prigioniero)

	prossimo = ""
	trucco_a = -1

	# All'inizio piu' tempo per imparare; poi occasioni piu' frequenti.
	var fase: int = fase_turno()
	var moltiplicatori: Array[float] = [1.65, 1.35, 1.10, 0.90]
	var tregue: Array[float] = [45.0, 35.0, 25.0, 15.0]
	attesa = randf_range(attesa_min, attesa_max) * moltiplicatori[fase]
	var trascorso: float = tempo_trascorso()
	var primo_limite: float = 25.0
	if evasi.size() == 1:
		primo_limite = 150.0
	elif evasi.size() >= 2:
		primo_limite = 300.0
	# Mai tre evasioni nei primissimi minuti. Le catture non contano come evasi.
	prossima_fuga_non_prima = maxf(primo_limite, trascorso + tregue[fase])
	attesa_occasione = 0.0

	nascondiglio_valutato = false
	tenta_dal_letto = false
	attesa_nascosto = 0.0

	if not evasi.has("A"):
		pri_a.set(
			"probabilita_nascondiglio",
			probabilita_originale
		)

	if candidati.is_empty():
		return

	prossimo = candidati.pick_random()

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

	aggiorna_avviso_evasione()
	aggiorna_aiuto_hud(delta)
	if partita_finita:
		return

	tempo_rimanente = maxf(
		0.0,
		tempo_rimanente - delta
	)

	if verifica_sconfitta():
		return

	aggiorna_regia_globale(delta)

	# Il rapporto sull'evasione deve essere compilato
	# prima di avviare un nuovo tentativo.
	if rapporto_pendente != "":
		return

	# Aspetta la fine dell'eventuale fuga gia' iniziata.
	if tempo_rimanente <= 0.0:

		if bool(evasione.get("evasione_in_corso")):
			return

		if bool(b.get("preparando")):
			return

		if bool(rapporto.get("modulo_aperto")):
			return

		if bool(rapporto.get("intervento_fx")):
			return

		termina_partita(true, "SHIFT COMPLETED")
		return

	if prossimo == "":
		return

	# Le fughe gia' in corso non vengono mai interrotte dalle finestre.
	if not bool(evasione.get("evasione_in_corso")) and not fuga_osservata and not bool(b.get("preparando")):
		if tempo_trascorso() < prossima_fuga_non_prima:
			return
	# Il regista originale continua a valutare radio, sonno e condizioni.
	super._process(delta)


func registra_evasione(prigioniero: String) -> void:

	if partita_finita:
		return

	if evasi.has(prigioniero):
		return

	evasi.append(prigioniero)
	mantieni_cella_vuota(prigioniero)

	rapporto_pendente = prigioniero
	aggiorna_avviso_evasione()

	registro_pendente.clear()
	registro_pendente.assign(
		evasione.get("registro_eventi")
	)

	ultimo_prigioniero = prigioniero

	if prigioniero == "A":
		ultimo_trucco_a = trucco_a

	# Evita di applicare due volte i +30 stress
	# se lo script stress e' gia' collegato.
	var penalita_gia_collegata: bool = false

	if stress_hud.has_method("penalita_evasione"):

		var callback := Callable(
			stress_hud,
			"penalita_evasione"
		)

		penalita_gia_collegata = evasione.is_connected(
			"evasione_riuscita",
			callback
		)

	if not penalita_gia_collegata:
		stress_hud.call(
			"aggiungi_stress",
			penalita_evasione
		)


	verifica_sconfitta()


func rapporto_chiuso(
	prigioniero: String,
	era_evasione: bool,
	era_arresto: bool
) -> void:

	if partita_finita:
		return

	if era_evasione:

		# L'evaso rimane nascosto definitivamente.
		if prigioniero == "B":

			b.call("ripristina_monitor")

			b.set(
				"seriale",
				int(b.get("seriale")) + 1
			)

			b.set("attivo", false)
			b.set("preparando", false)

			b.call("sblocca_evasione_a")

		if prigioniero == "C":
			get_node("../Evasione_C").call("consolida_evasione")

		# Invalida eventuali vecchie sequenze.
		evasione.set(
			"generazione",
			int(evasione.get("generazione")) + 1
		)

		evasione.set("evasione_in_corso", false)
		evasione.set("evaso", false)
		evasione.set("catturato", false)
		evasione.set("zona_fuga", "")

		# Ripristina la guardia, NON il prigioniero.
		ripristina_guardia()

		mantieni_cella_vuota(prigioniero)
		rapporto_pendente = ""
		aggiorna_avviso_evasione()
		registro_pendente.clear()


	if era_arresto or era_evasione:

		ultimo_prigioniero = prigioniero

		if prigioniero == "A":
			ultimo_trucco_a = trucco_a

		fuga_osservata = false

		scegli_prossimo()

	if verifica_sconfitta():
		return

	if tempo_rimanente <= 0.0:
		if not bool(evasione.get("evasione_in_corso")):
			if rapporto_pendente == "":
				termina_partita(true, "SHIFT COMPLETED")


func ripristina_guardia() -> void:

	var terra: CanvasItem = evasione.get("guardia_terra")

	if is_instance_valid(terra):
		terra.hide()

	dorme.stop()
	dorme.hide()

	guardia.show()
	guardia.set_process(true)

	rapporto.set("guardia_addormentata", false)

	rapporto.set(
		"attesa",
		randf_range(
			float(rapporto.get("attesa_sonno_min")),
			float(rapporto.get("attesa_sonno_max"))
		)
	)


func verifica_sconfitta() -> bool:

	if evasi.size() >= numero_detenuti:
		termina_partita(
			false,
			"ALL PRISONERS ESCAPED"
		)
		return true

	if int(rapporto.get("ammonizioni")) >= massimo_ammonizioni:
		termina_partita(
			false,
			"TOO MANY DISCIPLINARY WARNINGS"
		)
		return true

	return false


func termina_partita(vittoria: bool, motivo: String) -> void:
	if partita_finita:
		return
	partita_finita = true
	if is_instance_valid(pannello_aiuto):
		pannello_aiuto.hide()
	aggiorna_avviso_evasione()
	get_tree().paused = true
	var finale := preload("res://Script/finale_documento.gd").new()
	add_child(finale)
	finale.presenta(vittoria, motivo, numero_detenuti - evasi.size(), numero_detenuti, int(rapporto.get("ammonizioni")), massimo_ammonizioni, rapporto)


func tempo_trascorso() -> float:
	return maxf(0.0, durata_turno_minuti * 60.0 - tempo_rimanente)


func fase_turno() -> int:
	var progresso: float = tempo_trascorso() / maxf(1.0, durata_turno_minuti * 60.0)
	if progresso < 2.0 / 12.0:
		return 0
	if progresso < 5.0 / 12.0:
		return 1
	if progresso < 9.0 / 12.0:
		return 2
	return 3


func intervallo_indizi_polish() -> float:
	var fattori: Array[float] = [1.15, 1.0, 0.90, 0.80]
	return randf_range(intervallo_indizi_min, intervallo_indizi_max) * fattori[fase_turno()]


func intervallo_quiete_polish() -> float:
	var fattori: Array[float] = [1.0, 0.95, 0.85, 0.75]
	return randf_range(quiete_min, quiete_max) * fattori[fase_turno()]


func crea_aiuto_hud() -> void:
	var livello := CanvasLayer.new()
	livello.layer = 11
	add_child(livello)
	pannello_aiuto = Panel.new()
	pannello_aiuto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	livello.add_child(pannello_aiuto)
	pannello_aiuto.size = Vector2(335, 68)
	var stile := StyleBoxFlat.new()
	stile.bg_color = Color(0.045, 0.065, 0.055, 0.96)
	stile.border_color = Color(0.53, 0.62, 0.43)
	stile.set_border_width_all(1)
	pannello_aiuto.add_theme_stylebox_override("panel", stile)
	testo_aiuto = Label.new()
	testo_aiuto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var font_pixel := SystemFont.new()
	font_pixel.font_names = PackedStringArray(["Consolas", "DejaVu Sans Mono", "monospace"])
	font_pixel.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	font_pixel.oversampling = 1.0
	font_pixel.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	testo_aiuto.add_theme_font_override("font", font_pixel)
	testo_aiuto.add_theme_font_size_override("font_size", 14)
	testo_aiuto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	testo_aiuto.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	testo_aiuto.add_theme_color_override("font_color", Color(0.90, 0.94, 0.79))
	pannello_aiuto.add_child(testo_aiuto)
	testo_aiuto.position = Vector2(8, 4)
	testo_aiuto.size = Vector2(319, 60)
	pannello_aiuto.hide()


func aggiorna_aiuto_hud(delta: float) -> void:
	if not is_instance_valid(pannello_aiuto):
		return
	if indizi_bloccati() or bool(sonno.get("svenuto")):
		pannello_aiuto.hide()
		ultimo_hud = -1
		attesa_hud = 0.0
		return
	var indice: int = -1
	var sprites: Array[AnimatedSprite2D] = [hud_lucidita, hud_fatica, hud_stress]
	for i in range(sprites.size()):
		var sprite: AnimatedSprite2D = sprites[i]
		# I tre asset HUB hanno frame 32x24; la grafica opaca occupa
		# le righe 1..16. Evita l'area trasparente e le sovrapposizioni.
		var locale: Vector2 = sprite.to_local(sprite.get_global_mouse_position()) - sprite.offset
		if sprite.centered:
			locale += Vector2(16, 12)
		if sprite.is_visible_in_tree() and Rect2(0, 1, 32, 16).has_point(locale):
			indice = i
			break
	if indice != ultimo_hud:
		ultimo_hud = indice
		attesa_hud = 0.0
		pannello_aiuto.hide()
	if indice < 0:
		return
	attesa_hud += delta
	if attesa_hud < 0.35:
		return
	match indice:
		0:
			var valore: float = float(hud_lucidita.get("livello"))
			var consiglio: String = "Low alertness! Press SHIFT." if valore < 30.0 else "SHIFT or coffee restores alertness."
			testo_aiuto.text = "SLP / ALERTNESS: %d%%\n%s\nCoffee left: %d / 5" % [roundi(valore), consiglio, int(hud_lucidita.get("caffe_rimasti"))]
		1:
			testo_aiuto.text = "TIRE / FATIGUE: %d%%\nFatigue drains alertness faster.\nA nap reduces fatigue." % roundi(float(hud_fatica.get("stanchezza")))
		2:
			testo_aiuto.text = "STR / STRESS: %d%%\nHigh stress may deceive your senses.\nThe radio helps reduce stress." % roundi(float(hud_stress.get("stress")))
	# Aggancio al riquadro visibile dell'HUD, non al mouse.
	var hud: AnimatedSprite2D = sprites[indice]
	var origine: Vector2 = hud.offset
	if hud.centered:
		origine -= Vector2(16, 12)
	var trasformazione: Transform2D = hud.get_global_transform_with_canvas()
	var bounds := Rect2(trasformazione * (origine + Vector2(0, 1)), Vector2.ZERO)
	for angolo: Vector2 in [Vector2(32, 1), Vector2(0, 17), Vector2(32, 17)]:
		bounds = bounds.expand(trasformazione * (origine + angolo))
	# Adatta la larghezza e altezza al testo effettivo, anche con font di fallback.
	var minimo: Vector2 = testo_aiuto.get_minimum_size()
	pannello_aiuto.size = Vector2(maxf(335.0, minimo.x + 16.0), maxf(68.0, minimo.y + 8.0))
	testo_aiuto.size = pannello_aiuto.size - Vector2(16, 8)
	var spazio: Vector2 = get_viewport().get_visible_rect().size
	var x: float = bounds.end.x + 12.0
	if x + pannello_aiuto.size.x > spazio.x:
		x = bounds.position.x - pannello_aiuto.size.x - 12.0
	var y: float = bounds.get_center().y - pannello_aiuto.size.y * 0.5
	pannello_aiuto.position = Vector2(roundf(clampf(x, 0.0, maxf(0.0, spazio.x - pannello_aiuto.size.x))), roundf(clampf(y, 0.0, maxf(0.0, spazio.y - pannello_aiuto.size.y))))
	pannello_aiuto.show()
