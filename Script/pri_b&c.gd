
extends CharacterBody2D

@export_enum("Nervoso", "Pensieroso") var personalita: int = 0

@export var raggio_verticale: float = 25.0

@onready var sprite: AnimatedSprite2D = trova_sprite()

var direzione: Vector2 = Vector2.ZERO
var tempo: float = 0.0

var direzione_bloccata: Vector2 = Vector2.ZERO
var tempo_blocco: float = 0.0

var y_iniziale: float = 0.0


func trova_sprite() -> AnimatedSprite2D:
	for nodo in get_children():
		if nodo is AnimatedSprite2D:
			return nodo
	return null


func _ready() -> void:
	if sprite == null:
		push_error("AnimatedSprite2D mancante!")
		set_physics_process(false)
		return

	# Memorizza il centro verticale della sua zona
	y_iniziale = global_position.y

	scegli_azione()


func _physics_process(delta: float) -> void:
	tempo -= delta
	tempo_blocco = maxf(0.0, tempo_blocco - delta)

	if direzione != Vector2.ZERO:

		var velocita: float = 26.0

		if personalita == 1:
			velocita = 14.0

		var urto = move_and_collide(
			direzione * velocita * delta
		)

		if urto != null:
			# Ricorda la direzione bloccata
			direzione_bloccata = direzione
			tempo_blocco = 3.0

			fermati(randf_range(0.5, 1.1))
			return

	if tempo <= 0.0:
		scegli_azione()


func scegli_azione() -> void:

	var probabilita_pausa: float = 0.25

	if personalita == 1:
		probabilita_pausa = 0.60

	# Decide se fermarsi
	if randf() < probabilita_pausa:

		if personalita == 0:
			fermati(randf_range(0.5, 1.4))
		else:
			fermati(randf_range(2.5, 5.0))

		return

	# Otto direzioni possibili
	var direzioni = [
		Vector2.UP,
		Vector2.DOWN,
		Vector2.LEFT,
		Vector2.RIGHT,
		Vector2(-1, -1),
		Vector2(1, -1),
		Vector2(-1, 1),
		Vector2(1, 1)
	]

	var libere: Array[Vector2] = []

	# Controlla gli ostacoli prima di muoversi
	for candidata in direzioni:

		var verso: Vector2 = candidata.normalized()

		if tempo_blocco > 0.0:
			if verso.dot(direzione_bloccata) > 0.6:
				continue

		if not test_move(
			global_transform,
			verso * 10.0
		):
			libere.append(verso)

	# Secondo tentativo senza esclusioni
	if libere.is_empty():

		for candidata in direzioni:

			var verso: Vector2 = candidata.normalized()

			if not test_move(
				global_transform,
				verso * 6.0
			):
				libere.append(verso)

	# Se e' completamente bloccato, aspetta
	if libere.is_empty():
		fermati(1.5)
		return

	# Cerca di distribuire il movimento
	# nella sua zona verticale
	var preferite: Array[Vector2] = []

	for verso in libere:

		# Troppo in alto: preferisce scendere
		if global_position.y < y_iniziale - raggio_verticale:
			if verso.y > 0.1:
				preferite.append(verso)

		# Troppo in basso: preferisce salire
		elif global_position.y > y_iniziale + raggio_verticale:
			if verso.y < -0.1:
				preferite.append(verso)

	if preferite.is_empty():
		direzione = libere.pick_random()
	else:
		direzione = preferite.pick_random()

	# Tempi differenti per personalita'
	if personalita == 0:
		tempo = randf_range(0.8, 1.5)
	else:
		tempo = randf_range(1.2, 2.4)

	# Orienta il personaggio
	sprite.rotation = direzione.angle() + PI / 2.0

	sprite.play("default")


func fermati(secondi: float) -> void:
	direzione = Vector2.ZERO
	tempo = secondi

	sprite.stop()
	sprite.frame = 0
