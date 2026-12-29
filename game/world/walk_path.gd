class_name WalkPath
extends RefCounted
## Ein fester Weg aus Punkten, auf dem ein Tier begleitet wird: am Strick (Lead), spaeter vielleicht mit Reiter. Orte auf
## dem Weg sind Meter ab dem Anfang.

const STEP := 0.1

var points: PackedVector2Array = []
var length := 0.0

var _until: PackedFloat32Array = []


## offset = so weit liegt der ganze Weg verschoben.
func _init(from: PackedVector2Array, offset := Vector2.ZERO) -> void:
	for point in from:
		points.append(point + offset)
	_until.append(0.0)
	for i in range(1, points.size()):
		length += points[i - 1].distance_to(points[i])
		_until.append(length)


func at(meters: float) -> Vector2:
	meters = clampf(meters, 0.0, length)
	for i in range(1, points.size()):
		if meters <= _until[i]:
			return points[i - 1].lerp(points[i], inverse_lerp(_until[i - 1], _until[i], meters))
	return points[-1]


## Dorthin geht es hier weiter.
func way(meters: float) -> Vector2:
	return (at(meters + 0.25) - at(meters - 0.25)).normalized()


## Die Stelle auf dem Weg, die einem Ort am naechsten liegt, aber nur in diesem Stueck rund um from.
func nearest(to: Vector2, from: float, back: float, ahead: float) -> float:
	var best := from
	var least := at(from).distance_squared_to(to)
	var meters := maxf(from - back, 0.0)
	while meters <= minf(from + ahead, length):
		var far := at(meters).distance_squared_to(to)
		if far < least:
			least = far
			best = meters
		meters += STEP
	return best
