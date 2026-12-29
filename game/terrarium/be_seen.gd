extends PetActivity
## Das Kind schaut zu: Sie kommt ganz in Ruhe an die Scheibe, richtet sich auf und zuengelt. Liegt sie gerade auf dem Ast
## oder unter der Lampe, bleibt sie dort.

signal shown

## Freude je Sekunde.
const JOY := 0.6


func run() -> void:
	if not pet.walker.is_perched():
		if not await walk_to(world.spot_near_player(), NAN, false, true) or not await look_at_point(camera_spot()):
			return
	pet.react(&"happy", 14.0)
	var gaze := pet.skeleton.get_node_or_null(^"GazeLayer") as GazeLayer
	if gaze != null:
		gaze.watch_thing(func() -> Vector3: return world.camera.global_position)
	for clip: StringName in [&"peek", &"lick", &"joy", &"lick"]:
		if cancelled or needs.is_low(&"energy") and clip == &"joy":
			break
		if clip == &"lick":
			pet.life.gesture(clip)
		else:
			pet.life.act(clip)
		var left := 3.4
		while left > 0.0 and not cancelled:
			var delta: float = await brain.ticked
			left -= delta
			needs.add(&"joy", JOY * delta)
	if gaze != null:
		gaze.rest()
	if not cancelled:
		shown.emit()
