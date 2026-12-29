extends WaterActivity
## Besucht seine Verstecke: in der Hoehle umdrehen und herausschauen, durch den Torbogen des Schlosses schwimmen.

signal visited(piece: Furnishing.Placed)

const INSIDE := 0.58

## Dort ist er gerade drin oder auf dem Weg dorthin.
var place: Furnishing.Placed

var _quiet_until := 15.0
var _clock := 0.0


func _process(delta: float) -> void:
	_clock += delta


func wish() -> float:
	return 0.19 if _clock > _quiet_until and not needs.is_low(&"energy") and not _places().is_empty() else 0.0


func _places() -> Array[Furnishing.Placed]:
	return world.furnishing.placed.filter(func(piece: Furnishing.Placed) -> bool: return piece.data.role in [&"hide", &"arch"] and _open_side(piece) != 0.0 and not _is_taken(piece))


## Ein Versteck ist besetzt, solange ein anderer Fisch es besucht.
func _is_taken(piece: Furnishing.Placed) -> bool:
	return (world.home as PetHome).inmates().any(func(fish: PetHome) -> bool:
		return fish != world.home and fish.brain.is_doing(^"Hide") and fish.brain.find(^"Hide").place == piece)


## Von welcher Seite er hineinkommt: 1 vorn, -1 hinten (nur Torbogen), 0 gar nicht.
func _open_side(piece: Furnishing.Placed) -> float:
	if _door(piece, 1.0) != Vector3.INF:
		return 1.0
	return -1.0 if piece.data.role == &"arch" and _door(piece, -1.0) != Vector3.INF else 0.0


## Freier Punkt vor (1) oder hinter (-1) der Oeffnung, sonst INF.
func _door(piece: Furnishing.Placed, side: float) -> Vector3:
	var at := piece.beside(Vector2(0, piece.data.entrance * side))
	var door := Vector3(at.x, INSIDE, at.y)
	return door if water.is_open(door) else Vector3.INF


func run() -> void:
	_quiet_until = _clock + 40.0
	var places := _places()
	if places.is_empty():
		return
	var piece: Furnishing.Placed = places.pick_random()
	place = piece
	var side := _open_side(piece)
	if piece.data.role == &"arch" and side > 0.0 and randf() < 0.5 and _door(piece, -1.0) != Vector3.INF:
		side = -1.0
	var enter := _door(piece, side)
	var inside := Vector3(piece.spot.x, INSIDE, piece.spot.y)
	if not await swim_to(enter, toward(enter, inside), true):
		return
	var leave := _door(piece, -side)
	if piece.data.role == &"arch" and leave != Vector3.INF:
		if not await swim_to(leave, NAN, false, false, true):
			return
	else:
		# Rueckwaerts kann er nicht: hinein, umdrehen, herausschauen
		if not await swim_to(inside, NAN, true, false, true):
			return
		if not await look_at_point(Vector2(enter.x, enter.z)):
			return
		pet.react(&"curious", 5.0)
		await wait(randf_range(3.0, 6.0))
		if cancelled or not await swim_to(enter, NAN, false, false, true):
			return
	for need in piece.data.effects:
		needs.add(need, piece.data.effects[need])
	visited.emit(piece)
