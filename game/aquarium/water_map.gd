class_name WaterMap
extends RoomMap
## Der freie Raum im Wasser. Wie RoomMap, nur mit Hoehe: Wege fuehren auch ueber und unter Hindernissen hindurch.
## Orte sind (x, y, z) in Metern des Aquariums, y = 0 ist die Oberkante des Bodengrunds.

## Maschenweite des Netzes und Schrittweite beim Vorausschauen.
var grid := 0.42
var look_step := 0.15

## Wasserstand ueber dem Boden.
var depth := 2.7
## Tiefste und hoechste Koerpermitte und die Schicht dazwischen, in der er sich am liebsten aufhaelt (siehe AnimalData).
var from_ground := 0.5
var from_surface := 0.55
var layer := Vector2(0.0, 1.0)

var _boxes: Array = []
var _star := AStar3D.new()
var _count := Vector3i.ZERO
var _from := Vector3.ZERO
## Das Netz wird erst gebaut, wenn wieder jemand einen Weg braucht; beim Einrichten aendert sich viel auf einmal.
var _stale := true


func _init(room_size: Vector2, water_depth: float, radius: float) -> void:
	depth = water_depth
	super(room_size, radius)


## obstacles wie in RoomMap, mit der Hoehe als viertem Wert.
func set_obstacles(obstacles: Array, gates: Array = []) -> void:
	_boxes = obstacles
	_gates = gates
	_stale = true


## Tiefste und hoechste Mitte eines schwimmenden Fischs.
func lowest() -> float:
	return from_ground


func highest() -> float:
	return depth - from_surface


## Dieselbe Hoehe, aber in seiner liebsten Schicht.
func in_layer(height: float) -> float:
	return clampf(height, lerpf(lowest(), highest(), layer.x), lerpf(lowest(), highest(), layer.y))


func suit(animal: AnimalData) -> WaterMap:
	from_ground = animal.from_ground
	from_surface = animal.from_surface
	layer = animal.layer
	return self


func _limit() -> Vector2:
	return size / 2.0 - Vector2.ONE * (_margin + 0.1)


func contain(at: Vector3) -> Vector3:
	var limit := _limit()
	return at.clamp(Vector3(-limit.x, lowest(), -limit.y), Vector3(limit.x, highest(), limit.y))


func is_open(at: Vector3) -> bool:
	if not at.is_equal_approx(contain(at)):
		return false
	for box: Array in _boxes:
		var side := _distance_to_box(Vector2(at.x, at.z), box[0], box[1], box[2])
		var above := maxf(at.y - float(box[3]), 0.0)
		if Vector2(side, above).length() < _margin:
			return false
	return true


func random_open() -> Vector3:
	for i in 40:
		var at := contain(Vector3(randf_range(-0.5, 0.5) * size.x, lerpf(lowest(), highest(), randf_range(layer.x, layer.y)), randf_range(-0.5, 0.5) * size.y))
		if is_open(at):
			return at
	return nearest_open(Vector3(0, in_layer(highest()), 0))


func nearest_open(to: Vector3) -> Vector3:
	to = contain(to)
	if is_open(to):
		return to
	_build()
	if _star.get_point_count() == 0:
		return Vector3(to.x, highest(), to.z)
	return _star.get_point_position(_star.get_closest_point(to))


## Freie Stelle dicht ueber dem Bodengrund.
func resting_place(near: Vector3) -> Vector3:
	var best := nearest_open(Vector3(near.x, lowest(), near.z))
	for i in 30:
		var at := contain(Vector3(randf_range(-0.5, 0.5) * size.x, lowest(), randf_range(-0.5, 0.5) * size.y))
		if is_open(at) and (best.y > lowest() + 0.3 or at.distance_to(near) < best.distance_to(near)):
			best = at
	return best


## Eckpunkte des Weges ohne den Start.
func find_way(from: Vector3, to: Vector3) -> PackedVector3Array:
	if from.distance_to(to) < 0.6 or sees(from, to):
		return [to]
	_build()
	if _star.get_point_count() == 0:
		return [to]
	var points := _star.get_point_path(_star.get_closest_point(from), _star.get_closest_point(to))
	points.append(to)
	# Unnoetige Ecken weglassen
	var out: PackedVector3Array = []
	var at := from
	var i := 0
	while i < points.size():
		var far := i
		for k in range(points.size() - 1, i, -1):
			if sees(at, points[k]):
				far = k
				break
		at = points[far]
		out.append(at)
		i = far + 1
	return out


func sees(from: Vector3, to: Vector3) -> bool:
	var steps := ceili(from.distance_to(to) / look_step)
	for i in range(1, steps):
		if not is_open(from.lerp(to, float(i) / steps)):
			return false
	return true


## Hoechste Stelle unter einem Ort: Boden oder Oberseite einer Deko.
func floor_below(at: Vector2) -> float:
	var top := 0.0
	for box: Array in _boxes:
		if _distance_to_box(at, box[0], box[1], box[2]) < _margin * 0.8:
			top = maxf(top, box[3])
	return top


func _build() -> void:
	if not _stale:
		return
	_stale = false
	_star.clear()
	var limit := _limit()
	_from = Vector3(-limit.x, lowest(), -limit.y)
	var span := Vector3(limit.x, highest(), limit.y) - _from
	_count = Vector3i((span / grid).ceil()) + Vector3i.ONE
	var step := span / Vector3((_count - Vector3i.ONE).max(Vector3i.ONE))
	for x in _count.x:
		for y in _count.y:
			for z in _count.z:
				var at := _from + step * Vector3(x, y, z)
				if not is_open(at):
					continue
				var id := _id(x, y, z)
				_star.add_point(id, at)
				# Nur zu schon angelegten Nachbarn verbinden, dann ist jede Kante genau einmal da
				for dx in range(-1, 1):
					for dy in range(-1, 2):
						for dz in range(-1, 2):
							if dx == 0 and (dy > 0 or dy == 0 and dz >= 0):
								continue
							var n := Vector3i(x + dx, y + dy, z + dz)
							if n.x < 0 or n.y < 0 or n.z < 0 or n.y >= _count.y or n.z >= _count.z:
								continue
							var other := _id(n.x, n.y, n.z)
							if _star.has_point(other):
								_star.connect_points(id, other)


func _id(x: int, y: int, z: int) -> int:
	return x + _count.x * (y + _count.y * z)


# --- Dasselbe wie RoomMap fuer Verhalten, die nur (x, z) kennen; die Hoehe sucht sich PetSwimmer ------------------

func is_free(at: Vector2) -> bool:
	var limit := _limit()
	return absf(at.x) <= limit.x and absf(at.y) <= limit.y


func keep_inside(at: Vector2) -> Vector2:
	return at.clamp(-_limit(), _limit())


func nearest_free(to: Vector2) -> Vector2:
	return keep_inside(to)


func random_point() -> Vector2:
	var at := random_open()
	return Vector2(at.x, at.z)


func find_path(_from_spot: Vector2, to: Vector2) -> PackedVector2Array:
	return [to]
