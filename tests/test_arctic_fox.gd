extends SceneTree
## Prueft Modellstruktur, Fell-Attribute, Rig und Kamera ohne Fenster:
##   godot --headless --path . --script res://tests/test_arctic_fox.gd

const BONES := [
	"root", "hips", "spine", "chest", "neck", "head", "jaw", "nose", "ribcage", "nod", "lip_lower", "tongue_01", "tongue_04", "mouth_corner_L", "mouth_corner_R",
	"tail_01", "tail_02", "tail_03", "tail_04", "tail_05", "tail_06",
]
const PAIRED_BONES := [
	"ear_01", "ear_02", "eye", "eye_rim", "eyelid_upper", "eyelid_lower", "eyelash_1", "eyelash_5",
	"front_upper_leg", "front_lower_leg", "front_paw",
	"hind_upper_leg", "hind_lower_leg", "hind_paw",
]

var _failed := 0


func _initialize() -> void:
	_test_glb_alone()
	await _test_fox_scene()
	await _test_idle()
	await _test_postures()
	await _test_mouth_and_walk()
	await _test_moods()
	await _test_curves()
	await _test_fur_motion()
	await _test_fur_quality()
	await _test_camera()
	print("ERGEBNIS: %s" % ("OK" if _failed == 0 else "%d Fehler" % _failed))
	quit(mini(_failed, 1))


func _check(ok: bool, what: String) -> void:
	print("  [%s] %s" % ["ok" if ok else "FEHLER", what])
	if not ok:
		_failed += 1


func _test_glb_alone() -> void:
	print("GLB allein")
	var glb: Node = load("res://animals/arctic_fox/model/arctic_fox.glb").instantiate()
	var skeleton: Skeleton3D = glb.get_node("fox_rig/Skeleton3D")
	var missing := []
	for bone: String in BONES:
		if skeleton.find_bone(bone) < 0:
			missing.append(bone)
	for bone: String in PAIRED_BONES:
		for side in ["_L", "_R"]:
			if skeleton.find_bone(bone + side) < 0:
				missing.append(bone + side)
	_check(missing.is_empty(), "alle %d Knochen vorhanden %s" % [skeleton.get_bone_count(), missing])

	var body: MeshInstance3D = skeleton.get_node("arctic_fox_body")
	for key in ["mouth_smile", "brow_raise", "brow_worry"]:
		_check(body.find_blend_shape_by_name(key) >= 0, "Formschluessel " + key)
	var material := body.mesh.surface_get_material(0) as BaseMaterial3D
	_check(material.albedo_texture != null and material.normal_texture != null and material.ao_texture != null,
			"Albedo-, Normal- und ORM-Textur")
	_test_fur_attributes(body)
	var bounds := body.get_aabb()
	_check(absf(bounds.position.y) < 0.02 and absf(bounds.size.y - 1.0) < 0.05,
			"steht auf dem Boden, Hoehe %.2f m" % bounds.size.y)
	glb.free()


func _test_fur_attributes(body: MeshInstance3D) -> void:
	var arrays := body.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
	var comb_uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var custom: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
	_check(custom.size() == vertices.size() * 4, "CUSTOM0 mit Ruheposition und Felllaenge")
	if custom.size() != vertices.size() * 4:
		return
	var worst := 0.0
	var tail_up := 0.0
	var tail_count := 0
	for i in vertices.size():
		var v := vertices[i]
		# Blender (x, y, z) -> Godot (x, z, -y)
		var rest := Vector3(custom[i * 4], custom[i * 4 + 2], -custom[i * 4 + 1])
		worst = maxf(worst, rest.distance_to(v))
		if v.z < -0.5 and v.y > 0.5:
			var t := Vector3(tangents[i * 4], tangents[i * 4 + 1], tangents[i * 4 + 2])
			var b := normals[i].cross(t) * tangents[i * 4 + 3]
			# Laenge des Vektors = wie eng das Fell anliegt; hier zaehlt nur die Richtung
			tail_up += (t * comb_uv[i].x + b * comb_uv[i].y).normalized().y
			tail_count += 1
	_check(worst < 0.001, "Ruheposition stimmt (max. Abweichung %.5f)" % worst)
	_check(tail_up / tail_count > 0.6, "Schwanzfell liegt zur Spitze hin (%.2f)" % (tail_up / tail_count))


func _test_fox_scene() -> void:
	print("Fuchs-Szene")
	var fox: Node3D = load("res://animals/arctic_fox/arctic_fox.tscn").instantiate()
	root.add_child(fox)
	await process_frame
	var fur: FurShells = fox.get_node("BodyFur")
	var count := func() -> int:
		var n := 0
		var m: Material = fur.target.get_surface_override_material(0).next_pass
		while m:
			n += 1
			m = m.next_pass
		return n
	_check(count.call() == fur.layers, "%d Fellschichten" % fur.layers)
	fur.layers = 8
	await process_frame
	await process_frame
	_check(count.call() == 8, "Schichtzahl zur Laufzeit aenderbar")
	fox.queue_free()


