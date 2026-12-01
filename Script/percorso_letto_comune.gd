extends RefCounted
# SHIFTO - NAVIGAZIONE UNICA PER B E C
# Tutte le destinazioni (passeggiata, sbarre, WC, letto, uscita) usano
# LO STESSO AStarGrid2D basato sulle collisioni reali della cella.
# Le destinazioni sono coordinate GLOBALI del centro della CollisionShape2D.

const PASSO: float = 3.0
const MARGINE: float = 0.7
const SOGLIA: float = 1.35
const TIMEOUT: float = 18.0
const FERMO_MAX: float = 0.9

enum Esito { IN_CORSO, ARRIVATO, BLOCCATO }

var valido: bool = false
var _corpo: CharacterBody2D
var _forma: CollisionShape2D
var _marker: Node2D
var _griglia: AStarGrid2D = AStarGrid2D.new()
var _ostacoli: Array[Rect2] = []
var _semidimensioni: Vector2
var _origine: Vector2
var _tappe: Array[Vector2] = []
var _raggi: Array[float] = []
var _indice_tappa: int = 0
var _percorso: PackedVector2Array = PackedVector2Array()
var _indice_punto: int = 0
var _tempo_totale: float = 0.0
var _tempo_fermo: float = 0.0
var _ripianificazioni: int = 0


func configura(corpo: CharacterBody2D, forma: CollisionShape2D,
		muri: StaticBody2D, oggetti: StaticBody2D, marker: Node2D) -> bool:
	_corpo = corpo
	_forma = forma
	_marker = marker
	valido = false
	if forma.shape == null or not (forma.shape is RectangleShape2D):
		push_error("Navigazione: CollisionShape2D deve essere RectangleShape2D")
		return false
	for nome in ["Avvicino", "Bordo", "Uscita"]:
		if marker.get_node_or_null(nome) == null:
			push_error("Navigazione: manca Marker2D " + nome)
			return false

	_semidimensioni = (forma.shape as RectangleShape2D).size * 0.5 * forma.global_scale.abs()
	var vert: Array[Rect2] = []
	var orizz: Array[Rect2] = []
	for n in muri.get_children():
		if n is CollisionShape2D:
			var r: Rect2 = _rettangolo(n as CollisionShape2D)
			if r.size.x < r.size.y:
				vert.append(r)
			else:
				orizz.append(r)
	if vert.size() != 2 or orizz.size() != 2:
		push_error("Navigazione: la cella non ha due pareti verticali e due orizzontali")
		return false
	var sx: float = minf(vert[0].end.x, vert[1].end.x)
	var dx: float = maxf(vert[0].position.x, vert[1].position.x)
	var top: float = minf(orizz[0].end.y, orizz[1].end.y)
	var bottom: float = maxf(orizz[0].position.y, orizz[1].position.y)
	var min_x: float = sx + _semidimensioni.x + MARGINE
	var max_x: float = dx - _semidimensioni.x - MARGINE
	var min_y: float = top + _semidimensioni.y + MARGINE
	var max_y: float = bottom - _semidimensioni.y - MARGINE
	if min_x >= max_x or min_y >= max_y:
		push_error("Navigazione: limiti interni della cella non validi")
		return false

	_ostacoli.clear()
	for n in oggetti.get_children():
		if n is CollisionShape2D:
			var r: Rect2 = _rettangolo(n as CollisionShape2D)
			var ampia: Vector2 = _semidimensioni + Vector2.ONE * MARGINE
			_ostacoli.append(Rect2(r.position - ampia, r.size + ampia * 2.0))

	_origine = Vector2(min_x, min_y)
	var cols: int = int(floorf((max_x - min_x) / PASSO)) + 1
	var rows: int = int(floorf((max_y - min_y) / PASSO)) + 1
	_griglia.region = Rect2i(0, 0, cols, rows)
	_griglia.cell_size = Vector2.ONE * PASSO
	_griglia.offset = _origine
	_griglia.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	_griglia.update()
	for y in range(rows):
		for x in range(cols):
			var id: Vector2i = Vector2i(x, y)
			if _occupato(_mondo(id)):
				_griglia.set_point_solid(id, true)
	valido = true
	return true


func _rettangolo(n: CollisionShape2D) -> Rect2:
	var size: Vector2 = (n.shape as RectangleShape2D).size * n.global_scale.abs()
	return Rect2(n.global_position - size * 0.5, size)


func _occupato(p: Vector2) -> bool:
	for r in _ostacoli:
		if r.has_point(p):
			return true
	return false


func _mondo(id: Vector2i) -> Vector2:
	return _origine + Vector2(id) * PASSO


func _id(p: Vector2) -> Vector2i:
	var id: Vector2i = Vector2i(roundi((p.x - _origine.x) / PASSO),
			roundi((p.y - _origine.y) / PASSO))
	return Vector2i(clampi(id.x, 0, _griglia.region.size.x - 1),
			clampi(id.y, 0, _griglia.region.size.y - 1))


func _inizio_libero() -> Vector2i:
	var centro: Vector2 = _forma.global_position
	var base: Vector2i = _id(centro)
	var migliore: Vector2i = Vector2i(-1, -1)
	var distanza: float = INF
	for y in range(maxi(0, base.y - 6), mini(_griglia.region.size.y, base.y + 7)):
		for x in range(maxi(0, base.x - 6), mini(_griglia.region.size.x, base.x + 7)):
			var candidato: Vector2i = Vector2i(x, y)
			if _griglia.is_point_solid(candidato):
				continue
			var d: float = _mondo(candidato).distance_squared_to(centro)
			if d < distanza:
				distanza = d
				migliore = candidato
	return migliore


