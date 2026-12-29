extends PetActivity
## Haelt still und geniesst, solange das Kind streichelt, buerstet oder waescht.

## Sekunden, die es nach der letzten Beruehrung noch wartet.
const PATIENCE := 2.5

var _until := 0.0
var _clock := 0.0


func _process(delta: float) -> void:
	_clock += delta


func touched() -> void:
	_until = _clock + PATIENCE


func can_be_interrupted() -> bool:
	return false


func run() -> void:
	if pet.life.is_moving():
		await posture(&"stand")
	var sat := pet.life.posture == &"sit"
	var time := 0.0
	var purrs := pet.life.player.has_animation(&"purr")
	while _clock < _until and not cancelled:
		time += await brain.ticked
		if purrs and time > 1.2 and not pet.life.is_acting():
			pet.life.gesture(&"purr")
		if time > 6.0 and not sat:
			sat = true
			await posture(&"sit")
	if time > 5.0 and not cancelled and pet.life.posture == &"stand":
		await perform(&"joy")
