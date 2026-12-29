extends PetActivity
## Springt oder klettert auf ein Moebel, schaut sich von oben um, macht es sich bequem und rollt sich auch mal ein.

signal settled(seat: PetFlyer.Seat)

@export var pause := 38.0
## So lange bleibt es oben (Sekunden).
@export var stay := Vector2(9.0, 18.0)

var _asked := false
var _quiet_until := 12.0
var _clock := 0.0


func _process(delta: float) -> void:
	_clock += delta


func ask() -> void:
	_asked = true


func is_possible() -> bool:
	return not (pet.walker as PetClimber).seats().is_empty()


func wish() -> float:
	if _clock < _quiet_until or needs.is_low(&"energy") or not is_possible():
		return 0.0
	return 0.19


func run() -> void:
	_quiet_until = _clock + pause
	var asked := _asked
	_asked = false
	var walker := pet.walker as PetClimber
	var seats := walker.seats()
	if walker.seat != null:
		# Nicht dahin, wo es schon sitzt
		var elsewhere := seats.filter(func(one: PetFlyer.Seat) -> bool: return one.piece != walker.seat.piece or one.index != walker.seat.index)
		seats = elsewhere if not elsewhere.is_empty() else seats
	if seats.is_empty():
		return
	# Gern ganz hinauf
	var goal: PetFlyer.Seat = seats.pick_random()
	if randf() < 0.7:
		goal = PetFlyer.Seat.of(goal.piece, goal.piece.data.perches.size() - 1)
	walker.climb_to(goal, camera_spot() if asked or randf() < 0.5 else Vector2.INF)
	if not await walker.finished or cancelled:
		return
	settled.emit(walker.seat)
	for need in goal.piece.data.effects:
		needs.add(need, goal.piece.data.effects[need])
	pet.react(&"happy" if asked else &"curious", 5.0)
	if not await posture(&"sit") or not await wait(randf_range(2.0, 4.0)):
		return
	if randf() < 0.6:
		await posture(&"lie")
	if randf() < 0.35 and not cancelled:
		pet.life.gesture(&"purr")
	await wait(randf_range(stay.x, stay.y))
