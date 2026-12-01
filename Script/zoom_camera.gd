extends Camera2D

# Zoom dolce sui rettangoli ZoomClick: compatibile con Godot 4.6.
@export var ingrandimento: float = 1.8
@export var durata: float = 0.35

@onready var monitor: Node = $"../Monitor"

var posizione_iniziale: Vector2
var selezione_attuale: CollisionShape2D = null
var animazione: Tween


func _ready() -> void:
	posizione_iniziale = global_position
	offset = Vector2.ZERO
	zoom = Vector2.ONE
	make_current()

	# Collega solo i monitor che hanno un nodo ZoomClick.
	for nodo in monitor.get_children():
		if nodo is AnimatedSprite2D:
			var area: Area2D = nodo.get_node_or_null("ZoomClick") as Area2D
			if area != null:
				area.input_event.connect(_clic_monitor.bind(area))


func _clic_monitor(
	_viewport: Node,
	event: InputEvent,
	shape_idx: int,
	area: Area2D
) -> void:
	if not (event is InputEventMouseButton):
		return
	if event.button_index != MOUSE_BUTTON_LEFT or not event.pressed:
		return

	# Ogni CollisionShape2D e' un bersaglio indipendente.
	# Serve per le TRE celle dentro Interno_Celle.
	var proprietario: int = area.shape_find_owner(shape_idx)
	var bersaglio: CollisionShape2D = (
		area.shape_owner_get_owner(proprietario) as CollisionShape2D
	)
	if bersaglio == null:
		return

	if selezione_attuale == bersaglio:
		torna_normale()
	else:
		selezione_attuale = bersaglio
		muovi_camera(bersaglio.global_position, Vector2.ONE * ingrandimento)


func torna_normale() -> void:
	selezione_attuale = null
	muovi_camera(posizione_iniziale, Vector2.ONE)


func muovi_camera(destinazione: Vector2, nuovo_zoom: Vector2) -> void:
	if animazione != null and animazione.is_running():
		animazione.kill()

	animazione = create_tween()
	animazione.set_parallel(true)
	animazione.set_trans(Tween.TRANS_SINE)
	animazione.set_ease(Tween.EASE_IN_OUT)
	animazione.tween_property(self, "global_position", destinazione, durata)
	animazione.tween_property(self, "zoom", nuovo_zoom, durata)
