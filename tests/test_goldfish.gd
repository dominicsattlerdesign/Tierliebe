extends SceneTree
## Prueft Modell, Clips und Verhalten des Goldfischs ohne Fenster:
##   godot --headless --fixed-fps 30 --path . --script res://tests/test_goldfish.gd

const SCENE := "res://animals/goldfish/goldfish.tscn"
const LOOPS: Array[StringName] = [&"idle", &"walk", &"run", &"sit", &"sleep"]
const CLIPS: Array[StringName] = [&"walk_start", &"walk_stop", &"run_start", &"run_stop", &"sit_down", &"stand_up", &"lie_down", &"wake_up",
		&"turn_left_45", &"turn_right_45", &"turn_left_90", &"turn_right_90", &"turn_left_180", &"turn_right_180", &"rise", &"dive",
		&"eat_bite", &"eat_bite_mouth", &"inspect", &"bubbles", &"bubbles_mouth", &"joy", &"joy_mouth", &"startle", &"stretch",
		&"yawn", &"lick", &"blink", &"gills", &"glance_L", &"glance_R",
		&"mood_happy", &"mood_curious", &"mood_sad", &"mood_tired", &"mood_startled", &"mood_offended"]

var _failed := 0


func _initialize() -> void:
	var fish: Node3D = load(SCENE).instantiate()
	root.add_child(fish)
	await process_frame
	var life: IdleLife = fish.get_node("IdleLife")
	var player := life.player
	var skeleton: Skeleton3D = fish.get_node("Model/goldfish_rig/Skeleton3D")
	var body: MeshInstance3D = skeleton.get_node("goldfish_body")
	print("Modell")
	var box := body.get_aabb()
	_check(absf(box.get_center().x) < 0.02 and box.has_point(Vector3.ZERO), "der Ursprung liegt mitten im Koerper")
	_check(box.size.y > 0.45 and box.size.y < 0.7 and box.size.z > 0.8, "rund und kompakt: %.2f hoch, %.2f lang" % [box.size.y, box.size.z])
	_check(skeleton.has_node("goldfish_fins"), "Flossen")
	for key: String in ["mouth_smile", "mouth_frown", "brow_raise", "brow_worry"]:
		_check(body.find_blend_shape_by_name(key) >= 0, "Formschluessel " + key)
	for bone: String in ["nod", "body", "head", "jaw", "tail_01", "fin_03", "dorsal", "anal", "pec_02_L", "pelvic_02_R", "eyelid_upper_L"]:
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
				seam = maxf(seam, (animation.track_get_key_value(track, 0) as Quaternion).angle_to(animation.track_get_key_value(track, animation.track_get_key_count(track) - 1)))
	_check(seam < 0.02, "Schleifen schliessen nahtlos (%.3f)" % seam)
	var slow := _swing(player, skeleton, &"walk", &"fin_03")
	var fast := _swing(player, skeleton, &"run", &"fin_03")
	_check(slow > 0.12 and fast > slow, "die Schwanzflosse schwingt, schnell weiter als langsam (%.2f / %.2f m)" % [slow, fast])
	_check(_swing(player, skeleton, &"idle", &"pec_02_L") > 0.02, "in Ruhe rudern die Brustflossen")
	print("Verhalten")
	life.player.play(&"idle")
	for posture: StringName in [&"sleep", &"stand", &"run", &"sit", &"stand"]:
		life.go_to(posture)
		_check(await _until(12, func() -> bool: return life.posture == posture and life.heading_for() == posture and not life.is_acting()), "geht in die Haltung %s" % posture)
	for act: StringName in [&"inspect", &"bubbles", &"joy", &"eat_bite", &"rise", &"dive", &"startle"]:
		life.act(act)
		_check(await _until(3, func() -> bool: return life.current_act() == act) and await _until(8, func() -> bool: return not life.is_acting()), "Auftritt %s" % act)
	print("ERGEBNIS: %s" % ("OK" if _failed == 0 else "%d Fehler" % _failed))
	quit(mini(_failed, 1))


## Wie weit ein Knochen in einem Clip seitlich oder senkrecht ausschlaegt (m).
func _swing(player: AnimationPlayer, skeleton: Skeleton3D, clip: StringName, bone: String) -> float:
	player.play(clip)
	var box := AABB()
	for step in 25:
		player.seek(player.current_animation_length * step / 24.0, true)
		var at := skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
		box = AABB(at, Vector3.ZERO) if step == 0 else box.expand(at)
	return maxf(box.size.x, box.size.y)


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