func _test_idle() -> void:
	print("Ruheanimation")
	var fox: Node3D = load("res://animals/arctic_fox/arctic_fox.tscn").instantiate()
	var life: IdleLife = fox.get_node("IdleLife")
	life.blink_pause = Vector2(0.5, 0.6)
	life.twitch_pause = Vector2(0.5, 0.6)
	root.add_child(fox)
	var player := life.player
	_check(player.get_animation(&"idle").loop_mode == Animation.LOOP_LINEAR, "Ruheschleife ist als Schleife markiert")

	var owner_of := {}
	var clash := []
	for clip: StringName in [&"idle", &"blink", &"ear_twitch_L", &"ear_twitch_R"]:
		var animation := player.get_animation(clip)
		for track in animation.get_track_count():
			var bone := animation.track_get_path(track).get_concatenated_subnames()
			if owner_of.get(bone, clip) != clip:
				clash.append(bone)
			owner_of[bone] = clip
	_check(clash.is_empty() and not owner_of.is_empty(), "kein Knochen gehoert zwei Animationen %s" % [clash])

	var idle := player.get_animation(&"idle")
	var seam := 0.0
	for track in idle.get_track_count():
		var first: Variant = idle.track_get_key_value(track, 0)
		var last: Variant = idle.track_get_key_value(track, idle.track_get_key_count(track) - 1)
		seam = maxf(seam, first.angle_to(last) if first is Quaternion else first.distance_to(last))
	_check(seam < 0.002, "Schleife schliesst ohne Sprung (%.4f)" % seam)

	# Alles gleichzeitig laufen lassen und messen, was sich bewegt
	var skeleton: Skeleton3D = fox.get_node("Model/fox_rig/Skeleton3D")
	var moved := {}
	var watched := ["tail_06", "head", "ribcage", "eyelid_upper_L", "eyelid_upper_R", "ear_01_L", "ear_01_R", "front_paw_L", "hind_paw_R"]
	var paw_drift := 0.0
	var end := Time.get_ticks_msec() + 6000
	while Time.get_ticks_msec() < end:
		await process_frame
		for bone: String in watched:
			var i := skeleton.find_bone(bone)
			var pose := skeleton.get_bone_pose(i)
			if not pose.is_equal_approx(skeleton.get_bone_rest(i)):
				moved[bone] = true
		for paw in ["front_paw_L", "hind_paw_R"]:
			var i := skeleton.find_bone(paw)
			paw_drift = maxf(paw_drift, skeleton.get_bone_global_pose(i).origin.distance_to(skeleton.get_bone_global_rest(i).origin))
	for bone in ["tail_06", "head", "ribcage", "eyelid_upper_L", "eyelid_upper_R"]:
		_check(moved.has(bone), bone + " bewegt sich")
	_check(moved.has("ear_01_L") or moved.has("ear_01_R"), "ein Ohr zuckt")
	_check(paw_drift < 0.0001, "Pfoten bleiben fest am Boden")

	life.active = false
	await create_timer(0.5).timeout
	_check(skeleton.get_bone_pose(skeleton.find_bone("eyelid_upper_L")).is_equal_approx(
			skeleton.get_bone_rest(skeleton.find_bone("eyelid_upper_L"))), "Abschalten laesst die Augen offen")
	fox.queue_free()


