extends PetActivity
## Interessiert sich fuer ein bestimmtes anderes Tier: geht im eigenen Gehege so nah wie moeglich hin, reckt sich,
## schaut zu und freut sich mit. Horcht auf, wenn das andere einen Ton macht, und achtet auf seine Bewegungen.
## Hinueber kommt es nie; Meetings verbindet dieses Verhalten mit den anderen Tieren.

signal watched(other: PetHome)

## Tierart, die es spannend findet.
@export var neighbour: StringName
## Weitere; von allen, die da sind, sucht es sich jedes Mal eins aus.
@export var also: Array[StringName] = []
## Damit meldet es sich, wenn drueben nichts los ist.
@export var call_clip: StringName = &"wheek"
@export var pause := 40.0
## So lange schaut es hoechstens zu.
@export var patience := 14.0

var home: PetHome
var gaze: GazeLayer
var homes: Array[PetHome] = []

var _quiet_until := 20.0
var _heard_until := 0.0
var _heard: PetHome
## Wem es als Naechstes zuschaut.
var _chosen: PetHome
var _clock := 0.0


func _process(delta: float) -> void:
	_clock += delta


## Ein Ton von nebenan macht es neugierig.
func hear(from: PetHome) -> void:
	if _is_interesting(from):
		_heard = from
		_heard_until = _clock + 6.0
		_quiet_until = minf(_quiet_until, _clock + 1.0)


func wish() -> float:
	var other := _neighbour()
	if other == null or _clock < _quiet_until or needs.is_low(&"energy") or other.pet.life == null or other.pet.life.posture == &"sleep":
		return 0.0
	return 0.17 + (0.14 if _clock < _heard_until else 0.0) + (0.07 if _is_lively(other) else 0.0)


func run() -> void:
	_quiet_until = _clock + pause
	var other := _neighbour()
	_chosen = null
	if other == null:
		return
	pet.react(&"curious", 8.0)
	pet.walker.go_near(home.meeting_point(other) if home.is_outside() else home.to_local(other.pet.model.global_position))
	if not await pet.walker.finished or cancelled:
		return
	gaze.watch(other.pet)
	if await look_at_point(_spot_of(other)) and await perform(&"peek"):
		await _look_on(other)
	gaze.rest()


## Schaut zu und macht mit, sobald drueben etwas los ist.
func _look_on(other: PetHome) -> void:
	var left := patience
	var greeted := false
	while left > 0.0 and not cancelled:
		left -= await brain.ticked
		if other.pet.life.posture == &"sleep":
			break
		if absf(angle_difference(pet.model.rotation.y, PetWalker.yaw_to(pet.spot(), _spot_of(other)))) > 0.8:
			await look_at_point(_spot_of(other))
		if not greeted and (_is_lively(other) or left < patience * 0.5):
			greeted = true
			var lively := _is_lively(other)
			pet.react(&"happy", 5.0)
			await perform(&"joy" if lively and not needs.is_low(&"joy") else call_clip if randf() < 0.5 else &"sniff")
			left -= 3.0
	if not cancelled:
		needs.add(&"joy", 4.0)
		watched.emit(other)


func _is_lively(other: PetHome) -> bool:
	return other.pet.life.is_moving() or other.pet.life.player.current_animation in [&"wheel", &"joy", &"play"]


func _neighbour() -> PetHome:
	if _clock < _heard_until and _is_there(_heard):
		return _heard
	if not _is_there(_chosen):
		var there := homes.filter(func(other: PetHome) -> bool: return _is_interesting(other) and _is_there(other))
		_chosen = null if there.is_empty() else there.pick_random()
	return _chosen


func _is_interesting(other: PetHome) -> bool:
	return other != home and (other.animal.id == neighbour or other.animal.id in also)


func _is_there(other: PetHome) -> bool:
	return is_instance_valid(other) and other.is_outside() == home.is_outside() and other.pet.life != null and other.pet.life.posture != &"sleep"


func _spot_of(other: PetHome) -> Vector2:
	var at := home.to_local(other.pet.model.global_position)
	return Vector2(at.x, at.z)
