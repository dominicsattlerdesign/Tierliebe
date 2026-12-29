class_name RoomAir
extends AirSpace
## Der Luftraum des ganzen Zimmers. Anders als in der Voliere ist fast alles frei: Meist geht es geradeaus oder in einem
## Bogen ueber die Moebel, das grobe Netz ist nur fuer Notfaelle. In die Voliere fuehrt nur die Tuer.

## So hoch ueber einem Sitzplatz beginnt und endet der freie Weg.
const LIFT := 0.85
## Nahe der Tuer fliegt er langsam, um genau hindurchzukommen.
const DOOR_SPEED := 2.1

## Kasten der Voliere als [Mitte, Groesse, Drehung, Oberkante]; leer = keine Tuer.
var cage: Array = []
## Punkte vor und hinter der Tuer, in Fusshoehe.
var door_inside := Vector3.INF
var door_outside := Vector3.INF


func _init(room_size: Vector2, height: float) -> void:
	super(room_size, height, AviaryMap.WINGS)
	grid = 1.6
	look_step = 0.3
	body = 0.5


func speed_limit(at: Vector3) -> float:
	var near := minf(at.distance_to(door_inside), at.distance_to(door_outside)) if not cage.is_empty() else INF
	return remap(clampf(near, 1.6, 5.0), 1.6, 5.0, DOOR_SPEED, 6.0)


func _in_cage(at: Vector3) -> bool:
	return not cage.is_empty() and at.y < float(cage[3]) - 0.2 and _distance_to_box(Vector2(at.x, at.z), cage[0], cage[1], cage[2]) <= 0.0


func find_way(from: Vector3, to: Vector3) -> PackedVector3Array:
	var starts_in := _in_cage(from)
	var ends_in := _in_cage(to)
	if starts_in and ends_in:
		return [to]
	var way: PackedVector3Array = []
	if starts_in:
		way.append(door_outside)
	way.append_array(_open_way(door_outside if starts_in else from, door_outside if ends_in else to))
	if ends_in:
		way.append(to)
	return way


func _open_way(from: Vector3, to: Vector3) -> PackedVector3Array:
	var way: PackedVector3Array = []
	var start := from
	if not is_open(from):
		start = from + Vector3.UP * LIFT
		way.append(start)
	var end := to if is_open(to) else to + Vector3.UP * (LIFT - PetFlyer.ABOVE)
	way.append_array(_free_way(start, end))
	if end != to:
		way.append(to)
	return way


func _free_way(from: Vector3, to: Vector3) -> PackedVector3Array:
	if sees(from, to):
		return [to]
	# Im Bogen darueber hinweg: erst flach, dann hoeher; je schraeger, desto schoener
	var low := maxf(from.y, to.y)
	for high: float in [low + 0.8, low + 2.0, highest() * 0.62, highest() * 0.8, highest() * 0.95]:
		if high > highest():
			continue
		for share: float in [0.3, 0.12, 0.0]:
			var a := from.lerp(to, share)
			var b := to.lerp(from, share)
			a.y = maxf(high, from.y)
			b.y = maxf(high, to.y)
			if sees(from, a) and sees(a, b) and sees(b, to):
				return [a, b, to]
	for i in 60:
		var by := random_open()
		if sees(from, by) and sees(by, to):
			return [by, to]
	return super.find_way(from, to)


func sees(from: Vector3, to: Vector3) -> bool:
	return is_open(to) and super(from, to)
