extends AnimatedSprite2D

# SHIFTO - INDICATORE SONNO

@export var indicatore_stanchezza: AnimatedSprite2D
@export var indicatore_stress: AnimatedSprite2D

@export var velocita: float = 0.75
@export var recupero_shift: float = 5.0
@export var stress_shift: float = 2.0

@export var schiaffo: AnimatedSprite2D
@export var guardiano_normale: CanvasItem
@export var guardiano_sviene: AnimatedSprite2D
@export var buio: ColorRect

@export var durata_svenimento: float = 8.0
@export var recupero_risveglio: float = 50.0
@export var stress_svenimento: float = 15.0
@export var durata_fade: float = 1.5

# CAFFE
@export var guardiano_caffe: AnimatedSprite2D
@export var tazza: Sprite2D
@export var area_caffe: Area2D

@export var caffe_rimasti: int = 5
@export var recupero_caffe: float = 40.0
@export var stress_caffe: float = 5.0

var livello: float = 100.0
var svenuto: bool = false
var beve: bool = false


func _ready() -> void:
	stop()
	frame = 0

	schiaffo.hide()
	guardiano_sviene.hide()
	guardiano_caffe.hide()
	buio.hide()

	schiaffo.animation_finished.connect(fine_schiaffo)
	area_caffe.input_event.connect(click_caffe)


func _process(delta: float) -> void:

	if svenuto or beve:
		return

	# STANCHEZZA
	var moltiplicatore: float = 1.0

	if is_instance_valid(indicatore_stanchezza):
		var fatica: float = indicatore_stanchezza.get("stanchezza")
		moltiplicatore += fatica / 100.0

	# CONSUMO LUCIDITA
	livello -= velocita * moltiplicatore * delta

	# SCHIAFFO
	# Un solo recupero per animazione.
	if Input.is_action_just_pressed("schiaffo"):
		if not schiaffo.is_playing():
			if guardiano_normale.is_visible_in_tree():

				livello += recupero_shift

				aggiungi_stress(stress_shift)

				guardiano_normale.hide()
				schiaffo.show()
				schiaffo.frame = 0
				schiaffo.play("schiaffo")

	livello = clampf(livello, 0.0, 100.0)

	aggiorna_indicatore()

	if livello <= 0.0:
		svieni()


func aggiorna_indicatore() -> void:
	if livello <= 0.0:
		frame = 5
	else:
		frame = clampi(
			int(round((100.0 - livello) / 20.0)),
			0,
			4
		)


func aggiungi_stress(quantita: float) -> void:
	if is_instance_valid(indicatore_stress):
		if indicatore_stress.has_method("aggiungi_stress"):
			indicatore_stress.call("aggiungi_stress", quantita)


func fine_schiaffo() -> void:
	schiaffo.hide()

	if not svenuto and not beve:
		guardiano_normale.show()


func svieni() -> void:
	svenuto = true

	aggiungi_stress(stress_svenimento)

	schiaffo.stop()
	schiaffo.hide()
	guardiano_normale.hide()

	guardiano_sviene.show()
	guardiano_sviene.stop()
	guardiano_sviene.frame = 0
	guardiano_sviene.play("sviene")

	await guardiano_sviene.animation_finished

	await dissolvenza_buio(true)

	# Riporta la camera in panoramica
	var mescolatore: Node = get_node_or_null("../Mescola_Monitor")

	if mescolatore != null and mescolatore.get("abilitato"):
		var camera: Node = get_node_or_null("../ZoomCamera")
		if camera != null:
			camera.call("torna_normale")

	await get_tree().create_timer(durata_svenimento, false).timeout

	# Mescola i monitor durante il buio
	if mescolatore != null and mescolatore.get("abilitato"):
		mescolatore.call("mescola")
		await get_tree().process_frame
		await get_tree().process_frame

	await dissolvenza_buio(false)

	guardiano_sviene.play_backwards("sviene")

	await guardiano_sviene.animation_finished

	guardiano_sviene.hide()
	guardiano_normale.show()

	livello = recupero_risveglio

	aggiorna_indicatore()

	svenuto = false


func click_caffe(_viewport, event, _shape_idx) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			bevi_caffe()


func bevi_caffe() -> void:

	if svenuto or beve or schiaffo.is_playing():
		return

	if not guardiano_normale.is_visible_in_tree():
		return

	if caffe_rimasti <= 0:
		return

	beve = true

	caffe_rimasti -= 1

	aggiungi_stress(stress_caffe)

	guardiano_normale.hide()
	tazza.hide()

	guardiano_caffe.show()
	guardiano_caffe.stop()
	guardiano_caffe.frame = 0
	guardiano_caffe.play("bevi")

	await guardiano_caffe.animation_finished

	guardiano_caffe.hide()
	guardiano_normale.show()
	tazza.show()

	livello = clampf(
		livello + recupero_caffe,
		0.0,
		100.0
	)

	aggiorna_indicatore()


	beve = false


func riposo_volontario(minuti: int, audio_sveglia: AudioStreamPlayer) -> void:

	if svenuto or beve or schiaffo.is_playing():
		return

	svenuto = true

	# Aspetta il gesto della sveglia
	var guardiano_animato := guardiano_normale as AnimatedSprite2D

	if guardiano_animato != null:
		if guardiano_animato.is_playing() and guardiano_animato.animation == "sveglia":
			await guardiano_animato.animation_finished

	# ADDORMENTAMENTO
	guardiano_normale.hide()
	guardiano_sviene.show()
	guardiano_sviene.stop()
	guardiano_sviene.frame = 0
	guardiano_sviene.play("sviene")

	await guardiano_sviene.animation_finished

	# RIPOSO
	await dissolvenza_buio(true)

	await get_tree().create_timer(
		float(minuti) * 0.5, false
	).timeout

	# SVEGLIA
	audio_sveglia.play()

	await dissolvenza_buio(false)

	# RISVEGLIO
	guardiano_sviene.play_backwards("sviene")

	await guardiano_sviene.animation_finished

	guardiano_sviene.hide()
	guardiano_normale.show()

	# RECUPERO LUCIDITA
	livello = clampf(
		livello + float(minuti) * 1.5,
		0.0,
		100.0
	)

	# RECUPERO STANCHEZZA
	if is_instance_valid(indicatore_stanchezza):
		var fatica: float = indicatore_stanchezza.get("stanchezza")

		indicatore_stanchezza.call(
			"imposta_stanchezza",
			fatica - float(minuti) * 0.75
		)

	# RECUPERO STRESS
	aggiungi_stress(-float(minuti) * 0.5)

	aggiorna_indicatore()

	svenuto = false


func dissolvenza_buio(verso_nero: bool) -> void:
	if verso_nero:
		buio.modulate.a = 0.0
		buio.show()
	var anim := create_tween()
	anim.tween_property(buio, "modulate:a", 1.0 if verso_nero else 0.0, maxf(0.01, durata_fade))
	await anim.finished
	if not verso_nero:
		buio.hide()
		buio.modulate.a = 1.0
