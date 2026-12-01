extends CanvasLayer

@export var sonno_automatico: bool = true
@export var attesa_sonno_min: float = 8.0
@export var attesa_sonno_max: float = 20.0
@export var durata_sonno_min: float = 8.0
@export var durata_sonno_max: float = 14.0
@export var suono_carta: AudioStream
@export var suono_timbro: AudioStream

const CARTA = preload("res://Monitor/documento.png")
const INCHIOSTRO = Color(0.13, 0.15, 0.11)
const TAPPE = ["Corner", "Storage room", "Ventilation", "Exit", "Lockers", "Corridor"]

@onready var guardia: AnimatedSprite2D = $"../Monitor/Entrate_Progione/Guardia"
@onready var dorme: AnimatedSprite2D = $"../Monitor/Entrate_Progione/Guardia_Dorme"
@onready var terra: Sprite2D = $"../Monitor/Entrate_Progione/Guardia_Terra"
@onready var evasione: Node = $"../Evasione_A"
@onready var piedi_a: CanvasItem = get_node_or_null("../Monitor/Interno_Celle/piedi") as CanvasItem

var guardia_addormentata: bool = false
var ronda_attiva_prima: bool = true
var ronda_visibile_prima: bool = true
var attesa: float = 0.0
var modulo_aperto: bool = false
var pausa_precedente: bool = false
var consegnato: bool = false
var causa_reale: String = "Guard assaulted"
var rapporto_reale: bool = false
var intervento_fx: bool = false
var arresto_riuscito: bool = false
var prigioniero_reale: String = "A"
var luogo_reale: String = "Ventilation"
var percorso_reale: Array[String] = [
	"Corner", "Storage room", "Ventilation"
]

var ammonizioni: int = 0
var esito_intervento: String = ""

var barre: AnimatedSprite2D
var stato_rapporto: Label
var allarme: AudioStreamPlayer
var chiusura: AudioStreamPlayer
var errore: AudioStreamPlayer

@onready var selezione: Node = $"../Selezione_Emergenza"
@onready var sonno: Node = $"../indicatore_sonno"

var percorso: Array[String] = []
var caselle: Array[CheckBox] = []

var sfondo: ColorRect
var foglio: Control
var accusato: OptionButton
var causa: OptionButton
var cattura: OptionButton
var invia: Button
var chiudi: Button
var timbro: Panel
var testo_timbro: Label
var audio_carta: AudioStreamPlayer
var audio_timbro: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20

	attesa = randf_range(
		attesa_sonno_min,
		attesa_sonno_max
	)

	dorme.hide()
	dorme.stop()

	costruisci_sbarre()
	costruisci_rapporto()

	selezione.connect(
		"intervento_arrivato",
		intervento_reale
	)



func fuga_attiva() -> bool:
	return bool(evasione.get("evasione_in_corso")) or terra.visible


func _process(delta: float) -> void:
	if modulo_aperto or intervento_fx or get_tree().paused:
		return

	if fuga_attiva():
		if terra.visible and guardia_addormentata:
			dorme.stop()
			dorme.hide()
			guardia_addormentata = false
		return

	if is_instance_valid(piedi_a) and piedi_a.visible:
		if guardia_addormentata:
			sveglia_guardia()
		return

	if not sonno_automatico:
		return

	attesa -= delta

	if attesa <= 0.0:
		if guardia_addormentata:
			sveglia_guardia()
		else:
			var regia: Node = get_node_or_null("../Regista_Fughe")
			if regia == null or not regia.has_method("autorizza_sonno_guardia") or bool(regia.call("autorizza_sonno_guardia")):
				addormenta_guardia()
			else:
				attesa = randf_range(2.0, 4.0)


func addormenta_guardia() -> void:
	if fuga_attiva() or guardia_addormentata:
		return

	if is_instance_valid(piedi_a) and piedi_a.visible:
		return

	ronda_attiva_prima = guardia.is_processing()
	ronda_visibile_prima = guardia.visible

	guardia.set_process(false)
	guardia.hide()

	guardia_addormentata = true

	dorme.show()
	dorme.play("default")

	attesa = randf_range(
		durata_sonno_min,
		durata_sonno_max
	)



