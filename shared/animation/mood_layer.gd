class_name MoodLayer
extends Node
## Legt eine Stimmung (froehlich, muede, beleidigt ...) weich ueber alles, was das Tier gerade tut.
##
## Reine Darstellung: Welche Stimmung gilt, entscheidet jemand anderes ueber show_mood(). Die Pose wirkt als
## Unterschied zur Ruhepose nach den Animationen. Beim Blinzeln geben die Lider nach, bei Mundgesten der
## Mund, im Schlaf ruht alles.

signal mood_changed(mood: StringName)

@export var life: IdleLife
@export var skeleton: Skeleton3D
@export var moods: Array[Mood] = []
## Dauer eines Stimmungswechsels in Sekunden.
@export_range(0.05, 3.0, 0.05) var blend_time := 0.6
## Lidknochen, an dem das Blinzeln gemessen wird, und sein Winkel bei geschlossenem Auge.
@export var lid_bone: StringName = &"eyelid_upper_L"
@export var lid_closed_degrees := 84.0
## Je weiter die Lider zu sind, desto mehr wachsen oder schrumpfen diese Knochen (Anteil bei geschlossenem Auge),
## damit Augapfel und Lidrand nicht durchs Lid stossen. Wie close_eyes() in foxbuild/postures.py.
@export var lid_scales: Dictionary[StringName, float] = {
	&"eyelid_upper_L": 0.045, &"eyelid_upper_R": 0.045, &"eyelid_lower_L": 0.045, &"eyelid_lower_R": 0.045,
	&"eye_rim_L": -0.14, &"eye_rim_R": -0.14}
## Knochen, die beim Blinzeln bzw. bei Mundgesten nachgeben (Namensanfaenge).
@export var lid_bones: PackedStringArray = ["eyelid_", "eyelash_"]
@export var mouth_bones: PackedStringArray = ["jaw", "lip_", "tongue_", "mouth_"]
## Schwanzglieder von der Wurzel zur Spitze.
@export var tail_bones: PackedStringArray = []
@export var tilt_bone: StringName = &"nod"
## Kopf wegdrehen: Knochen und ihr Anteil; dazu die Augen, die beim Schielen zurueckschauen.
@export var look_bones: Dictionary[StringName, float] = {&"neck": 0.4, &"nod": 0.6}
@export var eye_bones: PackedStringArray = ["eye_L", "eye_R"]
## So stark bewegt die Stimmung den Schwanz je Haltung; fehlt eine, dann voll. Am Boden wuerde er sonst einsinken.
@export var wag_in: Dictionary[StringName, float] = {}
@export var lift_tail_in: Array[StringName] = [&"stand", &"walk", &"run"]
## Auftritte, die den Schwanz selbst wedeln lassen.
@export var own_wag_acts: Array[StringName] = [&"joy", &"play"]
## Auftritte, die den Kopf brauchen: Hier senkt, neigt oder dreht ihn keine Stimmung.
@export var own_head_acts: Array[StringName] = [
	&"eat_start", &"eat_bite", &"eat_stop", &"drink_start", &"drink_lap", &"drink_stop", &"play", &"stretch"]

## Aktuelle Stimmung; leer = neutral.
var mood: StringName = &""

var _layer: _Layer


func _ready() -> void:
	_layer = _Layer.new()
	_layer.name = "MoodLayer"
	_layer.owner_node = self
	# Das Skelett baut seine Kinder gerade noch auf
	skeleton.add_child.call_deferred(_layer)
	_layer.setup()


## Zeigt eine Stimmung; leer = neutral. Mit seconds > 0 klingt sie danach von selbst ab.
func show_mood(new_mood: StringName, seconds := 0.0) -> void:
	if new_mood != &"" and not moods.any(func(m: Mood) -> bool: return m.name == new_mood):
		push_warning("MoodLayer: Stimmung '%s' gibt es nicht." % new_mood)
		return
	if not is_node_ready():
		await ready
	_layer.remaining = seconds if seconds > 0.0 else INF
	if new_mood != mood:
		mood = new_mood
		_layer.begin(_find(new_mood))
		mood_changed.emit(mood)


