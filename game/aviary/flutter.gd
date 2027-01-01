extends BirdActivity
## Fliegt durch die Voliere, meist von Stange zu Stange. Auf dem Klettermast geht es Sprosse fuer Sprosse hinauf.

var _asked: PetFlyer.Seat
var _quiet_until := 0.0
var _clock := 0.0


func _process(delta: float) -> void:
	_clock += delta


## Vom Kind auf eine bestimmte Stange geschickt.
func ask(seat: PetFlyer.Seat) -> void:
	_asked = seat


## Vom Kind auf einen Platz in der Voliere geschickt? Dafuer bleibt er drin.
func is_asked_inside() -> bool:
	return _asked != null and _asked.zoom == 1.0


func wish() -> float:
	if needs.is_low(&"energy"):
		return 0.04
	# Nach einem Flug kommen auch andere Dinge dran
	if _clock < _quiet_until:
		return 0.06
	# Draussen gibt es viel zu entdecken
	return remap(needs.value(&"joy"), 0.0, 100.0, 0.07, 0.19) + (0.03 if aviary.is_out else 0.0)


func can_be_interrupted() -> bool:
	return _asked == null


func run() -> void:
	if _asked != null:
		var seat := _asked
		_asked = null
		if await fly_to(seat):
			pet.react(&"happy", 3.0)
			await wait(4.0)
		return
	_quiet_until = _clock + (randf_range(20.0, 32.0) if aviary.is_out else randf_range(22.0, 40.0))
	var lively := needs.value(&"joy") > 60.0 and needs.value(&"energy") > 45.0
	var goal := some_seat()
	if goal == null or not aviary.is_out and randf() < 0.2:
		await walk_to(world.random_spot())
		await wait(randf_range(1.5, 4.0))
		return
	if goal.piece.data.perches.size() > 2 and randf() < 0.7:
		for i in goal.piece.data.perches.size():
			if not aviary.is_seat_free(PetFlyer.Seat.of(goal.piece, i, goal.zoom)):
				continue
			if not await fly_to(PetFlyer.Seat.of(goal.piece, i, goal.zoom)) or not await wait(randf_range(0.6, 1.6)):
				return
		needs.add(&"joy", 3.0)
	elif not await fly_to(goal):
		return
	if lively and randf() < 0.3:
		await perform(&"flap")
	if randf() < 0.55:
		await posture(&"sit")
	await wait(randf_range(4.0, 9.0))
