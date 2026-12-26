extends PetActivity
## Gaehnt, geht zum Schlafplatz und schlaeft, bis es ausgeruht ist.

signal fell_asleep
signal woke_up(rested: bool)

## Punkte je Sekunde Schlaf.
@export var rest_per_second := 0.6

var _asked := false


## Vom Kind schlafen geschickt; dann auch, wenn es nicht sehr muede ist.
func ask() -> void:
	_asked = true


func wish() -> float:
	var energy := needs.value(&"energy")
	if energy < 25.0:
		return 0.8
	return 0.25 if energy < 40.0 else 0.0


func run() -> void:
	var goal := 99.0 if _asked or needs.is_low(&"energy") else 90.0
	_asked = false
	if needs.value(&"energy") < 60.0:
		pet.life.gesture(&"yawn")
		if not await wait(2.4):
			return
	var bed := world.bed()
	if not bed.is_empty():
		if not await walk_to(bed.spot, bed.yaw, true):
			return
	if not await posture(&"sleep"):
		return
	fell_asleep.emit()
	needs.pace[&"energy"] = 0.0
	# Im Schlaf vergehen Hunger und Durst langsamer
	for need: StringName in [&"hunger", &"thirst", &"joy", &"affection", &"cleanliness"]:
		needs.pace[need] = 0.4
	var slept := 0.0
	while not cancelled and (needs.value(&"energy") < goal or slept < 8.0):
		var delta: float = await brain.ticked
		slept += delta
		needs.add(&"energy", rest_per_second * delta)
	needs.pace.clear()
	pet.life.go_to(&"stand")
	woke_up.emit(needs.value(&"energy") > 80.0)
	while pet.life.posture != &"stand" or pet.life.is_acting():
		await brain.ticked
