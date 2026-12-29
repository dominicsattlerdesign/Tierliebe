extends PetActivity
## Legt sich zwischendurch in eins seiner Betten oder in die Huette und schaut in die Gegend.

@export var likes := 0.16
@export var pause := 110.0

var _clock := 0.0
var _quiet_until := 30.0


func _process(delta: float) -> void:
	_clock += delta


func wish() -> float:
	return likes if _clock > _quiet_until and not world.furnishing.usable(&"bed").is_empty() else 0.0


func run() -> void:
	_quiet_until = _clock + pause * randf_range(0.7, 1.3)
	var beds := world.furnishing.usable(&"bed")
	if beds.is_empty():
		return
	var bed: Furnishing.Placed = beds.pick_random()
	if await walk_to(bed.spot, bed.yaw, true) and await posture(&"lie"):
		needs.add(&"energy", 3.0)
		await wait(randf_range(10.0, 20.0))