func _find(which: StringName) -> Mood:
	for m in moods:
		if m.name == which:
			return m
	return null


## Wie stark eine Stimmung gerade zu sehen ist, 0 bis 1.
func strength(which: StringName) -> float:
	return smoothstep(0.0, 1.0, _layer.weights.get(which, 0.0))


## Rechnet nach den Animationen; das Skelett stellt die animierte Pose danach selbst wieder her.
class _Layer extends SkeletonModifier3D:
	var owner_node: MoodLayer
	var weights: Dictionary[StringName, float] = {}
	var remaining := INF
	## je Stimmung: Knochen -> [Verschiebung, Drehung], relativ zur Ruhepose
	var _poses: Dictionary[StringName, Dictionary] = {}
	var _shape_targets: Array[Array] = []
	var _lids: Dictionary[int, bool] = {}
	var _mouth: Dictionary[int, bool] = {}
	var _tail: PackedInt32Array = []
	var _nod := -1
	var _awake := 1.0
	var _mouth_free := 1.0
	var _head_free := 1.0
	var _wag_factor := 1.0
	var _lift_factor := 1.0
	var _wag_phase := 0.0
	var _tilt := 1.0
	var _tilt_goal := 1.0
	var _tilt_in := 3.0
	var _blend := 0.6
	var _gesture: StringName = &""
	var _gesture_in := 0.0
	var _doze_time := 0.0
	var _doze := 0.0
	var _tremble_time := 0.0
	var _side := 1.0
	var _peek := 0.0
	var _turned_away := 0.0
	var _peek_in := 3.0
	var _furry: Array[MeshInstance3D] = []
	var _bristled := 0.0

	func setup() -> void:
		var sk := owner_node.skeleton
		_nod = sk.find_bone(owner_node.tilt_bone)
		for bone_name in owner_node.tail_bones:
			_tail.append(sk.find_bone(bone_name))
		for bone in sk.get_bone_count():
			var bone_name := sk.get_bone_name(bone)
			if _starts_with(bone_name, owner_node.lid_bones):
				_lids[bone] = true
			elif _starts_with(bone_name, owner_node.mouth_bones):
				_mouth[bone] = true
		for m in owner_node.moods:
			weights[m.name] = 0.0
			_poses[m.name] = _read_pose(sk, owner_node.life.player.get_animation(m.pose))
			for child in sk.get_children():
				var mesh := child as MeshInstance3D
				if mesh == null:
					continue
				for shape: StringName in m.shapes:
					var index := mesh.find_blend_shape_by_name(shape)
					if index >= 0:
						_shape_targets.append([mesh, index, m.name, m.shapes[shape]])

		for child in sk.get_children():
			if child is MeshInstance3D and owner_node.moods.any(func(m: Mood) -> bool: return m.bristle > 0.0):
				_furry.append(child)

	## Eine Stimmung faengt an; null = zurueck zu neutral.
	func begin(m: Mood) -> void:
		_blend = m.blend_time if m != null and m.blend_time > 0.0 else owner_node.blend_time
		_gesture = m.opening_gesture if m != null else &""
		_gesture_in = _blend + 0.4
		_doze_time = 0.0
		_peek_in = randf_range(2.0, 3.5)
		# Die Seite nur wechseln, solange der Kopf nicht schon weggedreht ist, sonst klappt er herum
		if _turned_away < 0.01:
			_side = -1.0 if randf() < 0.5 else 1.0

	func _starts_with(text: String, beginnings: PackedStringArray) -> bool:
		for beginning in beginnings:
			if text.begins_with(beginning):
				return true
		return false

	func _read_pose(sk: Skeleton3D, animation: Animation) -> Dictionary:
		var pose := {}
		for track in animation.get_track_count():
			var bone := sk.find_bone(animation.track_get_path(track).get_concatenated_subnames())
			if bone < 0:
				continue
			var rest := sk.get_bone_rest(bone)
			var entry: Array = pose.get_or_add(bone, [Vector3.ZERO, Quaternion.IDENTITY])
			match animation.track_get_type(track):
				Animation.TYPE_POSITION_3D:
					entry[0] = animation.position_track_interpolate(track, 0.0) - rest.origin
				Animation.TYPE_ROTATION_3D:
					entry[1] = rest.basis.get_rotation_quaternion().inverse() * animation.rotation_track_interpolate(track, 0.0)
		return pose

	func _process_modification_with_delta(delta: float) -> void:
		var sk := get_skeleton()
		var life := owner_node.life
		remaining -= delta
		if remaining <= 0.0 and owner_node.mood != &"":
			owner_node.show_mood(&"")
		var step := delta / _blend
		_life_signs(delta)
		_awake = move_toward(_awake, 1.0 if life.is_awake() else 0.0, step)
		_mouth_free = move_toward(_mouth_free, 0.0 if life.is_gesturing() else 1.0, delta / 0.15)
		_head_free = move_toward(_head_free, 0.0 if life.current_act() in owner_node.own_head_acts else 1.0, delta / 0.5)
		var posture := life.heading_for()
		_wag_factor = move_toward(_wag_factor, owner_node.wag_in.get(posture, 1.0) if not life.current_act() in owner_node.own_wag_acts else 0.0, step)
		_lift_factor = move_toward(_lift_factor, 1.0 if posture in owner_node.lift_tail_in else 0.0, step)
		_tilt_in -= delta
		if _tilt_in <= 0.0:
			_tilt_goal = -_tilt_goal
			_tilt_in = randf_range(2.5, 5.0)
		_tilt = lerpf(_tilt, _tilt_goal, 1.0 - exp(-delta * 6.0))

		var awake := smoothstep(0.0, 1.0, _awake)
		var lid := sk.find_bone(owner_node.lid_bone)
		var closed := rad_to_deg(sk.get_bone_pose_rotation(lid).angle_to(sk.get_bone_rest(lid).basis.get_rotation_quaternion()))
		var lids_free := clampf(1.0 - closed / owner_node.lid_closed_degrees, 0.0, 1.0)
		var wag := 0.0
		var wag_speed := 0.0
		var total := 0.0
		var roll := 0.0
		var sink := 0.0
		var shiver := 0.0
		var away := 0.0
		var bristle := 0.0
		var head := smoothstep(0.0, 1.0, _head_free)
		for m in owner_node.moods:
			weights[m.name] = move_toward(weights[m.name], 1.0 if m.name == owner_node.mood else 0.0, step)
			var weight := owner_node.strength(m.name) * awake
			if weight <= 0.0:
				continue
			_apply(sk, _poses[m.name], weight, lids_free, 1.0 + 0.75 * _doze if m.doze > 0.0 else 1.0)
			wag += weight * m.wag_degrees
			wag_speed += weight * m.wag_speed
			total += weight
			roll += weight * m.head_tilt * _tilt
			sink += weight * m.doze * _doze
			shiver += weight * m.tremble
			away += weight * m.look_away
			bristle += weight * m.bristle
		_fit_lids(sk, lid)
		for target in _shape_targets:
			target[0].set_blend_shape_value(target[1], 0.0)
		for target in _shape_targets:
			var value: float = target[0].get_blend_shape_value(target[1])
			target[0].set_blend_shape_value(target[1], value + owner_node.strength(target[2]) * awake * target[3])
		roll *= head
		sink *= head
		away *= head
		if absf(roll) > 0.01:
			var bone := sk.find_bone(owner_node.tilt_bone)
			_turn_in_model(sk, bone, Vector3.BACK, deg_to_rad(roll))
		if absf(sink) > 0.01:
			_turn_in_model(sk, sk.find_bone(owner_node.tilt_bone), Vector3.RIGHT, deg_to_rad(sink * _mouth_free))
		_turned_away = away
		if away > 0.01:
			_look_away(sk, deg_to_rad(away) * _side)
		if shiver > 0.01:
			var shake := deg_to_rad(shiver) * (sin(_tremble_time * 71.0) + 0.5 * sin(_tremble_time * 97.0))
			_turn_in_model(sk, sk.find_bone(owner_node.tilt_bone), Vector3.UP, shake)
		if not is_equal_approx(bristle, _bristled):
			_bristled = bristle
			for mesh in _furry:
				mesh.set_instance_shader_parameter(&"bristle", bristle)
		if total > 0.0:
			_wag_phase = fmod(_wag_phase + delta * TAU * wag_speed / total, TAU)
			_wag(sk, deg_to_rad(wag) * _wag_factor)

	func _fit_lids(sk: Skeleton3D, lid: int) -> void:
		var angle := sk.get_bone_pose_rotation(lid).angle_to(sk.get_bone_rest(lid).basis.get_rotation_quaternion())
		var shut := smoothstep(0.14, 0.28, rad_to_deg(angle) / owner_node.lid_closed_degrees)
		for bone_name in owner_node.lid_scales:
			var bone := sk.find_bone(bone_name)
			var grow := owner_node.lid_scales[bone_name]
			var now := sk.get_bone_pose_scale(bone).x
			var wanted := 1.0 + grow * shut
			sk.set_bone_pose_scale(bone, Vector3.ONE * (maxf(now, wanted) if grow > 0.0 else minf(now, wanted)))

	## Was die Stimmungen von sich aus tun: einnicken, zittern, zurueckschielen, gaehnen.
	func _life_signs(delta: float) -> void:
		_tremble_time = fmod(_tremble_time + delta, 1000.0)
		# Erst zu Ende gaehnen, dann einnicken
		_doze_time = 0.0 if _gesture or owner_node.life.is_gesturing() else fmod(_doze_time + delta, 6.0)
		# Drei Sekunden absacken, hochschrecken, kurz wach bleiben
		_doze = smoothstep(1.4, 4.4, _doze_time) * (1.0 - smoothstep(4.5, 4.75, _doze_time)) - 0.25 * smoothstep(4.6, 4.8, _doze_time) * (1.0 - smoothstep(4.8, 5.4, _doze_time))
		_peek_in -= delta
		if _peek_in < -1.3:
			_peek_in = randf_range(2.8, 5.0)
		_peek = lerpf(_peek, 1.0 if _peek_in < 0.0 else 0.0, 1.0 - exp(-delta * 9.0))
		if _gesture:
			_gesture_in -= delta
			if _gesture_in <= 0.0:
				owner_node.life.gesture(_gesture)
				_gesture = &""

	## Kopf weg, beim Schielen ein Stueck zurueck und die Augen ganz.
	func _look_away(sk: Skeleton3D, angle: float) -> void:
		for bone_name in owner_node.look_bones:
			_turn_in_model(sk, sk.find_bone(bone_name), Vector3.UP, angle * owner_node.look_bones[bone_name] * (1.0 - 0.35 * _peek))
		for bone_name in owner_node.eye_bones:
			_turn_in_model(sk, sk.find_bone(bone_name), Vector3.UP, angle * lerpf(0.12, -0.55, _peek))

	func _apply(sk: Skeleton3D, pose: Dictionary, weight: float, lids_free: float, drowsy: float) -> void:
		for bone: int in pose:
			var w := weight
			if _lids.has(bone):
				w *= lids_free * drowsy
			elif _mouth.has(bone):
				w *= _mouth_free
			elif bone in _tail:
				w *= _lift_factor
			elif bone == _nod:
				w *= smoothstep(0.0, 1.0, _head_free)
			var entry: Array = pose[bone]
			sk.set_bone_pose_position(bone, sk.get_bone_pose_position(bone) + entry[0] * w)
			sk.set_bone_pose_rotation(bone, sk.get_bone_pose_rotation(bone) * Quaternion.IDENTITY.slerp(entry[1], w))

	## Wedeln um die Hochachse, zur Spitze hin verzoegert; so bleibt der Schwanz auf seiner Hoehe.
	func _wag(sk: Skeleton3D, amount: float) -> void:
		for i in _tail.size():
			_turn_in_model(sk, _tail[i], Vector3.UP, amount * sin(_wag_phase - 0.45 * i))

	func _turn_in_model(sk: Skeleton3D, bone: int, axis: Vector3, angle: float) -> void:
		var parent := sk.get_bone_global_pose(sk.get_bone_parent(bone)).basis.get_rotation_quaternion()
		var turn := parent.inverse() * Quaternion(axis, angle) * parent
		sk.set_bone_pose_rotation(bone, turn * sk.get_bone_pose_rotation(bone))