func sveglia_guardia() -> void:
	dorme.stop()
	dorme.hide()

	guardia_addormentata = false

	if not fuga_attiva():
		guardia.visible = ronda_visibile_prima
		guardia.set_process(ronda_attiva_prima)

	attesa = randf_range(
		attesa_sonno_min,
		attesa_sonno_max
	)



func posiziona(c: Control, x: float, y: float, w: float, h: float) -> void:
	c.position = Vector2(x, y)
	c.size = Vector2(w, h)


func stile_pulsante(colore: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()

	s.bg_color = colore
	s.border_color = Color(0.20, 0.23, 0.16)
	s.set_border_width_all(1)

	s.content_margin_left = 8.0
	s.content_margin_right = 8.0

	return s


func tema_pulsante(b: Button) -> void:
	b.add_theme_font_size_override("font_size", 15)

	b.add_theme_color_override(
		"font_color", Color(0.95, 0.95, 0.82)
	)

	b.add_theme_color_override(
		"font_hover_color", Color.WHITE
	)

	b.add_theme_color_override(
		"font_pressed_color", Color.WHITE
	)

	b.add_theme_stylebox_override(
		"normal",
		stile_pulsante(Color(0.23, 0.28, 0.19))
	)

	b.add_theme_stylebox_override(
		"hover",
		stile_pulsante(Color(0.31, 0.37, 0.23))
	)

	b.add_theme_stylebox_override(
		"pressed",
		stile_pulsante(Color(0.16, 0.20, 0.13))
	)


func etichetta(testo: String, x: float, y: float, w: float, h: float, punti: int, centro: bool = false) -> Label:
	var l := Label.new()

	l.text = testo

	l.add_theme_color_override(
		"font_color", INCHIOSTRO
	)

	l.add_theme_font_size_override(
		"font_size", punti
	)

	l.mouse_filter = Control.MOUSE_FILTER_IGNORE

	if centro:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	foglio.add_child(l)

	posiziona(l, x, y, w, h)

	return l


func menu_opzioni(opzioni: Array[String], x: float, y: float, w: float) -> OptionButton:
	var b := OptionButton.new()

	b.fit_to_longest_item = false

	for voce in opzioni:
		b.add_item(voce)

	b.set_item_disabled(0, true)
	b.select(0)

	tema_pulsante(b)

	foglio.add_child(b)

	posiziona(b, x, y, w, 31)

	return b


func crea_casella(i: int, x: float, y: float) -> void:
	var c := CheckBox.new()

	c.text = TAPPE[i]

	c.add_theme_font_size_override("font_size", 13)

	for stato in [
		"font_color",
		"font_hover_color",
		"font_pressed_color",
		"font_focus_color",
		"font_hover_pressed_color"
	]:
		c.add_theme_color_override(stato, INCHIOSTRO)

	foglio.add_child(c)

	posiziona(c, x, y, 208, 22)

	caselle.append(c)

	c.toggled.connect(tappa_scelta.bind(i))


func tappa_scelta(attiva: bool, i: int) -> void:
	var nome: String = TAPPE[i]

	if attiva and not percorso.has(nome):
		percorso.append(nome)
	elif not attiva:
		percorso.erase(nome)

	for k in range(caselle.size()):
		var indice: int = percorso.find(TAPPE[k])

		caselle[k].text = (
			str(indice + 1) + ". " if indice >= 0 else ""
		) + TAPPE[k]


func costruisci_rapporto() -> void:
	sfondo = ColorRect.new()

	sfondo.name = "Pannello"
	sfondo.color = Color(0.025, 0.035, 0.025, 0.82)
	sfondo.mouse_filter = Control.MOUSE_FILTER_STOP

	add_child(sfondo)

	sfondo.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	stato_rapporto = Label.new()

	stato_rapporto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	stato_rapporto.add_theme_font_size_override(
		"font_size", 19
	)

	stato_rapporto.add_theme_color_override(
		"font_color",
		Color(0.90, 0.90, 0.77)
	)

	stato_rapporto.mouse_filter = Control.MOUSE_FILTER_IGNORE

	sfondo.add_child(stato_rapporto)

	stato_rapporto.set_anchors_and_offsets_preset(
		Control.PRESET_TOP_WIDE
	)

	stato_rapporto.offset_top = 12.0
	stato_rapporto.offset_bottom = 42.0

	foglio = Control.new()

	foglio.name = "Foglio"

	sfondo.add_child(foglio)

	foglio.set_anchors_and_offsets_preset(
		Control.PRESET_CENTER
	)

	foglio.offset_left = -240.0
	foglio.offset_right = 240.0
	foglio.offset_top = -300.0
	foglio.offset_bottom = 300.0

	var carta := TextureRect.new()

	carta.texture = CARTA
	carta.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	carta.mouse_filter = Control.MOUSE_FILTER_IGNORE

	foglio.add_child(carta)

	posiziona(carta, 0, 0, 480, 600)

	etichetta(
		"INCIDENT REPORT",
		22, 151, 436, 32, 25, true
	)

	etichetta(
		"INTERGALACTIC PRISON AUTHORITY",
		22, 182, 436, 21, 12, true
	)

	etichetta(
		"01  ACCUSED PRISONER",
		25, 211, 430, 20, 15
	)

	accusato = menu_opzioni(
		["Select prisoner...", "A", "B", "C", "None"],
		25, 233, 430
	)

	etichetta(
		"02  CAUSE OF INCIDENT",
		25, 272, 430, 20, 15
	)

	causa = menu_opzioni(
		[
			"Select cause...",
			"Guard assaulted",
			"Guard asleep",
			"Camera sabotage",
			"Stealth escape",
			"Not observed",
			"False alarm"
		],
		25, 294, 430
	)

	etichetta(
		"03  ESCAPE ROUTE — SELECT IN ORDER",
		25, 333, 430, 20, 15
	)

	crea_casella(0, 25, 352)
	crea_casella(1, 245, 352)
	crea_casella(2, 25, 374)
	crea_casella(3, 245, 374)
	crea_casella(4, 25, 396)
	crea_casella(5, 245, 396)

	etichetta(
		"04  CAPTURE LOCATION",
		25, 424, 430, 20, 15
	)

	cattura = menu_opzioni(
		[
			"Select location...",
			"Cell B",
			"Cell C",
			"Lockers",
			"Corridor",
			"Triangle",
			"Corner",
			"Storage room",
			"Ventilation",
			"Exit",
			"In transit",
			"Not captured"
		],
		25, 446, 430
	)

	timbro = Panel.new()

	timbro.mouse_filter = Control.MOUSE_FILTER_IGNORE

	foglio.add_child(timbro)

	posiziona(timbro, 235, 484, 210, 50)

	timbro.pivot_offset = Vector2(105, 25)

	testo_timbro = Label.new()

	testo_timbro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	testo_timbro.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	testo_timbro.add_theme_font_size_override(
		"font_size", 25
	)

	testo_timbro.mouse_filter = Control.MOUSE_FILTER_IGNORE

	timbro.add_child(testo_timbro)

	testo_timbro.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	timbro.hide()

	invia = Button.new()
	invia.text = "SUBMIT REPORT"

	tema_pulsante(invia)

	foglio.add_child(invia)

	posiziona(invia, 25, 550, 265, 33)

	invia.pressed.connect(conferma_rapporto)

	chiudi = Button.new()
	chiudi.text = "CLOSE"

	tema_pulsante(chiudi)

	foglio.add_child(chiudi)

	posiziona(chiudi, 302, 550, 153, 33)

	chiudi.pressed.connect(chiudi_rapporto)

	audio_carta = AudioStreamPlayer.new()
	audio_carta.stream = suono_carta

	add_child(audio_carta)

	audio_timbro = AudioStreamPlayer.new()
	audio_timbro.stream = suono_timbro

	add_child(audio_timbro)

	sfondo.hide()



func modulo_pronto() -> bool:
	return (
		is_instance_valid(accusato)
		and is_instance_valid(causa)
		and is_instance_valid(cattura)
	)


func apri_rapporto() -> void:
	if not modulo_pronto():
		push_error("REPORT: menu non inizializzati")
		return

	rapporto_reale = false
	prigioniero_reale = "A"

	causa_reale = "Guard asleep" if guardia_addormentata else "Guard assaulted"

	luogo_reale = "Ventilation"

	percorso_reale.assign([
		"Corner",
		"Storage room",
		"Ventilation"
	])

	pausa_precedente = get_tree().paused

	mostra_modulo()


func mostra_modulo() -> void:
	if not modulo_pronto():
		push_error("REPORT: menu non disponibili")
		return

	consegnato = false

	accusato.select(0)
	causa.select(0)
	cattura.select(0)

	percorso.clear()

	for i in range(caselle.size()):
		caselle[i].set_pressed_no_signal(false)
		caselle[i].text = TAPPE[i]

	timbro.hide()

	blocca_compilazione(false)

	chiudi.disabled = rapporto_reale
	stato_rapporto.visible = rapporto_reale

	stato_rapporto.text = (
		"SECURITY: CAPTURED"
		if arresto_riuscito
		else "SECURITY: NO CAPTURE"
	)

	modulo_aperto = true

	get_tree().paused = true

	sfondo.show()

	if audio_carta.stream != null:
		audio_carta.play()


func blocca_compilazione(blocca: bool) -> void:
	accusato.disabled = blocca
	causa.disabled = blocca
	cattura.disabled = blocca

	for c in caselle:
		c.disabled = blocca

	invia.disabled = blocca


func conferma_rapporto() -> void:
	if consegnato or not modulo_aperto:
		return

	if accusato.selected <= 0 or causa.selected <= 0 or cattura.selected <= 0:
		return

	var corretto: bool = (
		accusato.get_item_text(accusato.selected)
		== prigioniero_reale
	)

	corretto = corretto and (
		causa.get_item_text(causa.selected)
		== causa_reale
	)

	corretto = corretto and (
		cattura.get_item_text(cattura.selected)
		== luogo_reale
	)

	corretto = corretto and percorso == percorso_reale

	consegnato = true

	blocca_compilazione(true)

	chiudi.disabled = false

	if rapporto_reale and (not corretto or not arresto_riuscito):
		ammonizioni += 1

		get_node("../indicatore_stress").call(
			"aggiungi_stress", 10.0
		)

		stato_rapporto.text += (
			"   |   WARNING "
			+ str(ammonizioni)
			+ "/3"
		)


	var colore := (
		Color(0.18, 0.34, 0.18)
		if corretto
		else Color(0.54, 0.15, 0.13)
	)

	var stile := StyleBoxFlat.new()

	stile.bg_color = Color(0, 0, 0, 0)
	stile.border_color = colore
	stile.set_border_width_all(3)

	timbro.add_theme_stylebox_override("panel", stile)

	testo_timbro.text = (
		"APPROVED" if corretto else "REJECTED"
	)

	testo_timbro.add_theme_color_override(
		"font_color", colore
	)

	timbro.rotation_degrees = -9.0
	timbro.scale = Vector2(1.45, 1.45)

	timbro.show()

	var anim := create_tween()

	anim.tween_property(
		timbro,
		"scale",
		Vector2.ONE,
		0.14
	)

	if audio_timbro.stream != null:
		audio_timbro.play()



func chiudi_rapporto() -> void:
	if not modulo_aperto:
		return

	if rapporto_reale and not consegnato:
		return

	sfondo.hide()

	modulo_aperto = false

	if rapporto_reale:
		if arresto_riuscito:
			dorme.stop()
			dorme.hide()

			guardia_addormentata = false

			evasione.call("ripristina_a")

			attesa = randf_range(
				attesa_sonno_min,
				attesa_sonno_max
			)

		await muovi_sbarre(false)

		intervento_fx = false
		rapporto_reale = false
		arresto_riuscito = false

	get_tree().paused = pausa_precedente



func _exit_tree() -> void:
	if (modulo_aperto or intervento_fx) and is_instance_valid(get_tree()):
		get_tree().paused = pausa_precedente


func costruisci_sbarre() -> void:
	barre = AnimatedSprite2D.new()

	barre.name = "Sbarre_Jail"
	barre.centered = false
	barre.position = Vector2.ZERO
	barre.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	var texture: Texture2D = preload(
		"res://Monitor/Jail.png"
	)

	var fotogrammi := SpriteFrames.new()

	fotogrammi.add_animation("chiusura")

	fotogrammi.set_animation_speed(
		"chiusura", 12.0
	)

	fotogrammi.set_animation_loop(
		"chiusura", false
	)

	for i in range(8):
		var atlas := AtlasTexture.new()

		atlas.atlas = texture

		atlas.region = Rect2(
			i * 1280, 0, 1280, 720
		)

		atlas.filter_clip = true

		fotogrammi.add_frame("chiusura", atlas)

	barre.sprite_frames = fotogrammi
	barre.animation = "chiusura"

	add_child(barre)

	barre.hide()

	allarme = crea_audio(
		preload("res://Musica&Sfx/allarme.mp3"),
		-12.0
	)

	chiusura = crea_audio(
		preload("res://Musica&Sfx/cella che chiude.mp3"),
		-10.0
	)

	errore = crea_audio(
		preload("res://Musica&Sfx/risposta errata.mp3"),
		-12.0
	)


func crea_audio(suono: AudioStream, volume: float) -> AudioStreamPlayer:
	var a := AudioStreamPlayer.new()

	a.stream = suono
	a.volume_db = volume

	add_child(a)

	return a


func muovi_sbarre(chiudi_sbarre: bool) -> void:
	barre.stop()

	barre.animation = "chiusura"

	barre.show()

	if chiudi_sbarre:
		barre.set_frame_and_progress(0, 0.0)
		barre.play("chiusura")
	else:
		barre.set_frame_and_progress(7, 1.0)
		barre.play_backwards("chiusura")

	await barre.animation_finished

	if not chiudi_sbarre:
		barre.hide()


func intervento_reale(zona: String) -> void:
	if intervento_fx or modulo_aperto or get_tree().paused:
		return

	if not modulo_pronto():
		push_error("REPORT: impossibile aprire il modulo")
		return

	if bool(sonno.get("svenuto")) or bool(evasione.get("evaso")):
		return

	intervento_fx = true
	rapporto_reale = true

	pausa_precedente = get_tree().paused

	var fuga: bool = bool(
		evasione.get("evasione_in_corso")
	)

	var b: Node = get_node_or_null("../Sabotaggio_B")

	prigioniero_reale = "A" if fuga else "None"

	if fuga and b != null and bool(b.get("attivo")):
		prigioniero_reale = "B"

	var c: Node = get_node_or_null("../Evasione_C")
	if fuga and c != null and bool(c.get("attivo")):
		prigioniero_reale = "C"

	causa_reale = (
		"Guard assaulted" if fuga else "False alarm"
	)

	percorso_reale.clear()

	if fuga:
		var eventi: Array = evasione.get("registro_eventi")

		for evento in eventi:
			match evento:
				"GUARD ASLEEP":
					causa_reale = "Guard asleep"

				"CAMERA SABOTAGE":
					causa_reale = "Camera sabotage"

				"STEALTH ESCAPE":
					causa_reale = "Stealth escape"

				"LOCKERS":
					percorso_reale.append("Lockers")

				"CORRIDOR":
					percorso_reale.append("Corridor")

				"CORNER":
					percorso_reale.append("Corner")

				"STORAGE ROOM - VENT ENTRY":
					percorso_reale.append("Storage room")

				"VENTILATION":
					percorso_reale.append("Ventilation")

				"EXIT":
					percorso_reale.append("Exit")

	var zona_effettiva: String = (
		str(evasione.get("zona_fuga"))
		if zona == "AUTO"
		else zona
	)

	arresto_riuscito = (
		bool(evasione.call("cattura_a", zona))
		if fuga
		else false
	)

	var luoghi := {
		"CELLA_B": "Cell B",
		"CELLA_C": "Cell C",
		"ARMADIETTI": "Lockers",
		"CORRIDOIO": "Corridor",
		"TRIANGOLO": "Triangle",
		"ANGOLO": "Corner",
		"SCATOLE": "Storage room",
		"CONDOTTO": "Ventilation",
		"USCITA": "Exit",
		"TRANSITO": "In transit"
	}

	luogo_reale = (
		str(luoghi.get(zona_effettiva, "Not captured"))
		if arresto_riuscito
		else "Not captured"
	)

	esito_intervento = (
		"CAPTURED" if arresto_riuscito
		else ("INTERCEPTION FAILED" if fuga else "FALSE ALARM")
	)



	get_tree().paused = true

	allarme.play()

	await muovi_sbarre(true)

	allarme.stop()

	if arresto_riuscito:
		chiusura.play()
	else:
		errore.play()

	await get_tree().create_timer(0.65, true).timeout

	mostra_modulo()
