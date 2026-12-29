extends PetActivity
## Kratzt am Stamm oder auf dem Brett: an allem, was als Auftritt scratch oder knead hat.

signal scratched(item: ItemData)

const CLIPS: Array[StringName] = [&"scratch", &"knead"]
## Am Stamm rueckt es beim Aufrichten so weit vor und danach wieder zurueck.
const STEP_IN := 0.5

@export var pause := 50.0

var _asked := false
var _quiet_until := 22.0
var _clock := 0.0


func _process(delta: float) -> void:
	_clock += delta


func ask() -> void:
	_asked = true


func _places() -> Array[Furnishing.Placed]:
	return world.furnishing.placed.filter(func(piece: Furnishing.Placed) -> bool: return piece.data.play_clip in CLIPS and world.furnishing.can_use(piece))


func is_possible() -> bool:
	return not _places().is_empty()


func wish() -> float:
	return 0.17 if _clock > _quiet_until and not needs.is_low(&"energy") and is_possible() else 0.0


func run() -> void:
	_quiet_until = _clock + pause
	var asked := _asked
	_asked = false
	var places := _places()
	if places.is_empty():
		return
	var place: Furnishing.Placed = places.pick_random()
	var spot := place.beside(Vector2(0, place.data.use_from))
	if not await walk_to(spot, PetWalker.yaw_to(spot, place.spot), true, asked):
		return
	var clip := place.data.play_clip
	for i in 2 if asked else 1:
		if clip == &"scratch":
			if not await perform_moving(clip, _step_in):
				return
		elif not await perform(clip):
			return
	needs.add(&"joy", 5.0)
	scratched.emit(place.data)
	pet.react(&"happy", 4.0)
	if randf() < 0.5:
		await perform(&"stretch")


func _step_in(t: float) -> float:
	return STEP_IN * (smoothstep(0.05, 0.55, t) - smoothstep(3.15, 3.7, t))
