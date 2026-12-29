class_name AirSpace
extends WaterMap
## Der Luftraum einer Voliere: WaterMap ohne Wasser. Hindernisse duerfen auch von oben hereinhaengen, dann nennt ihr
## fuenfter Wert die Unterkante. Orte meinen die Fuesse des Vogels.

## Fuesse bis Schopf, und so viel Luft bleibt unter der Decke.
const TALL := 1.0
const TOP_GAP := 0.2
## Fluegel duerfen an Moebeln vorbeistreifen, der Koerper nicht.
var body := 0.36


func lowest() -> float:
	return 0.12


func highest() -> float:
	return depth - TALL - TOP_GAP


func is_open(at: Vector3) -> bool:
	if not at.is_equal_approx(contain(at)):
		return false
	for box: Array in _boxes:
		var side := _distance_to_box(Vector2(at.x, at.z), box[0], box[1], box[2])
		var bottom: float = box[4] if box.size() > 4 else 0.0
		var gap := maxf(maxf(at.y - float(box[3]), bottom - at.y - TALL), 0.0)
		if Vector2(side, gap).length() < body:
			return false
	return true


## So schnell darf er hier hoechstens fliegen.
func speed_limit(_at: Vector3) -> float:
	return PetFlyer.TOP_SPEED
