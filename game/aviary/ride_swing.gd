extends BirdActivity
## Setzt sich auf die Schaukel und holt Schwung.

signal swung

const JOY_PER_PUMP := 3.5

var _asked := false
var _quiet_until := 15.0
var _clock := 0.0


func _process(delta: float) -> void:
	_clock += delta


func ask() -> void:
	_asked = true


func wish() -> float:
	if _clock < _quiet_until or needs.is_low(&"energy") or aviary.surroundings().find_role(&"swing") == null:
		return 0.0
	return 0.21 if needs.value(&"joy") < 80.0 else 0.14


func run() -> void:
	_quiet_until = _clock + 50.0
	var pumps := 5 if _asked else 3
	_asked = false
	var found := aviary.surroundings().with_role(&"swing").filter(func(piece: Furnishing.Placed) -> bool:
		return aviary.is_seat_free(PetFlyer.Seat.of(piece, 0, 1.0 / aviary.scale_in_room if aviary.is_out else 1.0)))
	if found.is_empty():
		return
	var swing: Furnishing.Placed = found.pick_random()
	if not await fly_to(PetFlyer.Seat.of(swing, 0, 1.0 / aviary.scale_in_room if aviary.is_out else 1.0)):
		return
	pet.react(&"happy", 14.0)
	var hanging := swing.node as HangingPiece
	for i in pumps:
		pet.life.act(&"pump")
		var left := 3.2
		while left > 0.0:
			var delta: float = await brain.ticked
			left -= delta
			if cancelled or not is_instance_valid(hanging):
				return
			# Schwung holen, solange es in dieselbe Richtung geht
			var way := signf(hanging.speed.x) if absf(hanging.speed.x) > 0.02 else 1.0
			if hanging.tilt.length() < hanging.farthest_tilt() * 0.8:
				hanging.push(Vector2(way * 0.55 * delta, 0.0))
		needs.add(&"joy", JOY_PER_PUMP)
	swung.emit()
	await wait(3.0)
