extends WaterActivity
## Besucht einen anderen Fisch im Becken und begruesst ihn.

@export var clip: StringName = &"inspect"
@export var likes := 0.18
@export var pause := 26.0

var _quiet_until := 9.0
var _clock := 0.0


func _process(delta: float) -> void:
	_clock += delta


func _others() -> Array[PetHome]:
	return (world.home as PetHome).inmates().filter(func(fish: PetHome) -> bool: return fish != world.home and fish.pet.life.heading_for() != &"sleep")


func wish() -> float:
	return likes if _clock > _quiet_until and not needs.is_low(&"energy") and not _others().is_empty() else 0.0


func run() -> void:
	_quiet_until = _clock + pause * randf_range(0.7, 1.4)
	var others := _others()
	if others.is_empty():
		return
	var friend: PetHome = others.pick_random()
	var there := friend.pet.model.position
	var way := pet.model.position - there
	way.y = 0.0
	way = way.normalized() if way.length() > 0.05 else Vector3.RIGHT
	if not await swim_to(water.nearest_open(there + way * (pet.animal.eat_reach + friend.animal.eat_reach)), NAN, false):
		return
	there = friend.pet.model.position
	if not await look_at_point(Vector2(there.x, there.z)):
		return
	pet.react(&"happy", 4.0)
	friend.pet.react(&"curious", 3.0)
	await perform(clip)
	needs.add(&"joy", 1.5)
	friend.needs.add(&"joy", 1.0)
