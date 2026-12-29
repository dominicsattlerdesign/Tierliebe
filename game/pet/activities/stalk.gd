extends "res://game/pet/activities/use_toy.gd"
## Spielt mit einem Spielzeug auf Katzenart: anschleichen, erstarren, zuschlagen. Das Spielzeug huepft oder wackelt dabei.

## Verlauf von sneak (blender_src/cat/catbuild/postures.py): losgehen, volles Tempo, langsamer, steht; Tempo in m/s.
const WALK: Array[float] = [0.45, 0.85, 2.95, 3.35]
const SPEED := 0.2066
## So weit schleicht es in einem Auftritt.
const FAR := SPEED * (WALK[3] + WALK[2] - WALK[0] - WALK[1]) / 2.0


func run() -> void:
	var found := world.furnishing.with_role(&"toy")
	if found.is_empty() or randf() < 0.25:
		await super()
		return
	_quiet_until = _clock + 40.0
	var asked := _asked
	_asked = false
	var toy: Furnishing.Placed = found.pick_random()
	var place := world.beside(toy, pet.animal.eat_reach)
	var away: Vector2 = (place.spot - toy.spot).normalized()
	var start: Vector2 = place.spot + away * FAR
	# Zum Anschleichen braucht es freie Bahn
	var stalks := world.map.is_free(start) and world.map.is_free(place.spot + away * FAR * 0.5)
	if not await walk_to(start if stalks else place.spot, place.yaw, true, asked):
		return
	pet.react(&"curious", 6.0)
	if stalks and not await perform_moving(&"sneak", crept):
		return
	for i in 2 if asked else 1:
		begun.emit(toy.data)
		_bounce(toy, toy.data.play_clip)
		if not await perform(toy.data.play_clip):
			return
		for need in toy.data.effects:
			needs.add(need, toy.data.effects[need] / (2.0 if asked else 1.0))
	played.emit(toy.data)
	pet.react(&"happy", 4.0)
	if asked:
		await perform(&"joy")


## So weit ist es nach t Sekunden gekommen: das Tempo aus smoothstep-Rampen, aufsummiert.
static func crept(t: float) -> float:
	var ramp := func(from: float, to: float) -> float:
		var u := clampf((t - from) / (to - from), 0.0, 1.0)
		return (to - from) * (u * u * u - 0.5 * u * u * u * u) + maxf(t - to, 0.0)
	return SPEED * (ramp.call(WALK[0], WALK[1]) - ramp.call(WALK[2], WALK[3]))


## Das Spielzeug huepft unter der Pfote und bleibt am Ende, wo es war.
func _bounce(toy: Furnishing.Placed, clip: StringName) -> void:
	var hits := PackedFloat32Array([2.7] if clip == &"play" else [0.62, 1.17, 1.74])
	var tween := toy.node.create_tween()
	var before := 0.0
	for i in hits.size():
		tween.tween_interval(maxf(hits[i] - before, 0.01))
		tween.tween_property(toy.node, ^"rotation:z", 0.28 * (1.0 if i % 2 == 0 else -1.0), 0.09)
		tween.parallel().tween_property(toy.node, ^"position:y", 0.10 if toy.data.rolls else 0.0, 0.09)
		tween.tween_property(toy.node, ^"rotation:z", 0.0, 0.22).set_trans(Tween.TRANS_BACK)
		tween.parallel().tween_property(toy.node, ^"position:y", 0.0, 0.16)
		before = hits[i] + 0.31
