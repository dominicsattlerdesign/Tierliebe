extends PetActivity
## Zupft Heu aus der Raufe. Stillt nur den kleinen Hunger; satt macht erst der Napf.

signal nibbled

## Mehr als so satt wird es vom Heu allein nicht.
const FULL := 75.0

## Damit zupft es.
@export var clip: StringName = &"browse"

var _asked := false
var _quiet_until := 15.0
var _clock := 0.0


func _process(delta: float) -> void:
	_clock += delta


func ask() -> void:
	_asked = true


func wish() -> float:
	if _clock < _quiet_until or world.usable(&"hay").is_empty():
		return 0.0
	return 0.3 if needs.value(&"hunger") < 45.0 else 0.19


func run() -> void:
	_quiet_until = _clock + 45.0
	var asked := _asked
	_asked = false
	var racks := world.usable(&"hay")
	if racks.is_empty():
		return
	var rack: Furnishing.Placed = racks.pick_random()
	var spot := rack.beside(Vector2(0, rack.data.use_from))
	if world.is_spot_taken(spot, 0.8):
		return
	if not await walk_to(spot, PetWalker.yaw_to(spot, rack.spot), true, asked):
		return
	for i in 3 if asked else 2:
		if not await perform(clip):
			return
		for need in rack.data.effects:
			var gain: float = rack.data.effects[need] / 2.0
			needs.add(need, minf(gain, maxf(FULL - needs.value(need), 0.0)) if need == &"hunger" else gain)
	nibbled.emit()
	pet.react(&"happy", 4.0)
