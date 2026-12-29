extends PetActivity
## Kommt zum Kind und schaut es an. Je enger die Freundschaft, desto oefter und desto froehlicher.

@export var bond: Bond

var _asked := false
var _quiet_until := 0.0
var _clock := 0.0


func _process(delta: float) -> void:
	_clock += delta


func ask() -> void:
	_asked = true


func wish() -> float:
	if _clock < _quiet_until or needs.is_low(&"energy"):
		return 0.0
	return 0.10 + 0.02 * bond.level()


func run() -> void:
	var asked := _asked
	_asked = false
	_quiet_until = _clock + 50.0
	if not await _approach(asked):
		return
	if not await look_at_point(camera_spot()):
		return
	var close := bond.level()
	pet.react(&"happy" if close >= 3 or asked else &"curious", 6.0)
	if close >= 5 and needs.value(&"joy") > 50.0 and randf() < 0.6:
		await perform(&"joy")
	if await posture(&"sit"):
		await wait(6.0)


func _approach(asked: bool) -> bool:
	return await walk_to(world.spot_near_player(), NAN, false, asked)
