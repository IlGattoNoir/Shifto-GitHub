extends Node

# TUTTI I MONITOR PRESENTI IN SHIFTO
var schermi: Array[AnimatedSprite2D] = []


func _ready() -> void:

	schermi = [
		$Entrate_Progione,
		$Angolo,
		$Condotto,
		$Interno_Celle,
		$Esterno,
		$Uscita,
		$Scatole,
		$Corridoio,
		$Armadietti
	]

	for schermo in schermi:
		schermo.stop()
		schermo.frame = 0

		ciclo_schermo(schermo)


func ciclo_schermo(schermo: AnimatedSprite2D) -> void:

	while is_inside_tree():

		await get_tree().create_timer(
			randf_range(4.0, 10.0), false
		).timeout

		if not is_inside_tree():
			return

		schermo.frame = 0
		schermo.play()

		var durata: float = 1.8

		if schermo.name == "Angolo":
			durata = 2.3

		await get_tree().create_timer(
			durata, false
		).timeout

		if not is_inside_tree():
			return

		schermo.stop()
		schermo.frame = 0