func _test_postures() -> void:
	print("Haltungen")
	var fox: Node3D = load("res://animals/arctic_fox/arctic_fox.tscn").instantiate()
	var life: IdleLife = fox.get_node("IdleLife")
	life.blink_pause = Vector2(0.2, 0.3)
	life.twitch_pause = Vector2(0.2, 0.3)
	root.add_child(fox)
	var player := life.player
	var skeleton: Skeleton3D = fox.get_node("Model/fox_rig/Skeleton3D")
	var ear := {}
	for clip: StringName in [&"ear_twitch_L", &"ear_twitch_R", &"blink", &"yawn", &"pant", &"chew", &"lick", &"eat_bite_mouth", &"drink_lap_mouth"]:
		for track in player.get_animation(clip).get_track_count():
			ear[player.get_animation(clip).track_get_path(track).get_concatenated_subnames()] = true
	var clash := []
	for clip: StringName in [&"sit", &"sleep", &"sit_down", &"stand_up", &"lie_down", &"wake_up", &"walk", &"walk_start", &"walk_stop", &"run", &"run_start", &"run_stop", &"turn_left_90", &"turn_right_90", &"joy", &"startle", &"stretch", &"play", &"eat_start", &"eat_bite", &"eat_stop", &"drink_start", &"drink_lap", &"drink_stop"]:
		for track in player.get_animation(clip).get_track_count():
			var bone := player.get_animation(clip).track_get_path(track).get_concatenated_subnames()
			var lids := clip in [&"sleep", &"lie_down", &"wake_up"] and bone.begins_with("eye")
			if ear.has(bone) and not lids:
				clash.append("%s/%s" % [clip, bone])
	# Ein umschlagendes Gelenk dreht sich zwischen zwei Bildern um weit mehr als 90 Grad und zerreisst das Mesh
	var fastest := 0.0
	var where := ""
	for clip in player.get_animation_list():
		var animation := player.get_animation(clip)
		for track in animation.get_track_count():
			if animation.track_get_type(track) != Animation.TYPE_ROTATION_3D:
				continue
			for frame in roundi(animation.length * 30.0):
				var turn := rad_to_deg(animation.rotation_track_interpolate(track, frame / 30.0).angle_to(
						animation.rotation_track_interpolate(track, (frame + 1) / 30.0)))
				if turn > fastest:
					fastest = turn
					where = "%s/%s" % [clip, animation.track_get_path(track).get_concatenated_subnames()]
	_check(fastest < 95.0, "kein Gelenk schlaegt um (hoechstens %.0f Grad je Bild, %s)" % [fastest, where])
	_check(clash.is_empty(), "Haltungen lassen Lider, Ohren und Mund frei %s" % [clash])

	var reached := []
	life.posture_reached.connect(func(p: StringName) -> void: reached.append(p))
	player.speed_scale = 3.0
	var hips := skeleton.find_bone("hips")
	var lid := skeleton.find_bone("eyelid_upper_L")
	var open := skeleton.get_bone_rest(lid).basis.get_rotation_quaternion()
	var stand_height := skeleton.get_bone_global_rest(hips).origin.y

	life.go_to(&"sleep")
	await _until(func() -> bool: return life.posture == &"sleep" and player.current_animation == "sleep")
	_check(reached == [&"sleep"], "go_to(sleep) endet im Schlaf %s" % [reached])
	var smallest := INF
	var end := Time.get_ticks_msec() + 1000
	while Time.get_ticks_msec() < end:
		await process_frame
		smallest = minf(smallest, skeleton.get_bone_pose_rotation(lid).angle_to(open))
	_check(rad_to_deg(smallest) > 80.0, "Augen bleiben im Schlaf zu, auch beim Ohrenzucken (%.0f Grad)" % rad_to_deg(smallest))
	_check(skeleton.get_bone_global_pose(hips).origin.y < stand_height - 0.08, "liegt am Boden")

	# Umentscheiden mitten im Uebergang
	life.go_to(&"stand")
	await create_timer(0.1).timeout
	life.go_to(&"sit")
	await _until(func() -> bool: return life.posture == &"sit" and player.current_animation == "sit")
	_check(reached == [&"sleep", &"sit"], "Umentscheiden im Uebergang endet im Sitzen %s" % [reached])

	life.go_to(&"stand")
	await _until(func() -> bool: return life.posture == &"stand" and player.current_animation == "idle")
	await create_timer(0.6).timeout
	var off := 0.0
	for bone in ["hips", "spine", "front_upper_leg_L", "front_paw_R", "hind_lower_leg_L", "hind_paw_R"]:
		var i := skeleton.find_bone(bone)
		off = maxf(off, skeleton.get_bone_global_pose(i).origin.distance_to(skeleton.get_bone_global_rest(i).origin))
	_check(off < 0.001, "steht danach wieder genau wie am Anfang (%.4f)" % off)
	fox.queue_free()


