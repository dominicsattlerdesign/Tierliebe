class_name WorldMap
extends RoomMap
## Grundriss aus mehreren Bereichen, die Tueren verbinden: Wohnzimmer und Garten. Alle Orte gelten in denselben
## Koordinaten, ein Tier laeuft also wirklich durch die Tuer; fuer PetWalker und die Verhalten ist es eine gewoehnliche
## RoomMap. Jeder Bereich behaelt sein eigenes Raster, damit ein verschobenes Moebel nur dort neu gerechnet wird.

var areas: Array[RoomMap] = []
var doors: Array[Doorway] = []


func _init(all_areas: Array[RoomMap], all_doors: Array[Doorway]) -> void:
	super(Vector2.ONE, 0.0)
	areas = all_areas
	doors = all_doors
	var bounds := Rect2(areas[0].origin - areas[0].size / 2.0, areas[0].size)
	for area in areas:
		bounds = bounds.merge(Rect2(area.origin - area.size / 2.0, area.size))
	size = bounds.size
	origin = bounds.get_center()


## In welchem Bereich liegt dieser Ort? Im Durchgang und ausserhalb zaehlt der naechste.
func area_at(at: Vector2) -> int:
	var best := 0
	for i in areas.size():
		if _apart(i, at) < _apart(best, at):
			best = i
	return best


func _apart(area: int, at: Vector2) -> float:
	return _distance_to_box(at, areas[area].origin, areas[area].size, 0.0)


## Hindernisse gehoeren immer zu einem Bereich: areas[i].set_obstacles(). Hierueber kommt nur der erste, das Zuhause.
func set_obstacles(obstacles: Array, gates: Array = []) -> void:
	if not areas.is_empty():
		areas[0].set_obstacles(obstacles, gates)


func is_free(at: Vector2) -> bool:
	return areas[area_at(at)].is_free(at)


## Drinnen bleiben, ausser im Durchgang einer offenen Tuer.
func keep_inside(at: Vector2) -> Vector2:
	var best := areas[area_at(at)].keep_inside(at)
	for door in doors:
		if door.is_open and door.nearest(at).distance_to(at) < best.distance_to(at):
			best = door.nearest(at)
	return best


func stay_out(from: Vector2, to: Vector2, goal: Vector2) -> Vector2:
	return areas[area_at(to)].stay_out(from, to, goal)


func door_of(at: Vector2) -> Vector2:
	return areas[area_at(at)].door_of(at)


func nearest_free(to: Vector2) -> Vector2:
	return areas[area_at(to)].nearest_free(to)


func random_point() -> Vector2:
	return areas[0].random_point()


## Kommt ein Tier dorthin, oder ist eine Tuer zu?
func can_reach(from: Vector2, to: Vector2) -> bool:
	return area_at(from) == area_at(to) or not _doors_between(area_at(from), area_at(to)).is_empty()


## Ist unterwegs eine Tuer zu, geht es nur bis dorthin, wo man im eigenen Bereich am naechsten dran ist.
func find_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var here := area_at(from)
	var goal := area_at(to)
	if here == goal:
		return areas[here].find_path(from, to)
	var way := _doors_between(here, goal)
	if way.is_empty():
		return areas[here].find_path(from, areas[here].nearest_free(areas[here].keep_inside(to)))
	var path: PackedVector2Array = []
	for door in way:
		var points := door.way_from(here)
		path.append_array(areas[here].find_path(from, points[0]))
		path.append(points[1])
		from = points[1]
		here = door.beyond(here)
	path.append_array(areas[here].find_path(from, to))
	return path


## Offene Tueren der Reihe nach, der kuerzeste Weg durch die wenigsten Bereiche; leer = keiner.
func _doors_between(from: int, to: int) -> Array[Doorway]:
	var ways: Array = [[from, [] as Array[Doorway]]]
	var seen := [from]
	while not ways.is_empty():
		var now: Array = ways.pop_front()
		for door in doors:
			if not door.is_open or not now[0] in [door.from, door.to] or door.beyond(now[0]) in seen:
				continue
			var way: Array[Doorway] = now[1].duplicate()
			way.append(door)
			if door.beyond(now[0]) == to:
				return way
			seen.append(door.beyond(now[0]))
			ways.append([door.beyond(now[0]), way])
	return []
