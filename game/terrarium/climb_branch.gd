extends PetActivity
## Schlaengelt sich auf einen Kletterast, ruht oben und schaut sich um.

signal settled(piece: Furnishing.Placed)

@export var pause := 110.0
## So lange bleibt sie oben (Sekunden).
@export var stay := Vector2(12.0, 24.0)

var _asked := false
var _quiet_until := 18.0
var _clock := 0.0


func _process(delta: float) -> void:
	_clock += delta


func ask() -> void:
	_asked = true


func is_possible() -> bool:
	return not (pet.walker as PetSlither).branches().is_empty()


func wish() -> float:
	if _clock < _quiet_until or needs.is_low(&"energy") or pet.walker.is_perched() or not is_possible():
		return 0.0
	return 0.21


func run() -> void:
	_quiet_until = _clock + pause
	var asked := _asked
	_asked = false
	var walker := pet.walker as PetSlither
	var branches := walker.branches()
	if branches.is_empty():
		return
	var branch: Furnishing.Placed = branches.pick_random()
	walker.climb_to(branch)
	if not await walker.finished or cancelled:
		return
	settled.emit(branch)
	for need in branch.data.effects:
		needs.add(need, branch.data.effects[need])
	pet.react(&"happy" if asked else &"curious", 6.0)
	if not await perform(&"peek") or not await posture(&"sit"):
		return
	var left := randf_range(stay.x, stay.y)
	var next := 4.0
	while left > 0.0 and not cancelled:
		var delta: float = await brain.ticked
		left -= delta
		next -= delta
		if next <= 0.0:
			next = randf_range(4.0, 8.0)
			pet.life.gesture(&"lick")
