class_name RoomMap
extends RefCounted
## Grundriss des Raums: wo das Tier gehen darf und wie es hinkommt. Koordinaten sind (x, z) in Metern.

## Ueblicher Abstand der Rasterpunkte.
const CELL := 0.2
## Was so hoch haengt, darunter passt jedes Tier hindurch.
const PASS_UNDER := 1.25
## Abstand zu Moebeln als Teil von _margin: bequem, und eng fuer Luecken, durch die es sonst keinen Weg gaebe.
const ROOMY := 0.9
const TIGHT := 0.65

var size := Vector2(15.0, 11.0)
## Mitte des Bereichs; nur das Wohnzimmer und die Gehege liegen um den Ursprung.
var origin := Vector2.ZERO

## Abstand hier; in grossen Bereichen reicht ein groeberes Raster.
var cell := CELL

var _margin := 0.42
var _grid := AStarGrid2D.new()
## Dasselbe mit engen Luecken; entsteht erst, wenn ein Weg sie braucht.
var _tight: AStarGrid2D
## Tueren als [Mitte drinnen, Punkt davor]: Hinein und hinaus geht es nur hier entlang.
var _gates: Array = []
var _obstacles: Array = []


func _init(room_size: Vector2, walk_radius: float, center := Vector2.ZERO, new_cell := CELL) -> void:
	cell = new_cell
	size = room_size
	origin = center
	_margin = walk_radius
	_prepare(_grid)
	set_obstacles([])


func _prepare(grid: AStarGrid2D) -> void:
	var half := Vector2i((size / 2.0 / cell).ceil())
	grid.region = Rect2i(_cell(origin) - half, half * 2 + Vector2i.ONE)
	grid.cell_size = Vector2(cell, cell)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()


## obstacles: Stellflaechen als [Mitte, Groesse, Drehung], gates: Tueren als [Mitte drinnen, Punkt davor].
func set_obstacles(obstacles: Array, gates: Array = []) -> void:
	_gates = gates
	obstacles = obstacles.filter(func(box: Array) -> bool: return box.size() < 5 or box[4] < PASS_UNDER)
	_obstacles = obstacles
	_tight = null
	_fill(_grid, ROOMY)


func _fill(grid: AStarGrid2D, share: float) -> void:
	grid.fill_solid_region(grid.region, true)
	var low := grid.region.end
	var high := grid.region.position
	for x in range(grid.region.position.x, grid.region.end.x):
		if _inside(Vector2(x * cell, origin.y)):
			low.x = mini(low.x, x)
			high.x = maxi(high.x, x + 1)
	for y in range(grid.region.position.y, grid.region.end.y):
		if _inside(Vector2(origin.x, y * cell)):
			low.y = mini(low.y, y)
			high.y = maxi(high.y, y + 1)
	if low.x < high.x and low.y < high.y:
		grid.fill_solid_region(Rect2i(low, high - low), false)
	# Jedes Moebel fasst nur die Zellen um sich herum an
	for box: Array in _obstacles:
		var reach := Vector2.ONE * ((box[1] as Vector2).length() / 2.0 + _margin)
		var cells := Rect2i(_cell(box[0] - reach), Vector2i.ZERO).expand(_cell(box[0] + reach)).grow(1).intersection(grid.region)
		for x in range(cells.position.x, cells.end.x):
			for y in range(cells.position.y, cells.end.y):
				if _distance_to_box(Vector2(x, y) * cell, box[0], box[1], box[2]) < _margin * share:
					grid.set_point_solid(Vector2i(x, y))


func is_free(at: Vector2) -> bool:
	return _is_free_on(_grid, at)


func _is_free_on(grid: AStarGrid2D, at: Vector2) -> bool:
	var cell := _cell(at)
	return grid.is_in_boundsv(cell) and not grid.is_point_solid(cell)


func keep_inside(at: Vector2) -> Vector2:
	var limit := size / 2.0 - Vector2.ONE * 0.3
	return at.clamp(origin - limit, origin + limit)


## Wer im Bogen rennt, darf keine Ecke durch ein Moebel abkuerzen: Er gleitet daran entlang. Moebel, in oder an denen
## das Ziel liegt (Bett, Napf), halten niemanden auf.
func stay_out(from: Vector2, to: Vector2, goal: Vector2) -> Vector2:
	var apart := _margin * 0.6
	for box: Array in _obstacles:
		# Wer schon naeher dran steht, darf weg oder daran entlang, aber nicht hinein
		var near := _distance_to_box(from, box[0], box[1], box[2])
		var keep := minf(apart, near)
		if near <= 0.0 or _distance_to_box(to, box[0], box[1], box[2]) >= keep or _distance_to_box(goal, box[0], box[1], box[2]) < apart:
			continue
		var half: Vector2 = box[1] / 2.0
		var local := (to - box[0] as Vector2).rotated(box[2])
		var edge := local.clamp(-half, half)
		if edge.is_equal_approx(local):
			return from
		to = box[0] + (edge + (local - edge).normalized() * keep).rotated(-box[2])
	return to


