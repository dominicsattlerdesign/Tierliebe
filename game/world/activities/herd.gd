extends OutdoorActivity
## Huetehund: Umkreist ein anderes Tier auf der Wiese in weitem Bogen, setzt sich dann hin und passt auf. Es jagt nie
## und kommt nie zu nah.

const APART := 2.1

## Auf wen es gerade aufpasst.
var friend: PetHome

var home: PetHome:
	get: return outing.home


func _init() -> void:
	likes = 0.2
	pause = 80.0


func _flock() -> Array[PetHome]:
	var flock: Array[PetHome] = []
	for other in outing.others.call():
		if other != home and other.is_outside() and other.pet.life != null and other.pet.life.posture != &"sleep":
			flock.append(other)
	return flock


func wish() -> float:
	return super() if needs.value(&"energy") > 45.0 and not _flock().is_empty() else 0.0


func _spot_of(other: PetHome) -> Vector2:
	var at := home.to_local(other.pet.model.global_position)
	return Vector2(at.x, at.z)


func run() -> void:
	rest_after()
	var flock := _flock()
	if flock.is_empty():
		return
	friend = flock.pick_random()
	pet.react(&"curious", 12.0)
	gaze().watch(friend.pet)
	var start := (pet.spot() - _spot_of(friend)).angle()
	var way := 1.0 if randf() < 0.5 else -1.0
	for i in range(1, 5):
		var goal := _spot_of(friend) + Vector2.from_angle(start + way * i * TAU / 5.0) * APART
		if not friend.is_outside() or not await walk_to(world.map.nearest_free(world.map.keep_inside(goal)), NAN, false, true):
			gaze().rest()
			return
	if await look_at_point(_spot_of(friend)):
		if randf() < 0.5:
			await perform(&"bark")
		if await posture(&"lie" if randf() < 0.4 else &"sit"):
			await wait(randf_range(4.0, 7.0))
		needs.add(&"joy", 5.0)
	gaze().rest()
