extends Label

@export var spazio_prima: float = -3.0
@export var spazio_dopo: float = -5.0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_LEFT)

	text = ""
	size = Vector2(142, 66)
	position = Vector2(-71, -57)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:

	var font := get_theme_font("font")
	var punti := get_theme_font_size("font_size")
	var colore := get_theme_color("font_color")

	var ora := Time.get_time_string_from_system()

	var ore := ora.substr(0, 2)
	var minuti := ora.substr(3, 2)

	var w_ore := font.get_string_size(
		ore, HORIZONTAL_ALIGNMENT_LEFT, -1, punti
	).x

	var w_minuti := font.get_string_size(
		minuti, HORIZONTAL_ALIGNMENT_LEFT, -1, punti
	).x

	var w_punti := font.get_string_size(
		":", HORIZONTAL_ALIGNMENT_LEFT, -1, punti
	).x

	var larghezza := (
		w_ore + w_punti + w_minuti
		+ spazio_prima + spazio_dopo
	)

	var x := (size.x - larghezza) / 2.0

	var y := (
		(size.y - font.get_height(punti)) / 2.0
		+ font.get_ascent(punti)
	)

	draw_string(
		font, Vector2(x, y), ore,
		HORIZONTAL_ALIGNMENT_LEFT, -1, punti, colore
	)

	x += w_ore + spazio_prima

	if Time.get_ticks_msec() % 1000 < 500:

		draw_string(
			font, Vector2(x, y), ":",
			HORIZONTAL_ALIGNMENT_LEFT, -1, punti, colore
		)

	x += w_punti + spazio_dopo

	draw_string(
		font, Vector2(x, y), minuti,
		HORIZONTAL_ALIGNMENT_LEFT, -1, punti, colore
	)
