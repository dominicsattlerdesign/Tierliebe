extends PetActivity
## Gaehnt, geht zum Schlafplatz und schlaeft, bis es ausgeruht ist.

signal fell_asleep
signal woke_up(rested: bool)

## Punkte je Sekunde Schlaf.
@export var rest_per_second := 0.6
## Nachtaktive Tiere doesen tagsueber so lange (Sekunden) und bleiben danach eine Weile wach.
@export var nap := Vector2(25.0, 50.0)
@export var awake_after_nap := 100.0

var _asked := false
var _awake_until := 20.0
var _clock := 0.0


func _process(delta: float) -> void:
	_clock += delta


## Vom Kind schlafen geschickt; dann auch, wenn es nicht sehr muede ist.
func ask() -> void:
	_asked = true


func wish() -> float:
	var energy := needs.value(&"energy")
	if energy < 25.0:
		return 0.8
	if energy < 40.0:
		return 0.25
	return 0.2 if _wants_nap() else 0.0


func _wants_nap() -> bool:
	return pet.animal.nocturnal and _clock > _awake_until and not world.is_dusk_or_night()


func run() -> void:
	var shortest := randf_range(nap.x, nap.y) if _wants_nap() and not _asked else 8.0
	var goal := 99.0 if _asked or needs.is_low(&"energy") else 90.0
	var chosen := _asked
	_asked = false
	if needs.value(&"energy") < 60.0:
		pet.life.gesture(&"yawn")
		if not await wait(2.4):
			return
	# Eine Katze rollt sich auch gern dort oben ein, wo sie gerade sitzt
	var bed := {} if pet.walker is PetClimber and pet.walker.is_perched() and not chosen else world.bed()
	if not bed.is_empty():
		if not await walk_to(bed.spot, bed.yaw, true):
			return
	elif not world.fellows().is_empty() and not pet.walker.is_perched():
		# Alle Betten sind belegt: irgendwo, wo es niemandem im Weg liegt
		if pet.walker is PetFlyer:
			pet.walker.go_near(pet.model.position)
			if not await pet.walker.finished or cancelled:
				return
		elif not await walk_to(world.waiting_spot()):
			return
	elif pet.walker is PetSwimmer:
		# Ein Fisch ruht an einer freien Stelle dicht ueber dem Boden
		(pet.walker as PetSwimmer).swim_to((world.map as WaterMap).resting_place(pet.model.position))
		if not await pet.walker.finished or cancelled:
			return
	if not await posture(&"sleep"):
		return
	fell_asleep.emit()
	needs.pace[&"energy"] = 0.0
	# Im Schlaf vergehen Hunger und Durst langsamer oder gar nicht
	for need: StringName in [&"hunger", &"thirst", &"joy", &"affection", &"cleanliness", &"water", &"warmth"]:
		needs.pace[need] = pet.animal.asleep_pace
	var slept := 0.0
	while not cancelled and (needs.value(&"energy") < goal or slept < shortest):
		var delta: float = await brain.ticked
		slept += delta
		needs.add(&"energy", rest_per_second * delta)
	needs.pace.clear()
	_awake_until = _clock + awake_after_nap
	pet.life.go_to(&"stand")
	woke_up.emit(needs.value(&"energy") > 80.0)
	while pet.life.posture != &"stand" or pet.life.is_acting():
		await brain.ticked
