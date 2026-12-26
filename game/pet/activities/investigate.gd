extends WaterActivity
## Schwimmt neugierig zu einer Stelle, an der sich etwas getan hat: ein Finger am Glas, ein neues Stueck Deko.

var target := Vector3.ZERO

var _asked := false
var _quiet_until := 12.0
var _clock := 0.0


func _process(delta: float) -> void:
	_clock += delta


func ask(at: Vector3) -> void:
	target = at
	_asked = true


## Von sich aus schaut er sich gern Deko und Pflanzen an.
func wish() -> float:
	return 0.16 if _clock > _quiet_until and not needs.is_low(&"energy") and not world.furnishing.placed.is_empty() else 0.0


func can_be_interrupted() -> bool:
	return not _asked


func run() -> void:
	_quiet_until = _clock + 30.0
	var asked := _asked
	_asked = false
	var piece: Furnishing.Placed = null
	if not asked:
		if world.furnishing.placed.is_empty():
			return
		piece = world.furnishing.placed.pick_random()
		target = piece.node.position + Vector3.UP * randf_range(0.2, 0.8) * maxf(piece.bounds.end.y, 0.5)
	var goal := target
	var spot := water.nearest_open(goal)
	pet.react(&"curious", 5.0)
	var yaw := toward(spot, goal) if Vector2(goal.x - spot.x, goal.z - spot.z).length() > 0.3 else toward(spot, _child())
	if not await swim_to(spot, yaw, false, asked):
		return
	if not await perform(&"inspect"):
		return
	if piece == null:
		needs.add(&"joy", 1.5)
		await look_at_point(camera_spot())
	else:
		for need in piece.data.effects:
			needs.add(need, piece.data.effects[need])
	await wait(1.5)


func _child() -> Vector3:
	var at := world.player_spot()
	return Vector3(at.x, 0, at.y)
