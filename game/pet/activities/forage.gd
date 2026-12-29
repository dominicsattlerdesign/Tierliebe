extends WaterActivity
## Wuehlt mit den Barteln im Bodengrund, erst hier, dann ein Stueck weiter.

@export var clip: StringName = &"dig"
@export var likes := 0.24
@export var pause := 12.0

var _quiet_until := 4.0
var _clock := 0.0


func _process(delta: float) -> void:
	_clock += delta


func wish() -> float:
	return likes if _clock > _quiet_until and not needs.is_low(&"energy") else 0.0


func run() -> void:
	_quiet_until = _clock + pause * randf_range(0.7, 1.4)
	for i in randi_range(1, 3):
		var near := pet.model.position + Vector3(randf_range(-1.4, 1.4), 0, randf_range(-1.0, 1.0))
		if not await swim_to(water.resting_place(near), NAN, false):
			return
		pet.life.act(clip)
		await wait(1.2)
		((world.home as PetHome).host() as Aquarium).bubbles.blow(pet.mouth_position(), 3, 0.08, 0.045)
		if not await act_done():
			return
	needs.add(&"joy", 1.5)
