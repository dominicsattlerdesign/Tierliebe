extends SceneTree
## Prueft Modellstruktur, Fell-Attribute, Rig und Kamera ohne Fenster:
##   godot --headless --path . --script res://tests/test_arctic_fox.gd

const BONES := [
	"root", "hips", "spine", "chest", "neck", "head", "jaw", "nose", "ribcage",
	"tail_01", "tail_02", "tail_03", "tail_04", "tail_05", "tail_06",
]
const PAIRED_BONES := [
	"ear_01", "ear_02", "eye", "eye_rim", "eyelid_upper", "eyelid_lower",
	"front_upper_leg", "front_lower_leg", "front_paw",
	"hind_upper_leg", "hind_lower_leg", "hind_paw",
]

var _failed := 0


func _initialize() -> void:
	_test_glb_alone()
	await _test_fox_scene()
	await _test_idle()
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
	key.keycode = KEY_R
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
