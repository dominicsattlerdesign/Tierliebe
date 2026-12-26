extends PetActivity
## Eine kleine Angewohnheit wie Schnuppern oder Putzen: ein Auftritt an Ort und Stelle.

@export var clip: StringName
@export var likes := 0.12
@export var pause := 30.0
## Was es ihm bringt.
@export var effects: Dictionary[StringName, float] = {}

var _quiet_until := 5.0
var _clock := 0.0


func _process(delta: float) -> void:
	_clock += delta


func wish() -> float:
	return likes if _clock > _quiet_until and not needs.is_low(&"energy") else 0.0


func run() -> void:
	_quiet_until = _clock + pause * randf_range(0.7, 1.3)
	if await perform(clip):
		for need in effects:
			needs.add(need, effects[need])
		await wait(randf_range(0.5, 2.0))
