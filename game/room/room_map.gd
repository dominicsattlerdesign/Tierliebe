class_name RoomMap
extends RefCounted
## Grundriss des Raums: wo das Tier gehen darf und wie es hinkommt. Koordinaten sind (x, z) in Metern.

const CELL := 0.2

var size := Vector2(8.8, 7.0)

var _margin := 0.42
var _grid := AStarGrid2D.new()


func _init(room_size: Vector2, walk_radius: float) -> void:
	size = room_size
	_margin = walk_radius
	var half := Vector2i((size / 2.0 / CELL).ceil())
	_grid.region = Rect2i(-half, half * 2 + Vector2i.ONE)
	_grid.cell_size = Vector2(CELL, CELL)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()
	set_obstacles([])


## obstacles: Stellflaechen als [Mitte, Groesse, Drehung].
func set_obstacles(obstacles: Array) -> void:
	for x in range(_grid.region.position.x, _grid.region.end.x):
		for y in range(_grid.region.position.y, _grid.region.end.y):
			var at := Vector2(x, y) * CELL
			var blocked := not _inside(at)
			for box: Array in obstacles:
				blocked = blocked or _distance_to_box(at, box[0], box[1], box[2]) < _margin * 0.9
			_grid.set_point_solid(Vector2i(x, y), blocked)


func is_free(at: Vector2) -> bool:
	var cell := _cell(at)
	return _grid.is_in_boundsv(cell) and not _grid.is_point_solid(cell)


func keep_inside(at: Vector2) -> Vector2:
	var limit := size / 2.0 - Vector2.ONE * 0.3
	return at.clamp(-limit, limit)


## Eckpunkte des Weges, ohne den Start, mit dem genauen Ziel am Ende.
func find_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var points: PackedVector2Array = []
	# Ganz nah (von Napf zu Napf) geht es direkt, auch wenn die Moebel eng stehen
	if from.distance_to(to) < 0.9 or _sees(from, to):
		return [to]
	var start := nearest_free(from)
	var ids := _grid.get_id_path(_cell(start), _cell(nearest_free(to)))
	for id in ids:
		points.append(Vector2(id) * CELL)
	points.append(to)
	# Unnoetige Ecken weglassen
	var out: PackedVector2Array = []
	var at := from
	var i := 0
	while i < points.size():
		var far := i
		for k in range(points.size() - 1, i, -1):
			if _sees(at, points[k]):
				far = k
				break
		at = points[far]
		out.append(at)
		i = far + 1
	return out


func nearest_free(to: Vector2) -> Vector2:
	if is_free(to):
		return to
	var best := Vector2.ZERO
	var best_distance := INF
	for x in range(_grid.region.position.x, _grid.region.end.x):
		for y in range(_grid.region.position.y, _grid.region.end.y):
			var at := Vector2(x, y) * CELL
			if at.distance_squared_to(to) < best_distance and not _grid.is_point_solid(Vector2i(x, y)):
				best_distance = at.distance_squared_to(to)
				best = at
	return best


func random_point() -> Vector2:
	for i in 40:
		var at := Vector2(randf_range(-0.5, 0.5), randf_range(-0.5, 0.5)) * size
		if is_free(at):
			return at
	return nearest_free(Vector2.ZERO)


func _sees(from: Vector2, to: Vector2) -> bool:
	var steps := ceili(from.distance_to(to) / (CELL * 0.5))
	for i in range(1, steps + 1):
		if not is_free(from.lerp(to, float(i) / steps)):
			return false
	return true


func _cell(at: Vector2) -> Vector2i:
	return Vector2i((at / CELL).round())


func _inside(at: Vector2) -> bool:
	return absf(at.x) < size.x / 2.0 - _margin and absf(at.y) < size.y / 2.0 - _margin


static func _distance_to_box(at: Vector2, center: Vector2, box: Vector2, yaw: float) -> float:
	var local := (at - center).rotated(yaw).abs() - box / 2.0
	return local.max(Vector2.ZERO).length()
