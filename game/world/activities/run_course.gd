class_name RunCourse
extends OutdoorActivity
## Laeuft einen Parcours aus allem, was das Kind dafuer auf die Wiese gestellt hat: ueber Huerden und durch Reifen, im
## Slalom um die Stangen, durch Tunnel, und auf dem Podest bleibt es sitzen. Kommt es irgendwo nicht heran, laeuft es
## daran vorbei.

## Geschafft; count = so viele Stationen.
signal finished(count: int)

## FurnitureData.role der Stationen. Was laengs X lang ist, wird durchlaufen; ueber alles andere geht es laengs Z.
const STATIONS: Array[StringName] = [&"hurdle", &"slalom", &"tunnel", &"podium"]
## Clip jump_up: Absprung und Landung (blender_src/arctic_fox/foxbuild).
const LIFT_OFF := 0.42
const LANDING := 0.86
## So weit schwingt es um die Stangen aus.
const SWING := 0.31

## So weit vor und hinter der Huerde, und so hoch springt es.
@export var run_up := 0.72
@export var high := 0.42

var _asked := false
## Mitten in einer Station; die bringt es erst zu Ende.
var _is_busy := false


func _init() -> void:
	likes = 0.15
	pause = 110.0


func ask() -> void:
	_asked = true


func is_possible() -> bool:
	return not _stations(outing.mirror).is_empty()


func wish() -> float:
	return super() if needs.value(&"energy") > 45.0 and not needs.is_low(&"hunger") and is_possible() else 0.0


func can_be_interrupted() -> bool:
	return not _is_busy


func _stations(where: Furnishing) -> Array[Furnishing.Placed]:
	return where.placed.filter(func(piece: Furnishing.Placed) -> bool: return piece.data.role in STATIONS)


func run() -> void:
	rest_after()
	var asked := _asked
	_asked = false
	var left := _stations(world.furnishing)
	var done := 0
	pet.react(&"happy", 30.0)
	pet.walker.eager = 1.25 if asked else 1.1
	while not left.is_empty() and not cancelled:
		left.sort_custom(func(a: Furnishing.Placed, b: Furnishing.Placed) -> bool: return a.spot.distance_to(pet.spot()) < b.spot.distance_to(pet.spot()))
		var piece: Furnishing.Placed = left.pop_front()
		if await _take(piece):
			done += 1
			for need in piece.data.effects:
				needs.add(need, piece.data.effects[need])
			needs.add(&"energy", -1.0)
	pet.walker.eager = 1.0
	if cancelled or done == 0:
		return
	if asked and not await walk_to(world.spot_near_player(), NAN, false, true):
		return
	await look_at_point(camera_spot())
	if not cancelled:
		finished.emit(done)
		await perform(&"joy")


func _take(piece: Furnishing.Placed) -> bool:
	var ok := false
	match piece.data.role:
		&"hurdle":
			ok = await _over(piece)
		&"slalom":
			ok = await _around(piece)
		&"tunnel":
			ok = await _through(piece)
		&"podium":
			ok = await _onto(piece)
	_is_busy = false
	pet.walker.hop = 0.0
	pet.walker.treadmill = false
	return ok


## Zwei Punkte zu beiden Seiten, der naehere zuerst; leer = zugestellt.
func _ends(piece: Furnishing.Placed, off: Vector2) -> Array[Vector2]:
	var ends: Array[Vector2] = [piece.beside(off), piece.beside(-off)]
	if ends.any(func(end: Vector2) -> bool: return not world.map.is_free(end)):
		return []
	if ends[1].distance_to(pet.spot()) < ends[0].distance_to(pet.spot()):
		ends.reverse()
	return ends


func _over(piece: Furnishing.Placed) -> bool:
	var ends := _ends(piece, Vector2(0, piece.data.footprint.y / 2.0 + run_up))
	if ends.is_empty() or not await walk_to(ends[0], PetWalker.yaw_to(ends[0], ends[1]), true, true):
		return false
	_is_busy = true
	pet.life.act(&"jump_up")
	var patience := 5.0
	while pet.life.current_act() != &"jump_up" and patience > 0.0:
		patience -= await brain.ticked
	while pet.life.current_act() == &"jump_up":
		var t := inverse_lerp(LIFT_OFF, LANDING, pet.life.player.current_animation_position)
		if t > 0.0:
			var at := ends[0].lerp(ends[1], clampf(t, 0.0, 1.0))
			pet.model.position.x = at.x
			pet.model.position.z = at.y
			pet.walker.hop = high * 4.0 * maxf(t * (1.0 - t), 0.0) if t < 1.0 else 0.0
		await brain.ticked
	return patience > 0.0


## Rennt in einer Schlangenlinie um die Stangen. Wo sie stehen: FurnitureData.poles.
func _around(piece: Furnishing.Placed) -> bool:
	var poles := piece.data.poles
	var long := piece.data.footprint.x / 2.0 + 0.55
	var ends := _ends(piece, Vector2(long, 0))
	if ends.is_empty() or poles.size() < 2 or not await walk_to(ends[0], PetWalker.yaw_to(ends[0], ends[1]), true, true):
		return false
	var step := absf(poles[1] - poles[0])
	var ahead := (ends[1] - ends[0]).normalized()
	var aside := ahead.orthogonal()
	var total := ends[0].distance_to(ends[1])
	var first := total / 2.0 - step * (poles.size() - 1) / 2.0
	# Abstand von der Mitte: neben jeder Stange am groessten, dazwischen wechselt die Seite
	var curve := func(s: float) -> Vector2:
		var swing := SWING * smoothstep(0.0, first, s) * (1.0 - smoothstep(total - first, total, s))
		return ends[0] + ahead * s + aside * swing * cos(PI * (s - first) / step)
	_is_busy = true
	pet.life.go_to(&"run" if pet.walker.may_run else &"walk")
	pet.walker.treadmill = true
	var s := 0.0
	var patience := 14.0
	while s < total and patience > 0.0:
		var tick: float = await brain.ticked
		patience -= tick
		var speed := pet.life.current_speed() * pet.life.player.speed_scale
		var slope: Vector2 = (curve.call(minf(s + 0.02, total)) - curve.call(s)) / 0.02
		s = minf(s + speed * tick / maxf(slope.length(), 0.5), total)
		var at: Vector2 = curve.call(s)
		pet.model.position.x = at.x
		pet.model.position.z = at.y
		pet.model.rotation.y = lerp_angle(pet.model.rotation.y, atan2(slope.x, slope.y), 1.0 - exp(-14.0 * tick))
	pet.life.go_to(&"stand")
	patience = 4.0
	pet.walker.treadmill = false
	while pet.life.is_moving() and patience > 0.0:
		patience -= await brain.ticked
	return true


func _through(piece: Furnishing.Placed) -> bool:
	var ends := _ends(piece, Vector2(piece.data.passage, 0))
	if ends.is_empty() or not await walk_to(ends[0], PetWalker.yaw_to(ends[0], ends[1]), true, true):
		return false
	_is_busy = true
	return await walk_to(ends[1], NAN, false, true, true)


## Hinauf, hinsetzen, Applaus abwarten.
func _onto(piece: Furnishing.Placed) -> bool:
	if not await walk_to(piece.spot, PetWalker.yaw_to(piece.spot, camera_spot()), true, true) or not await posture(&"sit"):
		return false
	return await wait(1.6)
