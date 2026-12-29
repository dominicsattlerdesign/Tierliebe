class_name Doorway
extends RefCounted
## Eine Tuer zwischen zwei Bereichen der Welt (WorldMap). Hindurch geht es nur auf der geraden Linie zwischen den beiden
## Punkten und nur, solange sie offen ist.

signal changed

## Nummern der Bereiche in WorldMap.areas.
var from := 0
var to := 1
## Punkt vor der Tuer im einen und im anderen Bereich (x, z).
var here := Vector2.ZERO
var there := Vector2.ZERO
## So weit neben der Mitte darf ein Tier hindurch.
var half_width := 0.35
var is_open := true:
	set(value):
		if value != is_open:
			is_open = value
			changed.emit()


func _init(area_from: int, area_to: int, point_here: Vector2, point_there: Vector2) -> void:
	from = area_from
	to = area_to
	here = point_here
	there = point_there


## Die Punkte in der Reihenfolge, in der man sie aus diesem Bereich kommend erreicht.
func way_from(area: int) -> PackedVector2Array:
	return [here, there] if area == from else [there, here]


func beyond(area: int) -> int:
	return to if area == from else from


## Der naechste Punkt im Durchgang.
func nearest(at: Vector2) -> Vector2:
	var middle := Geometry2D.get_closest_point_to_segment(at, here, there)
	return middle + (at - middle).limit_length(half_width)
