extends SceneTree
## Prueft Modell, Clips und Verhalten des Papageis ohne Fenster:
##   godot --headless --fixed-fps 30 --path . --script res://tests/test_parrot.gd

const SCENE := "res://animals/parrot/parrot.tscn"
const LOOPS: Array[StringName] = [&"idle", &"walk", &"fly", &"sit", &"sleep"]
const CLIPS: Array[StringName] = [&"take_off", &"land", &"walk_start", &"walk_stop", &"sit_down", &"stand_up", &"lie_down", &"wake_up",
		&"turn_left_45", &"turn_right_45", &"turn_left_90", &"turn_right_90", &"turn_left_180", &"turn_right_180",
		&"look_around", &"watch", &"flap", &"preen", &"chirp", &"chirp_mouth", &"talk", &"talk_mouth", &"joy", &"nibble", &"pump",
		&"eat_start", &"eat_bite", &"eat_stop", &"drink_start", &"drink_lap", &"drink_stop", &"startle", &"stretch", &"yawn", &"blink",
		&"mood_happy", &"mood_curious", &"mood_sad", &"mood_tired", &"mood_startled", &"mood_offended"]

var _failed := 0


func _initialize() -> void:
	var bird: Node3D = load(SCENE).instantiate()
	root.add_child(bird)
	await process_frame
	var life: IdleLife = bird.get_node("IdleLife")
	var player := life.player
	var skeleton: Skeleton3D = bird.get_node("Model/parrot_rig/Skeleton3D")
	var body: MeshInstance3D = skeleton.get_node("parrot_body")
	print("Modell")
	var box := body.get_aabb()
	_check(box.position.y > -0.05 and box.end.y > 0.85 and box.end.y < 1.2, "steht auf dem Boden, %.2f hoch" % box.end.y)
	for bone: String in ["hips", "chest", "neck", "nod", "head", "jaw", "crest", "tail_01", "toes_front_L", "toes_back_R", "eyelid_upper_L"]:
		_check(skeleton.find_bone(bone) >= 0, "Knochen " + bone)
	print("Clips")
	_check(LOOPS.all(func(clip: StringName) -> bool: return player.has_animation(clip) and player.get_animation(clip).loop_mode == Animation.LOOP_LINEAR), "alle Schleifen")
	for clip in CLIPS:
		if not player.has_animation(clip):
			_check(false, "Clip %s fehlt" % clip)
	_check(CLIPS.all(func(clip: StringName) -> bool: return player.has_animation(clip)), "alle %d Einzelclips" % CLIPS.size())
	var seam := 0.0
	for clip in LOOPS:
		var animation := player.get_animation(clip)
		for track in animation.get_track_count():
			if animation.track_get_type(track) == Animation.TYPE_ROTATION_3D:
				var last := animation.track_get_key_count(track) - 1
				var end := animation.track_get_key_value(track, last) as Quaternion
				# Schnelle Fluegelschlaege duerfen an der Naht nicht weiter springen als sonst von Bild zu Bild
				var step := end.angle_to(animation.track_get_key_value(track, last - 1)) if last > 0 else 0.0
				seam = maxf(seam, end.angle_to(animation.track_get_key_value(track, 0)) - 0.4 * step)
	_check(seam < 0.02, "Schleifen schliessen nahtlos (%.3f)" % seam)
	_check(skeleton.has_node("PerchGrip") == false, "die Tierszene kennt keine Voliere")
	print("Verhalten")
	life.player.play(&"idle")
	for posture: StringName in [&"sleep", &"stand", &"walk", &"sit", &"stand"]:
		life.go_to(posture)
		_check(await _until(12, func() -> bool: return life.posture == posture and life.heading_for() == posture and not life.is_acting()), "geht in die Haltung %s" % posture)
	for act: StringName in [&"look_around", &"watch", &"flap", &"preen", &"chirp", &"talk", &"joy", &"nibble", &"pump", &"startle"]:
		life.act(act)
		_check(await _until(3, func() -> bool: return life.current_act() == act) and await _until(8, func() -> bool: return not life.is_acting()), "Auftritt %s" % act)
	var air := life as BirdLife
	air.take_off()
	_check(await _until(4, func() -> bool: return player.current_animation == &"fly"), "hebt ab und fliegt")
	air.touch_down()
	_check(await _until(4, func() -> bool: return not air.airborne and life.posture == &"stand"), "landet und steht")
	print("ERGEBNIS: %s" % ("OK" if _failed == 0 else "%d Fehler" % _failed))
	quit(mini(_failed, 1))


## Wie weit ein Knochen in einem Clip seitlich oder senkrecht ausschlaegt (m).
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
