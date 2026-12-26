extends SceneTree
## Prueft Modell, Clips und Verhalten des Hamsters ohne Fenster:
##   godot --headless --fixed-fps 30 --path . --script res://tests/test_hamster.gd

const SCENE := "res://animals/hamster/hamster.tscn"
const LOOPS: Array[StringName] = [&"idle", &"walk", &"run", &"wheel", &"sit", &"sleep"]
const CLIPS: Array[StringName] = [&"walk_start", &"walk_stop", &"run_start", &"run_stop", &"sit_down", &"stand_up", &"lie_down", &"wake_up",
		&"eat_start", &"eat_bite", &"eat_stop", &"drink_start", &"drink_lap", &"drink_stop", &"sniff", &"groom", &"gnaw", &"joy", &"play", &"startle",
		&"stretch", &"yawn", &"lick", &"blink", &"nose_twitch", &"turn_left_45", &"turn_right_90", &"turn_left_180"]

var _failed := 0


func _initialize() -> void:
	var hamster: Node3D = load(SCENE).instantiate()
	root.add_child(hamster)
	await process_frame
	var life: IdleLife = hamster.get_node("IdleLife")
	var player := life.player
	var skeleton: Skeleton3D = hamster.get_node("Model/hamster_rig/Skeleton3D")
	var body: MeshInstance3D = skeleton.get_node("hamster_body")
	print("Modell")
	var box := body.get_aabb()
	_check(absf(box.position.y) < 0.02 and absf(box.size.y - 0.87) < 0.1, "steht auf dem Boden, Hoehe %.2f" % box.size.y)
	_check(body.mesh.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0].size() > 0, "Fell-Attribute")
	for key: String in ["mouth_smile", "mouth_frown", "brow_raise", "brow_worry", "cheeks_full"]:
		_check(body.find_blend_shape_by_name(key) >= 0, "Formschluessel " + key)
	print("Clips")
	_check(LOOPS.all(func(clip: StringName) -> bool: return player.has_animation(clip) and player.get_animation(clip).loop_mode == Animation.LOOP_LINEAR), "alle Schleifen")
	_check(CLIPS.all(func(clip: StringName) -> bool: return player.has_animation(clip)), "alle Einzelclips")
	var seam := 0.0
	for clip in LOOPS:
		var animation := player.get_animation(clip)
		for track in animation.get_track_count():
			if animation.track_get_type(track) == Animation.TYPE_ROTATION_3D:
				seam = maxf(seam, (animation.track_get_key_value(track, 0) as Quaternion).angle_to(animation.track_get_key_value(track, animation.track_get_key_count(track) - 1)))
	_check(seam < 0.02, "Schleifen schliessen nahtlos (%.3f)" % seam)
	for clip: Array in [[&"walk", life.walk_speed], [&"run", life.run_speed]]:
		var slip := _slip(life, skeleton, clip[0], clip[1])
		_check(slip < 0.2, "%s: Pfoten rutschen kaum (%.0f %% des Tempos)" % [clip[0], slip * 100])
	print("Verhalten")
	life.player.play(&"idle")
	for posture: StringName in [&"sleep", &"stand", &"run", &"sit", &"stand"]:
		life.go_to(posture)
		_check(await _until(12, func() -> bool: return life.posture == posture and life.heading_for() == posture and not life.is_acting()), "geht in die Haltung %s" % posture)
	for act: StringName in [&"sniff", &"groom", &"joy", &"gnaw", &"play"]:
		life.act(act)
		_check(await _until(3, func() -> bool: return life.current_act() == act) and await _until(8, func() -> bool: return not life.is_acting()), "Auftritt %s" % act)
	life.eat(3)
	await _until(12, func() -> bool: return life.current_act() == &"eat_stop")
	_check(body.get_blend_shape_value(body.find_blend_shape_by_name("cheeks_full")) > 0.4, "die Backen werden beim Fressen dick")
	print("ERGEBNIS: %s" % ("OK" if _failed == 0 else "%d Fehler" % _failed))
	quit(mini(_failed, 1))


## Groesste mittlere Abweichung einer stehenden Pfote vom Lauftempo, als Anteil. Das Abrollen zaehlt mit, deshalb nie ganz 0.
func _slip(life: IdleLife, skeleton: Skeleton3D, clip: StringName, speed: float) -> float:
	life.player.play(clip)
	var length := life.player.current_animation_length
	var worst := 0.0
	for foot: String in ["front_paw_L", "front_paw_R", "hind_paw_L", "hind_paw_R"]:
		var bone := skeleton.find_bone(foot)
		var heights: Array[float] = []
		var places: Array[float] = []
		for i in 41:
			life.player.seek(length * i / 40.0, true)
			var at := skeleton.get_bone_global_pose(bone) * Vector3(0, 0.05, 0)
			heights.append(at.y)
			places.append(at.z)
		var lowest: float = heights.min()
		var sum := 0.0
		var count := 0
		for i in 40:
			if heights[i] < lowest + 0.006 and heights[i + 1] < lowest + 0.006:
				sum += (places[i + 1] - places[i]) / (length / 40.0)
				count += 1
		worst = maxf(worst, absf(sum / maxi(count, 1) + speed) / speed)
	return worst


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