func _test_mouth_and_walk() -> void:
	print("Mund und Laufen")
	var fox: Node3D = load("res://animals/arctic_fox/arctic_fox.tscn").instantiate()
	var life: IdleLife = fox.get_node("IdleLife")
	life.gesture_pause = Vector2(99, 99)
	root.add_child(fox)
	var skeleton: Skeleton3D = fox.get_node("Model/fox_rig/Skeleton3D")
	var turned := func(bone: String) -> float:
		var i := skeleton.find_bone(bone)
		return rad_to_deg(skeleton.get_bone_pose_rotation(i).angle_to(skeleton.get_bone_rest(i).basis.get_rotation_quaternion()))
	for clip: StringName in [&"yawn", &"pant", &"chew", &"lick"]:
		_check(life.gesture(clip), "%s startet" % clip)
		var widest := 0.0
		var playing: AnimationPlayer = life.get_node("Gesture")
		playing.speed_scale = 3.0
		while playing.is_playing():
			await process_frame
			widest = maxf(widest, turned.call("jaw"))
		await process_frame
		_check(widest > 6.0 and turned.call("jaw") < 0.1, "%s oeffnet den Mund (%.0f Grad) und schliesst ihn" % [clip, widest])

	# Gaehnen direkt vor dem Einschlafen darf die Augen nicht wieder oeffnen
	life.get_node("Gesture").speed_scale = 1.0
	life.player.speed_scale = 3.0
	life.gesture(&"yawn")
	life.go_to(&"sleep")
	await _until(func() -> bool: return life.player.current_animation == "sleep")
	var smallest := INF
	var end := Time.get_ticks_msec() + 1500
	while Time.get_ticks_msec() < end:
		await process_frame
		smallest = minf(smallest, turned.call("eyelid_upper_L"))
	_check(smallest > 80.0, "Gaehnen vor dem Einschlafen: Augen bleiben danach zu (%.0f Grad)" % smallest)
	_check(not life.gesture(&"lick"), "im Schlaf keine Gesten")

	life.gesture_after_sleep = &""
	life.go_to(&"walk")
	await _until(func() -> bool: return life.player.current_animation == "walk")
	life.player.speed_scale = 1.0
	# Stuetzpfoten muessen gleichmaessig mit walk_speed nach hinten laufen
	var paw := skeleton.find_bone("front_paw_L")
	# Zehenballen statt Knoechel, weil die Pfote abrollt
	var paw_rest := skeleton.get_bone_global_rest(paw)
	var toe := paw_rest.origin + paw_rest.basis.y.normalized() * 0.098
	toe.y = 0.012
	var toe_local := paw_rest.affine_inverse() * toe
	var walk := life.player.get_animation(&"walk")
	life.player.pause()
	var places: Array[Vector3] = []
	for k in 25:
		life.player.seek(walk.length * k / 24.0, true)
		places.append(skeleton.get_bone_global_pose(paw) * toe_local)
	var ground := INF
	for p in places:
		ground = minf(ground, p.y)
	var error := 0.0
	var steps := 0
	for k in 24:
		if places[k].y < ground + 0.002 and places[k + 1].y < ground + 0.002:
			error = maxf(error, absf(absf(places[k + 1].z - places[k].z) / (walk.length / 24.0) - life.walk_speed))
			steps += 1
	_check(steps > 8 and error < 0.03, "Pfoten passen zu walk_speed (Abweichung %.3f m/s, %d Messungen)" % [error, steps])
	life.player.play()
	await create_timer(0.3).timeout
	life.go_to(&"stand")
	await _until(func() -> bool: return life.player.current_animation == "idle")
	await create_timer(0.4).timeout
	_check(turned.call("front_upper_leg_L") < 0.1 and turned.call("hind_lower_leg_R") < 0.1, "steht nach dem Laufen wieder gerade")
	fox.queue_free()


func _until(done: Callable) -> void:
	var end := Time.get_ticks_msec() + 8000
	while not done.call() and Time.get_ticks_msec() < end:
		await process_frame


