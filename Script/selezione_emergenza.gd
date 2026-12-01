extends Node2D

signal intervento_arrivato(zona: String)

@export var bottone: AnimatedSprite2D
@export var tempo_selezione: float = 5.0
@export var tempo_intervento: float = 2.0
@export var selezione_manuale: bool = false

@onready var camera: Camera2D = $"../ZoomCamera"
@onready var mescola: Node = $"../Mescola_Monitor"
@onready var monitor: Node = $"../Monitor"

const NOMI = [
	"TRIANGOLO",
	"ANGOLO",
	"CONDOTTO",
	"CELLA_1",
	"CELLA_2",
	"CELLA_3",
	"ESTERNO",
	"USCITA",
	"SCATOLE",
	"CORRIDOIO",
	"ARMADIETTI"
]

const PERCORSI = [
	"Entrate_Progione/ZoomClick/CollisionShape2D",
	"Angolo/ZoomClick/CollisionShape2D",
	"Condotto/ZoomClick/CollisionShape2D",
	"Interno_Celle/ZoomClick/CollisionShape",
	"Interno_Celle/ZoomClick/CollisionShape2",
	"Interno_Celle/ZoomClick/CollisionShape3",
	"Esterno/ZoomClick/CollisionShape2D",
	"Uscita/ZoomClick/CollisionShape2D",
	"Scatole/ZoomClick/CollisionShape2D",
	"Corridoio/ZoomClick/CollisionShape2D",
	"Armadietti/ZoomClick/CollisionShape2D"
]

var selezione: bool = false
var intervento: bool = false
var tempo: float = 0.0
var bersaglio: String = ""

var colori_originali: Dictionary = {}

var effetto_monitor: ShaderMaterial
var effetto_sprite: ShaderMaterial


func _ready() -> void:
	if not is_instance_valid(bottone):
		push_warning("Bottone Emergenza non collegato!")
		return

	bottone.connect(
		"selezione_richiesta",
		inizia_selezione
	)


func inizia_selezione() -> void:
	if selezione or intervento:
		return

	bottone.set("occupato", true)
	camera.call("torna_normale")
	if not selezione_manuale:
		# Il rapporto sospende la simulazione subito: lo zoom puo' comunque rientrare.
		var rientro: Tween = camera.get("animazione") as Tween
		if rientro != null and rientro.is_valid():
			rientro.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		intervento_arrivato.emit("AUTO")
		termina()
		return

	selezione = true
	tempo = tempo_selezione

	colori_originali.clear()

	var shader := Shader.new()

	shader.code = """
shader_type canvas_item;

uniform float intensita = 0.0;
uniform bool proteggi_cornice = true;

void fragment() {
	vec3 originale = COLOR.rgb;

	bool azzurro = originale.g > originale.r + 0.07
		&& originale.b > originale.r + 0.05;

	float luce = max(originale.r,
		max(originale.g, originale.b));

	vec3 rosso = vec3(
		min(luce * 2.0, 1.0),
		luce * 0.15,
		luce * 0.15
	);

	if (!proteggi_cornice || !azzurro) {
		COLOR.rgb = mix(originale, rosso, intensita);
	}
}
"""

	effetto_monitor = ShaderMaterial.new()
	effetto_monitor.shader = shader
	effetto_monitor.set_shader_parameter(
		"proteggi_cornice", true
	)

	effetto_sprite = ShaderMaterial.new()
	effetto_sprite.shader = shader
	effetto_sprite.set_shader_parameter(
		"proteggi_cornice", false
	)

	for nodo in monitor.get_children():
		if nodo is AnimatedSprite2D:
			if nodo.has_node("ZoomClick"):
				applica_effetto(nodo, true)



func _process(delta: float) -> void:
	if selezione:
		var sonno: Node = bottone.get(
			"indicatore_sonno"
		) as Node

		if is_instance_valid(sonno):
			if sonno.get("svenuto"):
				termina()
				return

		tempo -= delta

		lampeggia()

		if tempo <= 0.0:
			termina()

	elif intervento:
		tempo -= delta

		if tempo <= 0.0:
			intervento_arrivato.emit(bersaglio)
			termina()


func applica_effetto(nodo: Node, principale: bool) -> void:
	if nodo is AnimatedSprite2D or nodo is Sprite2D:
		colori_originali[nodo] = nodo.material

		if principale:
			nodo.material = effetto_monitor
		else:
			nodo.material = effetto_sprite

	for figlio in nodo.get_children():
		applica_effetto(figlio, false)


func lampeggia() -> void:
	var intensita: float = 0.0

	if fmod(tempo, 0.5) < 0.25:
		intensita = 0.85

	effetto_monitor.set_shader_parameter(
		"intensita", intensita
	)

	effetto_sprite.set_shader_parameter(
		"intensita", intensita
	)


func ripristina_colori() -> void:
	for schermo in colori_originali:
		if is_instance_valid(schermo):
			schermo.material = colori_originali[schermo]

	colori_originali.clear()


func collisione_monitor(i: int) -> CollisionShape2D:
	if mescola.get("attivo"):
		var viste: Array = mescola.get("viste")

		if i < viste.size():
			var area: Node = viste[i].get_node_or_null(
				"ZoomClick"
			)

			if area != null and area.get_child_count() > 0:
				return area.get_child(0) as CollisionShape2D

		return null

	return monitor.get_node_or_null(
		PERCORSI[i]
	) as CollisionShape2D


func _input(event: InputEvent) -> void:
	if not selezione:
		return

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:

			get_viewport().set_input_as_handled()

			var mouse: Vector2 = get_global_mouse_position()

			for i in range(NOMI.size()):
				var collisione := collisione_monitor(i)

				if collisione == null:
					continue

				var forma := collisione.shape as RectangleShape2D

				if forma == null:
					continue

				var punto: Vector2 = collisione.to_local(mouse)

				var rettangolo := Rect2(
					-forma.size / 2.0,
					forma.size
				)

				if rettangolo.has_point(punto):
					seleziona_monitor(NOMI[i])
					return


func seleziona_monitor(zona: String) -> void:
	bersaglio = zona
	selezione = false
	intervento = true
	tempo = tempo_intervento

	ripristina_colori()



func termina() -> void:
	selezione = false
	intervento = false
	bersaglio = ""

	ripristina_colori()

	bottone.set("occupato", false)
