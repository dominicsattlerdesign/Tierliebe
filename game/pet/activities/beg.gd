extends PetActivity
## Zeigt dem Kind, dass Futter oder Wasser fehlt: geht zum leeren Napf, schaut hinein und dann zum Kind.

signal asking(need: StringName)

@export var pause := 40.0

var _quiet_until := 0.0
var _clock := 0.0


func _process(delta: float) -> void:
	_clock += delta


func wish() -> float:
	return 0.55 if _clock > _quiet_until and _missing() else 0.0


func _missing() -> StringName:
	if needs.is_low(&"hunger") and not world.feeding.has_food():
		return &"hunger"
	if needs.is_low(&"thirst") and not world.feeding.has_water():
		return &"thirst"
	# Truebes Wasser meldet einer fuer alle im Becken
	if needs.is_low(&"water") and (world.home as PetHome).host() == world.home:
		return &"water"
	if needs.is_low(&"warmth") and (world.home as Terrarium).comfort() < 0.5 and world.furnishing.find_role(&"heat") != null:
		return &"warmth"
	return &""


func run() -> void:
	var need := _missing()
	_quiet_until = _clock + pause
	if not need:
		return
	var place := world.beside(world.furnishing.find_role(&"heat"), 0.7) if need == &"warmth" else world.feeding.food_spot(0.7) if need == &"hunger" else world.feeding.water_spot(0.7)
	if not await walk_to(place.spot, place.yaw):
		return
	pet.behaviour_mood = &"sad"
	if not await wait(1.8):
		return
	asking.emit(need)
	if not await look_at_point(camera_spot()):
		return
	pet.life.gesture(&"lick" if need in [&"hunger", &"warmth"] else &"pant" if need == &"thirst" else &"yawn")
	if await posture(&"sit"):
		await wait(6.0)