func _test_moods() -> void:
	print("Stimmungen und Freudentanz")
	var fox: Node = load("res://animals/arctic_fox/arctic_fox.tscn").instantiate()
	root.add_child(fox)
	await process_frame
	var life: IdleLife = fox.get_node("IdleLife")
	var layer: MoodLayer = fox.get_node("MoodLayer")
	var skeleton: Skeleton3D = fox.get_node("Model/fox_rig/Skeleton3D")
	var body: MeshInstance3D = skeleton.get_node("arctic_fox_body")
	life.random_gestures.clear()
	life.blink_pause = Vector2(100, 100)
	life.twitch_pause = Vector2(100, 100)
	life._blink_in = 100.0
	life._twitch_in = 100.0
	layer.blend_time = 0.1
	# Die Stimmung wirkt nur waehrend das Skelett rechnet, deshalb dort messen
	var seen := {}
	skeleton.skeleton_updated.connect(func() -> void:
		for bone in ["jaw", "ear_01_L", "eyelid_upper_L", "eyelid_lower_L", "tail_03", "nod", "neck"]:
			var index := skeleton.find_bone(bone)
			seen[bone] = rad_to_deg(skeleton.get_bone_pose_rotation(index).angle_to(skeleton.get_bone_rest(index).basis.get_rotation_quaternion())))
	var smile := body.find_blend_shape_by_name("mouth_smile")
	layer.show_mood(&"happy")
	await create_timer(0.4).timeout
	_check(seen["jaw"] > 5.0 and seen["eyelid_lower_L"] > 15.0 and body.get_blend_shape_value(smile) > 0.9, "froehlich: Mund, Lider und Laecheln %s" % seen)
	layer.show_mood(&"sad")
	await create_timer(0.4).timeout
	_check(seen["ear_01_L"] > 20.0 and seen["eyelid_upper_L"] > 15.0 and body.get_blend_shape_value(smile) < 0.01, "traurig: Ohren und Lider haengen %s" % seen)
	life._blink_player.play(&"blink")
	life._blink_player.seek(4.0 / 30.0, true)
	life._blink_player.pause()
	await create_timer(0.1).timeout
	_check(absf(seen["eyelid_upper_L"] - 84.0) < 1.5, "Blinzeln schliesst das Auge auch traurig genau (%.1f Grad)" % seen["eyelid_upper_L"])
	life._blink_player.play(&"blink")
	life._blink_player.advance(1.0)
	layer.show_mood(&"curious", 0.2)
	await create_timer(0.8).timeout
	_check(layer.mood == &"" and seen["nod"] < 0.1 and seen["ear_01_L"] < 0.1, "klingt nach der Dauer ganz ab %s" % seen)
	# Muede: gaehnt erst, nickt dann ein und schreckt wieder hoch
	layer.show_mood(&"tired")
	await create_timer(1.3).timeout
	_check(seen["eyelid_upper_L"] > 25.0 and seen["eyelid_upper_L"] < 60.0, "muede: Augen halb zu %s" % seen)
	await _until(func() -> bool: return life.is_gesturing())
	_check(life._gesture_player.current_animation == "yawn", "muede: gaehnt")
	life._gesture_player.advance(10.0)
	var awake_nod: float = seen["nod"]
	layer._layer._doze_time = 4.2
	await create_timer(0.15).timeout
	_check(seen["nod"] > awake_nod + 6.0 and seen["eyelid_upper_L"] > 60.0, "muede: nickt ein %s" % seen)
	layer._layer._doze_time = 5.5
	await create_timer(0.1).timeout
	_check(seen["eyelid_upper_L"] < 60.0, "muede: schreckt wieder hoch")
	layer.show_mood(&"startled")
	await create_timer(0.35).timeout
	_check(seen["ear_01_L"] > 30.0 and seen["eyelid_upper_L"] < 1.0 and body.get_instance_shader_parameter(&"bristle") > 0.95, "erschrocken: Ohren an, Augen gross, Fell gestraeubt %s" % seen)
	layer.show_mood(&"offended")
	await create_timer(0.4).timeout
	_check(seen["neck"] > 10.0 and seen["nod"] > 15.0 and body.get_instance_shader_parameter(&"bristle") < 0.01, "beleidigt: Kopf weggedreht, Fell wieder glatt %s" % seen)
	# Beim Beenden darf der Kopf nicht auf die andere Seite klappen; mehrmals, weil die Seite gelost wird
	var side: float = layer._layer._side
	for i in 12:
		layer.show_mood(&"")
		layer.show_mood(&"offended")
	_check(layer._layer._side == side, "beleidigt: Kopf bleibt beim Wechsel auf seiner Seite")
	layer.show_mood(&"")
	await create_timer(0.8).timeout
	_check(seen["jaw"] < 0.1 and seen["ear_01_L"] < 0.1 and seen["eyelid_upper_L"] < 0.1 and seen["nod"] < 0.1, "danach alles neutral %s" % seen)
	life.player.speed_scale = 3.0
	# Beim Trinken fuehrt der Auftritt den Kopf, nicht die Stimmung
	for m: StringName in [&"offended", &"tired"]:
		layer.show_mood(m)
		await create_timer(1.4).timeout
		life.drink(1)
		await _until(func() -> bool: return life.current_act() == &"drink_lap")
		_check(seen["nod"] < 3.0, "%s: Kopf bleibt beim Trinken am Wasser %s" % [m, seen["nod"]])
		await _until(func() -> bool: return life.player.current_animation == "idle")
	layer.show_mood(&"")
	life.act(&"startle")
	await _until(func() -> bool: return life.is_acting())
	await _until(func() -> bool: return not life.is_acting())
	await process_frame
	_check(life.player.current_animation == "idle", "steht nach dem Schreck wieder ruhig")
	life.act(&"play")
	await _until(func() -> bool: return life.is_acting())
	_check(life._gesture_player.current_animation == "play_mouth", "spielen: Mund laeuft mit")
	await _until(func() -> bool: return not life.is_acting())
	# Nach dem Schlafen strecken, aber nur wer stehen bleiben will
	life.go_to(&"sleep")
	await _until(func() -> bool: return life.player.current_animation == "sleep")
	life.go_to(&"stand")
	await _until(func() -> bool: return life.is_acting())
	_check(life.current_act() == &"stretch", "streckt sich nach dem Aufwachen")
	await _until(func() -> bool: return not life.is_acting())
	life.go_to(&"sit")
	await _until(func() -> bool: return life.player.current_animation == "sit")
	life.go_to(&"stand")
	await _until(func() -> bool: return life.player.current_animation == "idle")
	_check(not life.is_acting(), "streckt sich nach dem Sitzen nicht noch einmal")
	life.go_to(&"sit")
	await _until(func() -> bool: return life.posture == &"sit")
	life.act(&"joy")
	await _until(func() -> bool: return life.is_acting())
	_check(life.is_acting() and life.posture == &"stand", "Freudentanz steht vorher auf")
	await _until(func() -> bool: return not life.is_acting())
	await process_frame
	_check(life.player.current_animation == "idle", "danach wieder Ruheanimation")

	# Fressen
	var left := []
	life.bite_taken.connect(func(n: int) -> void: left.append(n))
	var snout := skeleton.find_bone("nose")
	var jaw := skeleton.find_bone("jaw")
	var lowest := INF
	var open := 0.0
	life._gesture_player.stop()
	life.eat(2)
	await _until(func() -> bool: return life.is_eating())
	while life.is_eating():
		await process_frame
		lowest = minf(lowest, skeleton.get_bone_global_pose(snout).origin.y)
		open = maxf(open, rad_to_deg(skeleton.get_bone_pose_rotation(jaw).angle_to(skeleton.get_bone_rest(jaw).basis.get_rotation_quaternion())))
	_check(left == [1, 0], "nimmt genau zwei Bissen %s" % [left])
	_check(lowest > 0.02 and lowest < 0.09, "Schnauze kommt bis knapp ueber den Boden (%.3f m)" % lowest)
	_check(open > 12.0, "oeffnet dabei den Mund (%.0f Grad)" % open)
	_check(life._gesture_player.current_animation == "lick", "schleckt sich danach das Maul")
	await _until(func() -> bool: return life.player.current_animation == "idle")
	left.clear()
	life.eat(5)
	await _until(func() -> bool: return left.size() == 1)
	life.go_to(&"sit")
	await _until(func() -> bool: return life.posture == &"sit")
	_check(left.size() == 2, "hoert auf Wunsch nach dem laufenden Bissen auf")
	var sips: Array[int] = []
	life.sip_taken.connect(func(n: int) -> void: sips.append(n))
	lowest = INF
	life._gesture_player.stop()
	life.drink(2)
	await _until(func() -> bool: return life.is_drinking())
	while life.is_drinking():
		await process_frame
		lowest = minf(lowest, skeleton.get_bone_global_pose(snout).origin.y)
	_check(sips == [1, 0] and left.size() == 2, "trinkt genau zwei Runden %s" % [sips])
	_check(lowest > 0.03 and lowest < 0.16, "Schnauze beim Trinken ueber dem Wasser (%.3f m)" % lowest)
	_check(life._gesture_player.current_animation == "lick", "schleckt sich auch nach dem Trinken das Maul")
	await _until(func() -> bool: return life.player.current_animation == "idle")
	life.go_to(&"stand")
	await _until(func() -> bool: return life.player.current_animation == "idle")

	# Umdrehen: Pfoten stehen in der Welt still, das Tier dreht genau um den Winkel
	life.player.speed_scale = 1.0
	var paw := skeleton.find_bone("hind_paw_R")
	life.turn(90.0)
	var last := Vector3.INF
	var slip := 0.0
	while life.is_acting():
		await process_frame
		var place: Vector3 = fox.global_transform * skeleton.get_bone_global_pose(paw).origin
		if last != Vector3.INF and maxf(place.y, last.y) < skeleton.get_bone_global_rest(paw).origin.y + 0.001:
			slip = maxf(slip, Vector2(place.x - last.x, place.z - last.z).length())
		last = place
	_check(absf(rad_to_deg(fox.rotation.y) - 90.0) < 0.1, "dreht nach links um 90 Grad (%.1f)" % rad_to_deg(fox.rotation.y))
	_check(slip < 0.01, "Pfote bleibt beim Umdrehen stehen (%.3f m)" % slip)
	life.turn(-60.0)
	await _until(func() -> bool: return not life.is_acting())
	_check(absf(rad_to_deg(fox.rotation.y) - 30.0) < 0.1, "Zwischenwinkel nach rechts (%.1f)" % rad_to_deg(fox.rotation.y))
	life.player.speed_scale = 3.0
	life.go_to(&"run")
	await _until(func() -> bool: return life.player.current_animation == "run")
	_check(is_equal_approx(life.current_speed(), life.run_speed), "rennt mit run_speed")
	life.go_to(&"sit")
	await _until(func() -> bool: return life.player.current_animation == "sit")
	_check(life.current_speed() == 0.0, "haelt vom Rennen bis zum Sitzen an")
	fox.queue_free()


