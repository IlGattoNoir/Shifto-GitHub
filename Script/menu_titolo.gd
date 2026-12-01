extends CanvasLayer

const TITOLO = preload("res://Monitor/Titolo.png")
const CARTA = preload("res://Monitor/documento.png")

@export var musica_titolo: AudioStreamPlayer

@onready var regista: Node = $"../Regista_Fughe"
@onready var rapporto: Node = $"../Sistema_Rapporto"
@onready var sonno: Node = $"../indicatore_sonno"
@onready var b: Node = $"../Sabotaggio_B"
@onready var sveglia: Node = $"../Sveglia"

var pannello: ColorRect
var tela: Control
var foglio: Control

var nuovo: Button
var continua: Button
var inizia: Button

var partita_iniziata: bool = false

var font_pixel: Font


func _ready() -> void:

	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 90

	if musica_titolo == null:
		musica_titolo = get_node_or_null(
			"../Musica_Titolo"
		) as AudioStreamPlayer

	if is_instance_valid(musica_titolo):

		musica_titolo.process_mode = Node.PROCESS_MODE_ALWAYS

		musica_titolo.finished.connect(
			ripeti_musica
		)

	crea_font()
	crea_menu()
	crea_documento()

	mostra_menu()

	if get_tree().has_meta("shifto_start_now"):

		get_tree().remove_meta("shifto_start_now")

		mostra_istruzioni()


func crea_font() -> void:
	# Font integrato nel motore: nessuna dipendenza dal sistema operativo.
	font_pixel = ThemeDB.fallback_font


func crea_menu() -> void:

	pannello = ColorRect.new()

	pannello.color = Color(0.055, 0.035, 0.055)

	pannello.mouse_filter = Control.MOUSE_FILTER_STOP

	add_child(pannello)

	pannello.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	tela = Control.new()

	pannello.add_child(tela)

	tela.set_anchors_and_offsets_preset(
		Control.PRESET_CENTER
	)

	tela.offset_left = -638.0
	tela.offset_right = 638.0
	tela.offset_top = -339.0
	tela.offset_bottom = 339.0

	var immagine := TextureRect.new()

	immagine.texture = TITOLO

	immagine.texture_filter = (
		CanvasItem.TEXTURE_FILTER_NEAREST
	)

	immagine.mouse_filter = Control.MOUSE_FILTER_IGNORE

	tela.add_child(immagine)

	immagine.size = Vector2(1276, 678)

	nuovo = crea_pulsante(
		tela,
		Rect2(505, 402, 280, 49),
		"New Game"
	)

	continua = crea_pulsante(
		tela,
		Rect2(505, 459, 280, 49),
		"Continue"
	)

	nuovo.pressed.connect(nuova_partita)
	continua.pressed.connect(riprendi)

	var esci := crea_pulsante(
		tela,
		Rect2(505, 516, 280, 49),
		"Exit"
	)
	esci.text = "EXIT"
	esci.add_theme_font_override("font", font_pixel)
	esci.add_theme_font_size_override("font_size", 32)
	esci.add_theme_color_override("font_color", Color(0.57, 0.57, 0.57))
	esci.add_theme_color_override("font_hover_color", Color(0.1, 0.9, 0.7))
	esci.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	esci.pressed.connect(chiudi_gioco)

	var nota := Label.new()

	nota.text = "ESC: pause / resume"

	nota.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_CENTER
	)

	nota.add_theme_color_override(
		"font_color",
		Color(0.65, 0.65, 0.65)
	)

	nota.add_theme_font_size_override(
		"font_size", 15
	)

	nota.mouse_filter = Control.MOUSE_FILTER_IGNORE

	tela.add_child(nota)

	nota.position = Vector2(0, 610)
	nota.size = Vector2(1276, 30)


func crea_pulsante(
	genitore: Control,
	rett: Rect2,
	nome: String
) -> Button:

	var pulsante := Button.new()

	pulsante.name = nome.replace(" ", "_")

	pulsante.tooltip_text = nome

	pulsante.mouse_default_cursor_shape = (
		Control.CURSOR_POINTING_HAND
	)

	var normale := StyleBoxEmpty.new()

	var evidenza := StyleBoxFlat.new()

	evidenza.bg_color = Color(0.0, 0.8, 0.65, 0.10)

	evidenza.border_color = Color(0.1, 0.8, 0.65, 0.85)

	evidenza.set_border_width_all(2)

	var disabilitato := StyleBoxFlat.new()

	disabilitato.bg_color = Color(0.03, 0.02, 0.03, 0.66)

	pulsante.add_theme_stylebox_override(
		"normal", normale
	)

	pulsante.add_theme_stylebox_override(
		"hover", evidenza
	)

	pulsante.add_theme_stylebox_override(
		"pressed", evidenza
	)

	pulsante.add_theme_stylebox_override(
		"focus", evidenza
	)

	pulsante.add_theme_stylebox_override(
		"disabled", disabilitato
	)

	genitore.add_child(pulsante)

	pulsante.position = rett.position
	pulsante.size = rett.size

	return pulsante


