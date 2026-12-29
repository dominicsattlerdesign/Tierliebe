class_name PracticeTricks
extends PetActivity
## Uebt mit dem Kind Kunststuecke. Am Anfang klappt es nur manchmal; ist ein Trick oft genug gelungen, sitzt er fuer
## immer, und das Tier zeigt ihn auch von selbst.

## Es hat es versucht.
signal tried(trick: TrickData, worked: bool)
## Ab jetzt kann es ihn.
signal learned(trick: TrickData)

const FIRST_CHANCE := 0.5
const BETTER := 0.15

## So gern zeigt es von sich aus, was es kann.
@export var likes := 0.13
@export var pause := 90.0

## Trick -> wie oft er schon gelungen ist.
var progress: Dictionary[StringName, int] = {}

var _wanted: TrickData
var _missed := false
var _clock := 0.0
var _quiet_until := 40.0


func _process(delta: float) -> void:
	_clock += delta


func ask(trick: TrickData) -> void:
	_wanted = trick


func knows(trick: TrickData) -> bool:
	return progress.get(trick.id, 0) >= trick.practice


func known() -> Array[TrickData]:
	return pet.animal.tricks.filter(knows)


## Schwere Kunststuecke gehen erst, wenn es genug leichte kann.
func is_open(trick: TrickData) -> bool:
	return known().size() >= trick.after


func wish() -> float:
	if _wanted == null and (_clock < _quiet_until or known().is_empty() or not (world.home as PetHome).is_visited or needs.is_low(&"energy")):
		return 0.0
	return likes


## Wuenscht sich das Kind gleich noch etwas, geht es ohne Umweg weiter.
func run() -> void:
	await _show()
	while not cancelled:
		var patience := 6.0
		while _wanted == null and patience > 0.0 and not cancelled:
			patience -= await brain.ticked
		if _wanted == null:
			return
		await _show()


func _show() -> void:
	var asked := _wanted != null
	var trick := _wanted if asked else known().pick_random() as TrickData
	_wanted = null
	_quiet_until = _clock + pause * randf_range(0.7, 1.3)
	if trick == null:
		return
	if pet.spot().distance_to(world.spot_near_player()) > 3.0 and not await walk_to(world.spot_near_player(), NAN, false, true):
		return
	if not await look_at_point(camera_spot()):
		return
	pet.react(&"curious", 3.0)
	# Zweimal hintereinander daneben geht es nie
	var works: bool = knows(trick) or _missed or randf() < FIRST_CHANCE + BETTER * progress.get(trick.id, 0)
	_missed = not works
	if not works:
		if await perform(&"tilt") and asked:
			needs.add(&"joy", 1.0)
			tried.emit(trick, false)
		return
	if trick.clip == &"":
		if not await posture(&"sit") or not await wait(2.5):
			return
	elif not await perform(trick.clip):
		return
	pet.react(&"happy", 5.0)
	needs.add(&"joy", 3.0)
	needs.add(&"energy", -1.0)
	if not asked:
		return
	var before := knows(trick)
	progress[trick.id] = mini(progress.get(trick.id, 0) + 1, trick.practice)
	tried.emit(trick, true)
	if knows(trick) and not before:
		learned.emit(trick)
		await perform(&"joy")


func to_save() -> Dictionary:
	var out := {}
	for id in progress:
		out[String(id)] = progress[id]
	return out


func from_save(saved: Dictionary) -> void:
	for id: Variant in saved:
		var trick: Array[TrickData] = pet.animal.tricks.filter(func(one: TrickData) -> bool: return String(one.id) == str(id))
		if not trick.is_empty() and (saved[id] is float or saved[id] is int):
			progress[trick[0].id] = clampi(int(saved[id]), 0, trick[0].practice)