## Laeuft mit festen Zeitschritten Kurven und misst, ob die Pfoten stehen und kein Bein umschlaegt.
func _test_curves() -> void:
	print("Kurven")
	const STEP := 1.0 / 60.0
	var straight := {}
	for spec: Array in [[&"walk", 0.0], [&"walk", 9.0], [&"walk", -9.0], [&"run", 0.0], [&"run", 9.0]]:
		var fox: Node3D = load("res://animals/arctic_fox/arctic_fox.tscn").instantiate()
		root.add_child(fox)
		await process_frame
		await process_frame
		var life: IdleLife = fox.get_node("IdleLife")
		var skeleton: Skeleton3D = fox.get_node("Model/fox_rig/Skeleton3D")
		life.set_process(false)
		life.player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
		var feet: Array[int] = []
		var legs: Array[int] = []
		for side in ["L", "R"]:
			for kind in ["front", "hind"]:
				feet.append(skeleton.find_bone("%s_paw_%s" % [kind, side]))
				for part in ["upper_leg", "lower_leg", "paw"]:
					legs.append(skeleton.find_bone("%s_%s_%s" % [kind, part, side]))
		var toes := {}
		var turns := {}
		var read := func() -> void:
			for foot in feet:
				toes[foot] = skeleton.get_bone_global_pose(foot) * Vector3(0, 0.05, 0)
			for leg in legs:
				turns[leg] = skeleton.get_bone_pose_rotation(leg)
		skeleton.skeleton_updated.connect(read)
		life.go_to(spec[0])
		life.steer = spec[1]
		var last := {}
		var last_turns := {}
		var slide := 0.0
		var contacts := 0
		var flip := 0.0
		for frame in 300:
			life._process(STEP)
			life.player.advance(STEP)
			fox.position += fox.basis.z * life.current_speed() * STEP
			skeleton.advance(STEP)
			await process_frame
			if frame < 150:
				last.clear()
			for foot in feet:
				var place: Vector3 = fox.transform * toes[foot]
				var ground: float = (skeleton.get_bone_global_rest(foot) * Vector3(0, 0.05, 0)).y + 0.0015
				if last.has(foot) and maxf(place.y, last[foot].y) < ground:
					slide += Vector2(place.x - last[foot].x, place.z - last[foot].z).length()
					contacts += 1
				last[foot] = place
			for leg in legs:
				if last_turns.has(leg):
					flip = maxf(flip, rad_to_deg(turns[leg].angle_to(last_turns[leg])))
			last_turns = turns.duplicate()
		var label := "%s %s" % [spec[0], "geradeaus" if spec[1] == 0.0 else "links" if spec[1] > 0.0 else "rechts"]
		var mean := 1000.0 * slide / maxi(contacts, 1)
		if spec[1] == 0.0:
			straight[spec[0]] = [mean, flip]
		else:
			var limit := life.walk_curve_limit if spec[0] == &"walk" else life.run_curve_limit
			_check(absf(life.current_curve() - signf(spec[1]) * limit) < 0.02, "%s: engste Kurve %.2f" % [label, life.current_curve()])
			_check(contacts > 50 and mean < straight[spec[0]][0] + 0.5, "%s: Pfoten stehen wie geradeaus (%.1f zu %.1f mm je Bild)" % [label, mean, straight[spec[0]][0]])
			# Das aeussere Bein schwingt im Galopp schnell vor (um 55 Grad); beim Umschlagen waren es ueber 100
			_check(flip < 65.0, "%s: kein Bein schlaegt um (%.0f zu %.0f Grad je Bild)" % [label, flip, straight[spec[0]][1]])
			life.go_to(&"stand")
			for frame in 180:
				life._process(STEP)
				life.player.advance(STEP)
				skeleton.advance(STEP)
			_check(life.posture == &"stand" and absf(life.current_curve()) < 0.001, "%s: steht danach wieder gerade" % label)
		fox.queue_free()