func crea_documento() -> void:

	foglio = Control.new()

	pannello.add_child(foglio)

	foglio.set_anchors_and_offsets_preset(
		Control.PRESET_CENTER
	)

	foglio.offset_left = -240.0
	foglio.offset_right = 240.0
	foglio.offset_top = -300.0
	foglio.offset_bottom = 300.0

	foglio.texture_filter = (
		CanvasItem.TEXTURE_FILTER_NEAREST
	)

	var carta := TextureRect.new()

	carta.texture = CARTA

	carta.mouse_filter = Control.MOUSE_FILTER_IGNORE

	foglio.add_child(carta)

	carta.position = Vector2.ZERO
	carta.size = Vector2(480, 600)

	etichetta(
		"WELCOME, EMPLOYEE",
		Rect2(20, 148, 440, 26),
		22,
		true
	)

	etichetta(
		"PRISON Xn11011000",
		Rect2(20, 175, 440, 22),
		16,
		true
	)

	# Ogni riga ha un proprio spazio: niente sovrapposizioni al pulsante.
	var righe: Array[String] = [
		"Watch all 11 cameras. Keep at least one",
		"inmate inside until your shift ends.",
		"",
		"LEFT CLICK: Zoom in / out.",
		"SHIFT: Slap yourself awake.",
		"COFFEE: Restore alertness. Only 5 cups!",
		"RADIO: Left click to tune, right click off.",
		"CLOCK: Set an alarm and take a nap.",
		"ESC: Pause / resume.",
		"",
		"Press EMERGENCY if you suspect an escape.",
		"Report the inmate, cause, route in order",
		"and capture location, or Not captured.",
		"3 escapes or 3 warnings: FIRED.",
		"Wrong reports and false alarms earn warnings.",
		"",
		"Fatigue drains alertness. Radio reduces stress.",
		"Too much stress may deceive your senses.",
		"Mind your coffee supply.",
		"If you fall asleep, who knows what might happen?"
	]

	var y: float = 205.0
	for riga in righe:
		if riga.is_empty():
			y += 8.0
			continue
		etichetta(riga, Rect2(20, y, 440, 18), 14, true)
		y += 17.0

	inizia = Button.new()

	inizia.text = "BEGIN SHIFT"
	inizia.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	inizia.add_theme_font_override(
		"font", font_pixel
	)

	inizia.add_theme_font_size_override(
		"font_size", 17
	)

	inizia.mouse_default_cursor_shape = (
		Control.CURSOR_POINTING_HAND
	)

	var stile := StyleBoxFlat.new()

	stile.bg_color = Color(0.22, 0.28, 0.17)

	stile.border_color = Color(0.12, 0.15, 0.09)

	stile.set_border_width_all(2)

	inizia.add_theme_stylebox_override(
		"normal", stile
	)

	foglio.add_child(inizia)

	inizia.position = Vector2(105, 553)
	inizia.size = Vector2(270, 32)

	inizia.pressed.connect(inizia_turno)

	foglio.hide()


func etichetta(
	testo: String,
	area: Rect2,
	punti: int,
	centro: bool
) -> Label:

	var l := Label.new()

	l.text = testo
	l.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	l.add_theme_font_override(
		"font", font_pixel
	)

	l.add_theme_font_size_override(
		"font_size", punti
	)

	l.add_theme_color_override(
		"font_color",
		Color(0.10, 0.12, 0.07)
	)

	l.mouse_filter = Control.MOUSE_FILTER_IGNORE

	if centro:

		l.horizontal_alignment = (
			HORIZONTAL_ALIGNMENT_CENTER
		)

	foglio.add_child(l)

	l.position = area.position
	l.size = area.size

	return l


func mostra_menu() -> void:

	get_tree().paused = true

	foglio.hide()
	tela.show()
	pannello.show()

	continua.disabled = not partita_iniziata

	avvia_musica()

	if partita_iniziata:

		continua.grab_focus()

	else:

		nuovo.grab_focus()


func mostra_istruzioni() -> void:

	get_tree().paused = true

	tela.hide()
	pannello.show()
	foglio.show()

	avvia_musica()

	inizia.grab_focus()


func nuova_partita() -> void:

	if not partita_iniziata:

		mostra_istruzioni()

		return

	get_tree().set_meta("shifto_start_now", true)

	ferma_musica()

	get_tree().paused = false

	get_tree().reload_current_scene()


func inizia_turno() -> void:

	partita_iniziata = true

	riprendi()


func riprendi() -> void:

	if not partita_iniziata:
		return

	ferma_musica()

	foglio.hide()
	pannello.hide()

	get_tree().paused = false


func avvia_musica() -> void:

	if not is_instance_valid(musica_titolo):
		return

	if musica_titolo.stream == null:
		return

	musica_titolo.stream_paused = false

	if not musica_titolo.playing:

		musica_titolo.play()


func ferma_musica() -> void:

	if is_instance_valid(musica_titolo):

		musica_titolo.stop()


func ripeti_musica() -> void:

	if pannello.visible:

		avvia_musica()


func _input(event: InputEvent) -> void:

	if not (
		event is InputEventKey
		and event.pressed
		and not event.echo
		and event.keycode == KEY_ESCAPE
	):
		return

	if bool(regista.get("partita_finita")):
		return

	if pannello.visible:

		if foglio.visible:

			get_viewport().set_input_as_handled()

			mostra_menu()

			return

		if partita_iniziata:

			get_viewport().set_input_as_handled()

			riprendi()

		return

	if (
		get_tree().paused
		or bool(rapporto.get("modulo_aperto"))
		or bool(rapporto.get("intervento_fx"))
		or bool(sonno.get("svenuto"))
		or bool(b.get("preparando"))
	):
		return

	var popup := sveglia.get("menu") as PopupMenu

	if popup != null and popup.visible:
		return

	get_viewport().set_input_as_handled()

	mostra_menu()


func chiudi_gioco() -> void:
	ferma_musica()
	get_tree().quit()
