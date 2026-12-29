extends SceneTree
## Prueft Modell, Clips, Koerperlinie und Aussehen der Schlange ohne Fenster:
##   godot --headless --fixed-fps 30 --path . --script res://tests/test_snake.gd

const SCENE := "res://animals/snake/snake.tscn"
const LOOPS: Array[StringName] = [&"idle", &"walk", &"run", &"sit", &"sleep"]
const CLIPS: Array[StringName] = [&"walk_start", &"walk_stop", &"run_start", &"run_stop", &"sit_down", &"stand_up", &"lie_down", &"wake_up",
		&"eat_start", &"eat_bite", &"eat_stop", &"drink_start", &"drink_lap", &"drink_stop", &"sniff", &"joy", &"startle",
		&"stretch", &"yawn", &"peek", &"bask", &"lick", &"blink", &"turn_left_45", &"turn_right_90", &"turn_left_180"]

var _failed := 0


func _initialize() -> void:
	var model: Node3D = load(SCENE).instantiate()
	root.add_child(model)
	await process_frame
	var life: IdleLife = model.get_node("IdleLife")
	var player := life.player
	var body: SnakeBody = model.get_node("SnakeBody")
	var skin: MeshInstance3D = body.skeleton.get_node("snake_body")
	print("Modell")
	for key: String in ["mouth_smile", "mouth_frown", "brow_raise", "brow_worry"]:
		_check(skin.find_blend_shape_by_name(key) >= 0, "Formschluessel " + key)
	var points: PackedVector3Array = skin.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	_check(Array(points).all(func(p: Vector3) -> bool: return p.is_finite()), "heile Oberflaeche (%d Punkte)" % points.size())
	_check(skin.mesh.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0] == null, "Schuppen statt Fell")
	print("Clips")
	_check(LOOPS.all(func(clip: StringName) -> bool: return player.has_animation(clip) and player.get_animation(clip).loop_mode == Animation.LOOP_LINEAR), "alle Schleifen")
	_check(CLIPS.all(func(clip: StringName) -> bool: return player.has_animation(clip)), "alle Einzelclips")
	print("Koerper")
	body.follows = true
	body.settle()
	await _wait(0.5)
	var long := _length(body.spots())
	_check(long > 2.0, "lang genug (%.2f m)" % long)
	var start := body.spots().duplicate()
	life.go_to(&"walk")
	var tail := 0.0
	var seen := {"stretch": 0.0, "jump": 0.0, "low": INF, "bend": 0.0}
	var before := body.spots().duplicate()
	for i in 360:
		model.position += model.basis.z * life.current_speed() / 30.0
		model.rotation.y += 0.5 / 30.0 * sin(i / 40.0)
		await process_frame
		var now := body.spots().duplicate()
		seen.stretch = maxf(seen.stretch, absf(_length(now) - long) / long)
		for k in now.size():
			seen.jump = maxf(seen.jump, now[k].distance_to(before[k]))
			seen.low = minf(seen.low, now[k].y)
			if k > 0 and k < now.size() - 1:
				seen.bend = maxf(seen.bend, (now[k] - now[k - 1]).angle_to(now[k + 1] - now[k]))
		before = now
		tail = maxf(tail, now[-1].distance_to(start[-1]))
	_check(seen.stretch < 0.06, "sie wird beim Kriechen weder laenger noch kuerzer (%.1f %%)" % (seen.stretch * 100.0))
	_check(seen.jump < 0.1, "der Koerper gleitet, ohne zu springen (hoechstens %.0f mm je Bild)" % (seen.jump * 1000.0))
	_check(seen.low > 0.0, "nichts steckt im Boden")
	_check(seen.bend < deg_to_rad(75.0), "keine Knicke (hoechstens %.0f Grad)" % rad_to_deg(seen.bend))
	_check(tail > 1.5, "der Schwanz kommt nach (%.2f m)" % tail)
	print("Verhalten")
	for posture: StringName in [&"stand", &"sit", &"sleep", &"stand", &"run", &"stand"]:
		life.go_to(posture)
		_check(await _until(14, func() -> bool: return life.posture == posture and life.heading_for() == posture and not life.is_acting()), "geht in die Haltung %s" % posture)
	for act: StringName in [&"sniff", &"joy", &"peek", &"bask", &"stretch"]:
		life.act(act)
		_check(await _until(8, func() -> bool: return life.current_act() == act) and await _until(10, func() -> bool: return not life.is_acting()), "Auftritt %s" % act)
	print("Aussehen")
	var animal: AnimalData = load("res://game/data/animals/snake.tres")
	var skins := animal.looks.filter(func(part: LookPart) -> bool: return part.id == &"skin")
	var patterns := animal.looks.filter(func(part: LookPart) -> bool: return part.id == &"pattern")
	_check(skins.size() == 1 and skins[0].choices.size() == 8, "acht Grundfarben")
	_check(patterns.size() == 1 and patterns[0].choices.size() == 5, "fuenf Muster")
	_check(animal.looks.any(func(part: LookPart) -> bool: return String(part.id).begins_with("eye")), "Augenfarben")
	_check(animal.stage_box.has_volume() and animal.portrait != null, "Buehne und Bild")
	print("ERGEBNIS: %s" % ("OK" if _failed == 0 else "%d Fehler" % _failed))
	quit(mini(_failed, 1))


func _length(points: PackedVector3Array) -> float:
	var sum := 0.0
	for i in range(1, points.size()):
		sum += points[i].distance_to(points[i - 1])
	return sum


func _wait(seconds: float) -> void:
	for i in int(seconds * 30.0):
		await process_frame


func _until(limit: float, done: Callable) -> bool:
	for i in roundi(limit * 30.0):
		if done.call():
			return true
		await process_frame
	return done.call()


func _check(ok: bool, what: String) -> void:
	print("  [%s] %s" % ["ok" if ok else "FEHLER", what])
	if not ok:
		_failed += 1