func _test_fur_motion() -> void:
	print("Fell in Bewegung")
	var fox: Node3D = load("res://animals/arctic_fox/arctic_fox.tscn").instantiate()
	var motion: FurMotion = fox.get_node("FurMotion")
	motion.wind = Vector3.ZERO
	root.add_child(fox)
	await create_timer(0.3).timeout
	_check(motion.bend_at(&"tail_06").length() < 0.4, "steht im Stand fast still (%.2f)" % motion.bend_at(&"tail_06").length())
	var end := Time.get_ticks_msec() + 800
	while Time.get_ticks_msec() < end:
		fox.position.z += 1.3 * root.get_process_delta_time()
		await process_frame
	var back := motion.bend_at(&"chest")
	_check(back.z < -0.8 and back.length() < 3.4, "weht beim Vorwaertslaufen nach hinten %s" % back)
	fox.position += Vector3(50, 0, 0)
	await process_frame
	await process_frame
	_check(absf(motion.bend_at(&"chest").x) < 0.4, "Versetzen reisst nicht am Fell")
	await create_timer(1.5).timeout
	_check(motion.bend_at(&"chest").length() < 0.15, "kommt wieder zur Ruhe (%.2f)" % motion.bend_at(&"chest").length())
	motion.active = false
	var body: MeshInstance3D = motion.meshes[0]
	_check(body.get_instance_shader_parameter("sway_0") == Vector3.ZERO, "abgeschaltet steht das Fell still")
	fox.queue_free()