## Steht dort jemand in einem Haeuschen oder Laufrad? Liefert den Punkt vor der Tuer, sonst INF.
func door_of(at: Vector2) -> Vector2:
	for gate: Array in _gates:
		if at.distance_to(gate[0]) < 0.6:
			return gate[1]
	return Vector2.INF


## Eckpunkte des Weges, ohne den Start, mit dem genauen Ziel am Ende.
func find_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var out_door := door_of(from)
	var in_door := door_of(to)
	if out_door == in_door:
		return [to] if out_door != Vector2.INF else _find_open_path(from, to)
	var path: PackedVector2Array = []
	if out_door != Vector2.INF:
		path.append(out_door)
		from = out_door
	path.append_array(_find_open_path(from, to if in_door == Vector2.INF else in_door))
	if in_door != Vector2.INF:
		path.append(to)
	return path


func _find_open_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var points: PackedVector2Array = []
	# Ganz nah (von Napf zu Napf) geht es direkt, auch wenn die Moebel eng stehen
	if from.distance_to(to) < 0.9 or _sees(from, to):
		return [to]
	var start := nearest_free(from)
	var grid := _grid
	var ids := grid.get_id_path(_cell(start), _cell(nearest_free(to)))
	if ids.is_empty():
		if _tight == null:
			_tight = AStarGrid2D.new()
			_prepare(_tight)
			# Schraege Luecken liegen oft zwischen den Rasterfeldern; an den Kanten entlang schiebt stay_out()
			_tight.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ALWAYS
			_fill(_tight, TIGHT)
		grid = _tight
		ids = grid.get_id_path(_cell(start), _cell(nearest_free(to)))
	for id in ids:
		points.append(Vector2(id) * cell)
	points.append(to)
	# Unnoetige Ecken weglassen
	var out: PackedVector2Array = []
	var at := from
	var i := 0
	while i < points.size():
		var far := i
		for k in range(points.size() - 1, i, -1):
			if _sees(at, points[k], grid):
				far = k
				break
		at = points[far]
		out.append(at)
		i = far + 1
	return out


func nearest_free(to: Vector2) -> Vector2:
	if is_free(to):
		return to
	var best := origin
	var best_distance := INF
	# Erst in der Naehe suchen, dann immer weiter; so kostet ein grosser Garten nicht mehr als ein Kaefig
	var middle := _cell(to)
	var reach := 4
	var most := maxi(_grid.region.size.x, _grid.region.size.y) + maxi(absi(middle.x - _cell(origin).x), absi(middle.y - _cell(origin).y))
	while true:
		var cells := Rect2i(middle - Vector2i.ONE * reach, Vector2i.ONE * (reach * 2 + 1)).intersection(_grid.region)
		for x in range(cells.position.x, cells.end.x):
			for y in range(cells.position.y, cells.end.y):
				var at := Vector2(x, y) * cell
				if at.distance_squared_to(to) < best_distance and not _grid.is_point_solid(Vector2i(x, y)):
					best_distance = at.distance_squared_to(to)
					best = at
		if best_distance <= pow((reach - 1) * cell, 2.0) or reach > most:
			return best
		reach *= 2
	return best


## Gibt es einen begehbaren Weg?
func connects(from: Vector2, to: Vector2) -> bool:
	if not is_free(to):
		return false
	find_path(from, to)
	return _sees(from, to) or [_grid, _tight].any(func(grid: AStarGrid2D) -> bool: return grid != null and not grid.get_id_path(_cell(nearest_free(from)), _cell(to)).is_empty())


func random_point() -> Vector2:
	for i in 40:
		var at := origin + Vector2(randf_range(-0.5, 0.5), randf_range(-0.5, 0.5)) * size
		if is_free(at):
			return at
	return nearest_free(origin)


func _sees(from: Vector2, to: Vector2, grid := _grid) -> bool:
	var steps := ceili(from.distance_to(to) / (cell * 0.5))
	for i in range(1, steps + 1):
		if not _is_free_on(grid, from.lerp(to, float(i) / steps)):
			return false
	return true


func _cell(at: Vector2) -> Vector2i:
	return Vector2i((at / cell).round())


func _inside(at: Vector2) -> bool:
	return absf(at.x - origin.x) < size.x / 2.0 - _margin and absf(at.y - origin.y) < size.y / 2.0 - _margin


static func _distance_to_box(at: Vector2, center: Vector2, box: Vector2, yaw: float) -> float:
	var local := (at - center).rotated(yaw).abs() - box / 2.0
	return local.max(Vector2.ZERO).length()
