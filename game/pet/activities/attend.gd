extends PetActivity
## Passt auf, was das Kind macht: setzt sich hin, folgt ihm mit den Augen, legt den Kopf schief und wedelt.

@export var likes := 0.17
@export var pause := 45.0
## So sitzt oder steht es dabei, und das macht es zwischendurch.
@export var pose: StringName = &"sit"
@export var clip: StringName = &"tilt"

var _quiet_until := 12.0
var _clock := 0.0


func _process(delta: float) -> void:
	_clock += delta


func wish() -> float:
	return likes if _clock > _quiet_until and (world.home as PetHome).is_visited and not needs.is_low(&"energy") else 0.0


func run() -> void:
	_quiet_until = _clock + pause * randf_range(0.7, 1.3)
	var gaze := pet.skeleton.get_node_or_null(^"GazeLayer") as GazeLayer
	if gaze == null or not await look_at_point(camera_spot()):
		return
	gaze.watch_thing(func() -> Vector3: return world.camera.global_position)
	pet.react(&"happy", 9.0)
	if await posture(pose) and await wait(randf_range(2.0, 4.0)) and await perform(clip):
		await wait(randf_range(1.5, 4.0))
	gaze.rest()