func _test_fur_quality() -> void:
	print("Fell-Qualitaet")
	var fox: Node3D = load("res://animals/arctic_fox/arctic_fox.tscn").instantiate()
	var quality: FurQuality = fox.get_node("FurQuality")
	var fur: FurShells = fox.get_node("BodyFur")
	quality.level = FurQuality.Level.HIGH
	# Eigenes Bild fester Groesse, denn ohne Bildschirm ist das Fenster winzig
	var view := SubViewport.new()
	view.size = Vector2i(1280, 800)
	root.add_child(view)
	view.add_child(fox)
	var camera := Camera3D.new()
	camera.fov = 32.0
	view.add_child(camera)
	camera.make_current()
	var chain := func() -> int:
		var number := -1
		var material := fur.target.get_surface_override_material(fur.surface)
		while material != null:
			number += 1
			material = material.next_pass
		return number
	var at := func(distance: float) -> int:
		camera.position = fur.target.global_transform * fur.target.get_aabb().get_center() + Vector3(0, 0, distance)
		await process_frame
		await process_frame
		return chain.call()
	var near := {}
	for level in [FurQuality.Level.HIGH, FurQuality.Level.MEDIUM, FurQuality.Level.LOW]:
		quality.level = level
		near[level] = await at.call(0.8)
	_check(near[1] == fur.layers and near[1] > near[2] and near[2] > near[3] and near[3] >= 10,
			"Schichten je Stufe: hoch %d, mittel %d, niedrig %d" % [near[1], near[2], near[3]])
	quality.level = FurQuality.Level.HIGH
	var far: int = await at.call(12.0)
	var very_far: int = await at.call(80.0)
	_check(far < near[1] and very_far <= far and very_far >= 3, "weniger Schichten in der Ferne (12 m: %d, 80 m: %d)" % [far, very_far])
	_check(await at.call(0.8) == near[1], "aus der Naehe wieder alle Schichten")
	# Bildrate: gleichmaessig 60 aendert nichts, einzelne Haenger auch nicht, dauerhaft 20 schaltet herunter
	quality.set_process(false)
	quality.level = FurQuality.Level.AUTO
	var start := quality.current
	for i in 600:
		quality.watch(1.0 if i % 100 == 0 else 1.0 / 60.0)
	_check(quality.current == start, "bleibt bei fluessigem Lauf auf der Startstufe")
	for i in 110:
		quality.watch(0.05)
	_check(quality.current == FurQuality.Level.MEDIUM, "geht bei Ruckeln eine Stufe herunter")
	for i in 400:
		quality.watch(0.05)
	_check(quality.current == FurQuality.Level.LOW, "und hoechstens bis niedrig")
	view.queue_free()


func _test_camera() -> void:
	print("Testszene und Kamera")
	var viewer: Node = load("res://scenes/model_viewer/model_viewer.tscn").instantiate()
	root.add_child(viewer)
	await process_frame
	var pivot: OrbitCamera = viewer.get_node("OrbitCamera")
	var camera: Camera3D = pivot.get_node("Camera3D")
	var start_yaw := pivot.rotation.y
	var start_distance := camera.position.z

	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	drag.relative = Vector2(200, 0)
	root.push_input(drag)
	await create_timer(0.8).timeout
	_check(absf(pivot.rotation.y - start_yaw) > 0.5, "Ziehen dreht die Kamera")

	for i in 40:
		_wheel(MOUSE_BUTTON_WHEEL_UP)
	await create_timer(0.8).timeout
	_check(absf(camera.position.z - pivot.min_distance) < 0.05, "Zoom hinein stoppt bei %.1f m" % pivot.min_distance)
	for i in 60:
		_wheel(MOUSE_BUTTON_WHEEL_DOWN)
	drag.relative = Vector2(0, -2000)
	root.push_input(drag)
	await create_timer(0.8).timeout
	_check(absf(camera.position.z - pivot.max_distance) < 0.05, "Zoom hinaus stoppt bei %.1f m" % pivot.max_distance)
	_check(camera.global_position.y > 0.0, "Kamera bleibt ueber dem Boden")

	var key := InputEventKey.new()
	key.keycode = KEY_C
	key.pressed = true
	root.push_input(key)
	await create_timer(1.0).timeout
	_check(absf(camera.position.z - start_distance) < 0.05
			and absf(angle_difference(pivot.rotation.y, start_yaw)) < 0.05, "R stellt die Startansicht wieder her")
	viewer.queue_free()


func _wheel(button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	root.push_input(event)
