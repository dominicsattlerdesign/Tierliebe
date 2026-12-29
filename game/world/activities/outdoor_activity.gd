class_name OutdoorActivity
extends PetActivity
## Etwas, das ein Tier nur im Garten tut. Dasselbe fuer jede Tierart; Orte kommen aus GardenLayout.

## So gern; danach macht es eine Pause (Sekunden).
var likes := 0.2
var pause := 50.0

var outing: Outing
var _clock := 0.0
var _quiet_until := 0.0


func _process(delta: float) -> void:
	_clock += delta


func wish() -> float:
	return likes if outing.is_outside and _clock > _quiet_until and not needs.is_low(&"energy") else 0.0


func rest_after() -> void:
	_quiet_until = _clock + pause * randf_range(0.7, 1.3)


## Ein Ort aus GardenLayout in den Metern des Tiers.
func here(at: Vector2) -> Vector2:
	return (at + Vector2(Garden.CENTER.x, Garden.CENTER.z)) / outing.zoom


func gaze() -> GazeLayer:
	return pet.skeleton.get_node_or_null(^"GazeLayer")


## Den ersten Auftritt, den es kann.
func show(clips: Array[StringName]) -> bool:
	for clip in clips:
		if pet.life.player.has_animation(clip):
			return await perform(clip)
	return await wait(1.5)
