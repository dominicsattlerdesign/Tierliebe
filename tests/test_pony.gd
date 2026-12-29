extends SceneTree
## Prueft Modell, Clips und Verhalten des Ponys ohne Fenster:
##   godot --headless --fixed-fps 30 --path . --script res://tests/test_pony.gd

const SCENE := "res://animals/pony/pony.tscn"
const LOOPS: Array[StringName] = [&"idle", &"walk", &"run", &"gallop", &"sit", &"lie", &"sleep"]
const CLIPS: Array[StringName] = [&"walk_start", &"walk_stop", &"run_start", &"run_stop", &"gallop_start", &"gallop_stop", &"sit_down", &"stand_up", &"lie_down", &"wake_up",
		&"eat_start", &"eat_bite", &"eat_stop", &"drink_start", &"drink_lap", &"drink_stop", &"graze", &"hay", &"sniff", &"joy", &"startle",
		&"stretch", &"yawn", &"whinny", &"snort", &"scrape", &"shake", &"cuddle", &"peek", &"lick", &"jump_up", &"jump_down", &"blink", &"turn_left_45", &"turn_right_90", &"turn_left_180"]

var _failed := 0


func _initialize() -> void:
	var pony: Node3D = load(SCENE).instantiate()
	root.add_child(pony)
	await process_frame
	var life: IdleLife = pony.get_node("IdleLife")
	var player := life.player
	var skeleton: Skeleton3D = pony.get_node("Model/pony_rig/Skeleton3D")
	var body: MeshInstance3D = skeleton.get_node("pony_body")
	print("Modell")
	var box := body.get_aabb()
	_check(absf(_lowest(skeleton)) < 0.02 and box.size.y > 0.8 and box.size.y < 1.4, "steht auf dem Boden, Hoehe %.2f" % box.size.y)
	_check(body.mesh.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0].size() > 0, "Fell-Attribute")
	for key: String in ["mouth_smile", "mouth_frown", "brow_raise", "brow_worry"]:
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
		var soles := _soles(life, skeleton, body, clip[0], clip[1])
		_check(soles[0] < 0.12, "%s: Sohlen am Boden rutschen nicht (%.0f %% des Tempos)" % [clip[0], soles[0] * 100])
		_check(soles[1] < (0.004 if clip[0] == &"walk" else 0.007), "%s: Zehen tauchen nicht in den Boden (%.1f mm)" % [clip[0], soles[1] * 1000])
	print("Verhalten")
	life.player.play(&"idle")
	for posture: StringName in [&"sleep", &"stand", &"lie", &"run", &"sit", &"stand"]:
		life.go_to(posture)
		_check(await _until(12, func() -> bool: return life.posture == posture and life.heading_for() == posture and not life.is_acting()), "geht in die Haltung %s" % posture)
	for act: StringName in [&"sniff", &"whinny", &"snort", &"joy", &"graze", &"hay", &"scrape", &"shake", &"cuddle", &"jump_up", &"stretch"]:
		life.act(act)
		_check(await _until(3, func() -> bool: return life.current_act() == act) and await _until(8, func() -> bool: return not life.is_acting()), "Auftritt %s" % act)
	_check(_longest_fur(body) > 0.02 and body.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() > 0, "flauschiges Fell (%.2f)" % _longest_fur(body))
	print("Aussehen")
	var animal: AnimalData = load("res://game/data/animals/pony.tres")
	var coat: CoatPainter = pony.get_node("Coat")
	var plain := {}
	for part in animal.looks:
		plain[part.id] = part.choices[0].id
	# Beim Fuchs ist die natuerliche Maehne schon blond, beim Grauen gleicht nichts einem anderen
	plain[&"coat"] = &"grey"
	var recipes := {}
	var count := 1
	for part in animal.looks:
		if String(part.id).begins_with("eye"):
			continue
		count += part.choices.size() - 1
		for choice in part.choices:
			var worn: Dictionary[StringName, StringName] = {}
			worn.assign(plain)
			worn[part.id] = choice.id
			recipes[var_to_str(coat.recipe_of(animal.looks_of(worn)))] = true
	_check(recipes.size() == count, "jede Farbe an jedem Bereich gibt ein anderes Pony (%d von %d)" % [recipes.size(), count])
	_check(animal.looks[0].choices.size() >= 9, "mindestens neun Fellfarben")
	print("ERGEBNIS: %s" % ("OK" if _failed == 0 else "%d Fehler" % _failed))
	quit(mini(_failed, 1))


## Rechnet die Haut der Pfoten nach: [wie stark sie am Boden rutschen (Anteil des Tempos), wie tief sie einsinken (m)].
func _soles(life: IdleLife, skeleton: Skeleton3D, body: MeshInstance3D, clip: StringName, speed: float) -> Array[float]:
	const STEPS := 40
	var arrays := body.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var each := bones.size() / points.size()
	var binds: Array[int] = []
	for i in body.skin.get_bind_count():
		var named := skeleton.find_bone(body.skin.get_bind_name(i))
		binds.append(named if named >= 0 else body.skin.get_bind_bone(i))
	life.player.play(clip)
	var length := life.player.current_animation_length
	var slip := 0.0
	var depth := 0.0
	for foot: String in ["front_paw_L", "front_paw_R", "hind_paw_L", "hind_paw_R"]:
		var bone := skeleton.find_bone(foot)
		var sole: Array[int] = []
		for v in points.size():
			var own := 0.0
			for k in each:
				if binds[bones[v * each + k]] == bone:
					own += weights[v * each + k]
			if own > 0.6 and points[v].y < 0.05:
				sole.append(v)
		var before: PackedVector3Array = []
		var sum := 0.0
		var count := 0
		for step in STEPS + 1:
			life.player.seek(length * step / STEPS, true)
			var moved: Array[Transform3D] = []
			for i in binds.size():
				moved.append(skeleton.get_bone_global_pose(binds[i]) * body.skin.get_bind_pose(i))
			var now: PackedVector3Array = []
			for v in sole:
				var at := Vector3.ZERO
				for k in each:
					at += moved[bones[v * each + k]] * points[v] * weights[v * each + k]
				now.append(at)
				depth = maxf(depth, -at.y)
			for j in before.size():
				if before[j].y < 0.005 and now[j].y < 0.005:
					sum += absf((now[j].z - before[j].z) / (length / STEPS) + speed)
					count += 1
			before = now
		slip = maxf(slip, sum / maxi(count, 1) / speed)
	return [slip, depth]


## Die Hufe sind ein eigenes Netz, das Fell faengt erst darueber an.
func _lowest(skeleton: Skeleton3D) -> float:
	var lowest := INF
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		lowest = minf(lowest, mesh.get_aabb().position.y)
	return lowest


func _longest_fur(body: MeshInstance3D) -> float:
	var data: PackedFloat32Array = body.mesh.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0]
	var longest := 0.0
	for i in range(3, data.size(), 4):
		longest = maxf(longest, data[i])
	return longest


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
