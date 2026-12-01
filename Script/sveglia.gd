
extends Sprite2D

@export var indicatore_sonno: AnimatedSprite2D

@onready var area: Area2D = $Area2D
@onready var audio_sveglia: AudioStreamPlayer = $Audio_Sveglia

var menu: PopupMenu


func _ready() -> void:
	menu = PopupMenu.new()
	add_child(menu)
	menu.prefer_native_menu = false
	menu.theme = tema_sveglia()

	menu.add_separator("REST PERIOD")
	menu.add_item("20 MIN", 20)
	menu.add_item("40 MIN", 40)
	menu.add_item("60 MIN", 60)
	menu.add_separator()
	menu.add_item("CANCEL", 0)

	menu.id_pressed.connect(scelta_riposo)
	area.input_event.connect(click_sveglia)


func click_sveglia(_viewport, event, _shape_idx) -> void:

	if menu.visible:
		return

	if not is_instance_valid(indicatore_sonno):
		return

	if indicatore_sonno.get("svenuto"):
		return

	if indicatore_sonno.get("beve"):
		return

	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			menu.popup_centered(Vector2i(260, 200))


func scelta_riposo(minuti: int) -> void:
	menu.hide()

	if minuti == 0:
		return

	indicatore_sonno.call(
		"riposo_volontario",
		minuti,
		audio_sveglia
	)


func tema_sveglia() -> Theme:
	var tema := Theme.new()
	var font_pixel := SystemFont.new()
	font_pixel.font_names = PackedStringArray(["Consolas", "DejaVu Sans Mono", "monospace"])
	font_pixel.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	font_pixel.oversampling = 1.0
	font_pixel.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	tema.set_font("font", "PopupMenu", font_pixel)
	tema.set_font("font_separator", "PopupMenu", font_pixel)
	tema.set_font_size("font_size", "PopupMenu", 19)
	tema.set_font_size("font_separator_size", "PopupMenu", 15)
	tema.set_color("font_color", "PopupMenu", Color(0.83, 0.92, 0.69))
	tema.set_color("font_hover_color", "PopupMenu", Color(0.96, 1.0, 0.85))
	tema.set_color("font_separator_color", "PopupMenu", Color(0.60, 0.71, 0.48))
	tema.set_constant("v_separation", "PopupMenu", 10)
	var fondo := StyleBoxFlat.new()
	fondo.bg_color = Color(0.075, 0.105, 0.075)
	fondo.border_color = Color(0.49, 0.59, 0.38)
	fondo.set_border_width_all(2)
	fondo.content_margin_left = 14.0
	fondo.content_margin_right = 14.0
	fondo.content_margin_top = 9.0
	fondo.content_margin_bottom = 9.0
	fondo.anti_aliasing = false
	tema.set_stylebox("panel", "PopupMenu", fondo)
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(0.23, 0.32, 0.17)
	hover.border_color = Color(0.60, 0.72, 0.45)
	hover.set_border_width_all(1)
	hover.anti_aliasing = false
	tema.set_stylebox("hover", "PopupMenu", hover)
	var linea := StyleBoxLine.new()
	linea.color = Color(0.35, 0.44, 0.28)
	linea.thickness = 1
	tema.set_stylebox("separator", "PopupMenu", linea)
	tema.set_stylebox("labeled_separator_left", "PopupMenu", linea)
	tema.set_stylebox("labeled_separator_right", "PopupMenu", linea)
	return tema