func _pianifica(dest: Vector2, raggio: float) -> bool:
	if not valido:
		return false
	var inizio: Vector2i = _inizio_libero()
	if inizio.x < 0:
		return false
	# Marker dentro un mobile? Si sceglie SOLO un punto fisicamente libero,
	# vicino al marker ed effettivamente raggiungibile (non una parete).
	var opzioni: Array[Vector2i] = []
	for y in range(_griglia.region.size.y):
		for x in range(_griglia.region.size.x):
			var candidato: Vector2i = Vector2i(x, y)
			if _griglia.is_point_solid(candidato):
				continue
			if _mondo(candidato).distance_to(dest) <= raggio:
				opzioni.append(candidato)
	opzioni.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return _mondo(a).distance_squared_to(dest) < _mondo(b).distance_squared_to(dest))
	for arrivo in opzioni:
		var punti: PackedVector2Array = _griglia.get_point_path(inizio, arrivo)
		if punti.is_empty():
			continue
		_percorso.clear()
		# Comprimiamo soltanto i segmenti collineari; niente tagli diagonali
		# agli angoli del letto.
		var precedente: Vector2 = punti[0]
		var orientamento: Vector2 = Vector2.ZERO
		for i in range(1, punti.size()):
			var corrente: Vector2 = punti[i]
			var d: Vector2 = (corrente - precedente).normalized()
			if orientamento != Vector2.ZERO and not d.is_equal_approx(orientamento):
				_percorso.append(precedente)
			orientamento = d
			precedente = corrente
		_percorso.append(punti[punti.size() - 1])
		_indice_punto = 0
		_tempo_fermo = 0.0
		return true
	return false


func _inizia(punti: Array, raggi: Array) -> bool:
	# Evita problemi di tipizzazione tra Array[Variant] e Array[Vector2]
	# quando una chiamata passa un Array letterale in GDScript.
	_tappe.clear()
	_raggi.clear()
	for p in punti:
		_tappe.append(p)
	for r in raggi:
		_raggi.append(float(r))
	_indice_tappa = 0
	_tempo_totale = 0.0
	_ripianificazioni = 0
	if _tappe.is_empty() or not _pianifica(_tappe[0], _raggi[0]):
		_tappe.clear()
		return false
	return true


func inizia_destinazione(dest: Vector2, raggio: float = 9.0) -> bool:
	return _inizia([dest], [raggio])


func inizia_ingresso() -> bool:
	return _inizia([
		(_marker.get_node("Avvicino") as Marker2D).global_position,
		(_marker.get_node("Bordo") as Marker2D).global_position
	], [4.0, 4.0])


func inizia_uscita() -> bool:
	return _inizia([(_marker.get_node("Uscita") as Marker2D).global_position], [4.0])


func inizia_passeggiata(rng: RandomNumberGenerator, centro: Vector2,
		raggio_x: float, raggio_y: float) -> bool:
	for _i in range(28):
		var destinazione: Vector2 = centro + Vector2(
			rng.randf_range(-raggio_x, raggio_x),
			rng.randf_range(-raggio_y, raggio_y))
		if destinazione.distance_to(_forma.global_position) < 8.0:
			continue
		if inizia_destinazione(destinazione, 3.0):
			return true
	return false


func prossimo_verso() -> Vector2:
	if _indice_punto >= _percorso.size():
		return Vector2.ZERO
	return _percorso[_indice_punto] - _forma.global_position


func avanza(delta: float, velocita: float) -> int:
	if not valido or _tappe.is_empty():
		return Esito.BLOCCATO
	_tempo_totale += delta
	if _tempo_totale >= TIMEOUT:
		_tappe.clear()
		return Esito.BLOCCATO
	while _indice_punto < _percorso.size() and _forma.global_position.distance_to(_percorso[_indice_punto]) <= SOGLIA:
		_indice_punto += 1
	if _indice_punto >= _percorso.size():
		_indice_tappa += 1
		if _indice_tappa >= _tappe.size():
			_tappe.clear()
			return Esito.ARRIVATO
		if not _pianifica(_tappe[_indice_tappa], _raggi[_indice_tappa]):
			_tappe.clear()
			return Esito.BLOCCATO
	var d: Vector2 = prossimo_verso()
	if d.length() < 0.001:
		return Esito.IN_CORSO
	var prima: Vector2 = _forma.global_position
	# L'UNICO movimento e' quello fisico; nessuna position= o collisione OFF.
	_corpo.move_and_collide(d.limit_length(velocita * delta))
	if prima.distance_to(_forma.global_position) < 0.025:
		_tempo_fermo += delta
	else:
		_tempo_fermo = 0.0
	if _tempo_fermo >= FERMO_MAX:
		if _ripianificazioni == 0:
			_ripianificazioni = 1
			_tempo_fermo = 0.0
			if _pianifica(_tappe[_indice_tappa], _raggi[_indice_tappa]):
				return Esito.IN_CORSO
		_tappe.clear()
		return Esito.BLOCCATO
	return Esito.IN_CORSO
