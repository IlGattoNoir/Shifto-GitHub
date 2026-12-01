extends "res://Script/rapporto_base.gd"

@onready var regista: Node = $"../Regista_Fughe"

var rapporto_evasione: bool = false
var feedback_rapporto: Label


func _ready() -> void:

	super._ready()

	causa.add_item("Under bed / guard asleep")

	# Riga di verifica sopra il foglio, senza coprire il timbro o i pulsanti.
	feedback_rapporto = Label.new()
	feedback_rapporto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	feedback_rapporto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback_rapporto.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	feedback_rapporto.add_theme_font_size_override("font_size", 14)
	sfondo.add_child(feedback_rapporto)
	feedback_rapporto.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	feedback_rapporto.offset_top = 38.0
	feedback_rapporto.offset_bottom = 58.0
	feedback_rapporto.hide()



func intervento_reale(zona: String) -> void:

	if bool(regista.get("partita_finita")):
		return

	if intervento_fx or modulo_aperto:
		return

	if get_tree().paused:
		return

	if bool(sonno.get("svenuto")):
		return

	var pendente: String = str(
		regista.get("rapporto_pendente")
	)

	# EVASIONE GIA' RIUSCITA
	if pendente != "":

		await apri_rapporto_evasione(pendente)
		return

	# Aspetta che l'ultima interferenza di B finisca.
	if bool(evasione.get("evaso")):
		return

	# ARRESTO NORMALE O FALSO ALLARME
	rapporto_evasione = false

	await super.intervento_reale(zona)

	if rapporto_reale and modulo_aperto:

		if prigioniero_reale == "A":

			var eventi: Array = evasione.get(
				"registro_eventi"
			)

			if eventi.has("HID UNDER BED"):
				causa_reale = "Under bed / guard asleep"


func apri_rapporto_evasione(
	prigioniero: String
) -> void:

	if not modulo_pronto():
		push_error("REPORT: menu non disponibili")
		return

	intervento_fx = true
	rapporto_reale = true
	rapporto_evasione = true

	arresto_riuscito = false

	pausa_precedente = get_tree().paused

	prigioniero_reale = prigioniero
	luogo_reale = "Not captured"

	causa_reale = "Not observed"

	percorso_reale.clear()

	var eventi: Array = regista.get(
		"registro_pendente"
	)

	# Ricostruzione dell'evasione realmente avvenuta.
	for evento in eventi:

		match evento:

			"GUARD ASSAULTED":
				causa_reale = "Guard assaulted"

			"GUARD ASLEEP":
				causa_reale = "Guard asleep"

			"CAMERA SABOTAGE":
				causa_reale = "Camera sabotage"

			"HID UNDER BED":
				causa_reale = "Under bed / guard asleep"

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

	esito_intervento = "ESCAPED"


	# Il prigioniero NON viene catturato.
	# Chiudiamo le sbarre soltanto per il rapporto.
	get_tree().paused = true

	allarme.play()

	await muovi_sbarre(true)

	allarme.stop()

	await get_tree().create_timer(
		0.65, true
	).timeout

	mostra_modulo()

	stato_rapporto.text = "SECURITY: PRISONER ESCAPED"


func conferma_rapporto() -> void:

	if consegnato or not modulo_aperto:
		return

	if accusato.selected <= 0:
		return

	if causa.selected <= 0:
		return

	if cattura.selected <= 0:
		return

	# Stessi quattro criteri originali, valutati separatamente per il feedback.
	var detenuto_ok: bool = accusato.get_item_text(accusato.selected) == prigioniero_reale
	var causa_ok: bool = causa.get_item_text(causa.selected) == causa_reale
	var luogo_ok: bool = cattura.get_item_text(cattura.selected) == luogo_reale
	var percorso_ok: bool = percorso == percorso_reale
	var corretto: bool = detenuto_ok and causa_ok and luogo_ok and percorso_ok

	consegnato = true

	blocca_compilazione(true)

	chiudi.disabled = false

	var ammonizione: bool = false

	if rapporto_reale:

		if rapporto_evasione:

			# Un'evasione non comporta automaticamente
			# un'ammonizione.
			ammonizione = not corretto

		elif arresto_riuscito:

			ammonizione = not corretto

		else:

			# Falso allarme o intervento fallito.
			ammonizione = true

	if ammonizione:

		ammonizioni += 1

		get_node("../indicatore_stress").call(
			"aggiungi_stress",
			10.0
		)

		stato_rapporto.text += (
			"   |   WARNING "
			+ str(ammonizioni)
			+ "/"
			+ str(regista.get("massimo_ammonizioni"))
		)


	# Non rivela le risposte vere: mostra soltanto quali campi sono sbagliati.
	feedback_rapporto.text = "INMATE: %s  |  CAUSE: %s  |  ROUTE: %s  |  CAPTURE: %s" % [esito_campo(detenuto_ok), esito_campo(causa_ok), esito_campo(percorso_ok), esito_campo(luogo_ok)]
	feedback_rapporto.add_theme_color_override("font_color", Color(0.91, 0.91, 0.78) if corretto else Color(1.0, 0.70, 0.61))
	feedback_rapporto.show()
	if ammonizione and corretto:
		stato_rapporto.text += "  |  FALSE ALARM / FAILED INTERVENTION"

	var colore: Color = (
		Color(0.18, 0.34, 0.18)
		if corretto
		else Color(0.54, 0.15, 0.13)
	)

	var stile := StyleBoxFlat.new()

	stile.bg_color = Color(0, 0, 0, 0)
	stile.border_color = colore

	stile.set_border_width_all(3)

	timbro.add_theme_stylebox_override(
		"panel",
		stile
	)

	testo_timbro.text = (
		"APPROVED" if corretto else "REJECTED"
	)

	testo_timbro.add_theme_color_override(
		"font_color",
		colore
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

	var era_reale: bool = rapporto_reale
	var era_evasione: bool = rapporto_evasione
	var era_arresto: bool = arresto_riuscito

	var prigioniero: String = prigioniero_reale

	# Il vecchio rapporto ripristina il detenuto
	# soltanto quando e' stato realmente arrestato.
	await super.chiudi_rapporto()

	rapporto_evasione = false

	if era_reale:

		regista.call(
			"rapporto_chiuso",
			prigioniero,
			era_evasione,
			era_arresto
		)


func esito_campo(corretto: bool) -> String:
	return "CORRECT" if corretto else "INCORRECT"


func mostra_modulo() -> void:
	if is_instance_valid(feedback_rapporto):
		feedback_rapporto.hide()
	super.mostra_modulo()
