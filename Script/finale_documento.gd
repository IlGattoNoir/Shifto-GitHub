extends CanvasLayer

const CARTA = preload("res://Monitor/documento.png")
const COLPO = preload("res://Musica&Sfx/schiaffo.mp3")
const INCHIOSTRO = Color(0.13, 0.15, 0.11)
var foglio: Control

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100

func presenta(vittoria: bool, motivo: String, rimasti: int, totale: int, avvisi: int, limite: int, rapporto: Node) -> void:
	# Chiudi le stesse sbarre del rapporto, senza aprire un secondo modulo.
	var barre := rapporto.get("barre") as AnimatedSprite2D
	if barre != null:
		if not barre.visible or barre.frame < 7:
			await rapporto.call("muovi_sbarre", true)
	var pannello := ColorRect.new()
	pannello.color = Color(0.025, 0.035, 0.025, 0.90)
	pannello.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(pannello)
	pannello.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	foglio = Control.new()
	pannello.add_child(foglio)
	foglio.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	foglio.offset_left = -240.0
	foglio.offset_right = 240.0
	foglio.offset_top = -300.0
	foglio.offset_bottom = 300.0
	var carta := TextureRect.new()
	carta.texture = CARTA
	carta.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	carta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foglio.add_child(carta)
	carta.size = Vector2(480, 600)
	etichetta("EMPLOYMENT NOTICE", Rect2(20, 150, 440, 34), 25)
	etichetta("INTERGALACTIC PRISON AUTHORITY", Rect2(20, 185, 440, 24), 13)
	var ragione: String = "Shift successfully completed."
	if not vittoria:
		ragione = "All prisoners escaped." if motivo == "ALL PRISONERS ESCAPED" else "Excessive disciplinary violations."
	etichetta(ragione, Rect2(20, 230, 440, 30), 18)
	etichetta("Prisoners remaining: %d / %d\nDisciplinary warnings: %d / %d" % [rimasti, totale, avvisi, limite], Rect2(20, 270, 440, 62), 17)
	var messaggio: String = "Congratulations! Your salary has been increased by 0.5%." if vittoria else "Return your uniform and coffee mug."
	var nota := etichetta(messaggio, Rect2(32, 465, 416, 58), 16)
	nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var timbro := Panel.new()
	timbro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foglio.add_child(timbro)
	timbro.position = Vector2(40, 350)
	timbro.size = Vector2(400, 96)
	timbro.pivot_offset = Vector2(200, 48)
	timbro.rotation_degrees = -9.0
	var colore: Color = Color(0.18, 0.34, 0.18) if vittoria else Color(0.60, 0.12, 0.10)
	var stile := StyleBoxFlat.new()
	stile.bg_color = Color(0, 0, 0, 0)
	stile.border_color = colore
	stile.set_border_width_all(5)
	timbro.add_theme_stylebox_override("panel", stile)
	var testo := Label.new()
	testo.text = "PAY RAISE\nAPPROVED" if vittoria else "FIRED"
	testo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	testo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	testo.add_theme_font_size_override("font_size", 32 if vittoria else 72)
	testo.add_theme_color_override("font_color", colore)
	timbro.add_child(testo)
	testo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	timbro.hide()
	var pulsante := Button.new()
	pulsante.text = "RESTART SHIFT"
	pulsante.add_theme_font_size_override("font_size", 17)
	foglio.add_child(pulsante)
	pulsante.position = Vector2(105, 550)
	pulsante.size = Vector2(270, 35)
	pulsante.pressed.connect(ricomincia)
	pulsante.hide()
	await get_tree().create_timer(2.0, true).timeout
	var audio := AudioStreamPlayer.new()
	var suono := rapporto.get("suono_timbro") as AudioStream
	audio.stream = suono if suono != null else COLPO
	audio.volume_db = -7.0
	add_child(audio)
	timbro.scale = Vector2(1.45, 1.45)
	timbro.show()
	audio.play()
	var anim := create_tween()
	anim.tween_property(timbro, "scale", Vector2.ONE, 0.14)
	await anim.finished
	pulsante.show()
	pulsante.grab_focus()

func etichetta(testo: String, area: Rect2, punti: int) -> Label:
	var l := Label.new()
	l.text = testo
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", INCHIOSTRO)
	l.add_theme_font_size_override("font_size", punti)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foglio.add_child(l)
	l.position = area.position
	l.size = area.size
	return l

func ricomincia() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()
