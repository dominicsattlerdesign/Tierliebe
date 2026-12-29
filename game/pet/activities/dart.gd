extends WaterActivity
## Schiesst ploetzlich los, haelt an, schiesst weiter.

@export var likes := 0.15
@export var pause := 14.0
@export var times := Vector2i(1, 3)

var _quiet_until := 8.0
var _clock := 0.0


func _process(delta: float) -> void:
	_clock += delta


func wish() -> float:
	return likes if _clock > _quiet_until and needs.value(&"joy") > 35.0 and not needs.is_low(&"energy") and not needs.is_low(&"water") else 0.0


func run() -> void:
	_quiet_until = _clock + pause * randf_range(0.7, 1.4)
	for i in randi_range(times.x, times.y):
		if not await swim_to(water.random_open(), NAN, false, true) or not await wait(randf_range(0.2, 0.7)):
			return
