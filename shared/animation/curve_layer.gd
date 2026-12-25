class_name CurveLayer
extends Node
## Laesst ein Tier beim Laufen und Rennen Kurven gehen, ohne eigene Kurven-Clips.
##
## Die Clips laufen geradeaus. Nach der Animation wird der Weg jeder Pfote auf den Kreisbogen gelegt, den das
## Tier gerade geht (IdleLife.current_curve()); aeussere Pfoten machen so von selbst groessere Schritte, und stehende
## Pfoten bleiben auf dem Boden stehen. Dazu biegt und neigt sich der Koerper in die Kurve, der Kopf blickt
## voraus und der Schwanz zieht nach. Das Tier schaut nach +Z, positiv = nach links.

@export var life: IdleLife
@export var skeleton: Skeleton3D
## Pfotenknochen; darueber muessen je zwei Beinknochen liegen.
@export var feet: PackedStringArray = []
## Biegung um die Hochachse je Knochen, in Grad bei 1 m Kurvenradius.
@export var bends: Dictionary[StringName, float] = {}
## Blick in die Kurve je Knochen, in Grad bei der engsten Kurve.
@export var looks: Dictionary[StringName, float] = {}
## Dieser Knochen neigt den Koerper zur Kurvenmitte, der andere haelt den Kopf wieder gerader.
@export var lean_bone: StringName = &"hips"
@export var level_bone: StringName = &"neck"
## 1 = so viel Neigung, wie die Fliehkraft verlangt.
@export_range(0.0, 2.0, 0.05) var lean := 1.2
@export_range(0.0, 1.0, 0.05) var level_share := 0.6
## Schwanzglieder von der Wurzel zur Spitze und ihre Biegung je Glied, in Grad bei der engsten Kurve.
@export var tail_bones: PackedStringArray = []
@export_range(-30.0, 30.0, 0.5) var tail_degrees := 5.0

var _layer: _Layer


func _ready() -> void:
	_layer = _Layer.new()
	_layer.name = "CurveLayer"
	_layer.owner_node = self
	_layer.setup()
	# Das Skelett baut seine Kinder gerade noch auf
	skeleton.add_child.call_deferred(_layer)


class _Layer extends SkeletonModifier3D:
	const SOFT_STRETCH := 0.03

	var owner_node: CurveLayer
	## je Pfote: [oberer, unterer Beinknochen, Pfote, Zehenspitze im Pfotenknochen, ihr z in der Ruhepose]
	var _legs: Array[Array] = []
	var _tail: PackedInt32Array = []
	var _tail_share: PackedFloat32Array = []
	var _share := 0.0

	func setup() -> void:
		var sk := owner_node.skeleton
		for foot_name in owner_node.feet:
			var foot := sk.find_bone(foot_name)
			if foot < 0:
				push_warning("CurveLayer: Knochen '%s' fehlt." % foot_name)
				continue
			var lower := sk.get_bone_parent(foot)
			var rest := sk.get_bone_global_rest(foot)
			# Der Knochen zeigt entlang +Y zu den Zehen; der Ballen liegt etwa eine halbe Schienbeinlaenge davor
			var toe := Vector3(0, rest.origin.distance_to(sk.get_bone_global_rest(lower).origin) * 0.5, 0)
			_legs.append([sk.get_bone_parent(lower), lower, foot, toe, (rest * toe).z])
		for bone_name in owner_node.tail_bones:
			_tail.append(sk.find_bone(bone_name))
			_tail_share.append(0.0)

	func _process_modification_with_delta(delta: float) -> void:
		var curve := owner_node.life.current_curve()
		_share = owner_node.life.curve_share()
		var lag := 0.0
		for i in _tail.size():
			# Jedes Glied folgt dem davor etwas spaeter
			var ahead := _share if i == 0 else _tail_share[i - 1]
			_tail_share[i] = lerpf(_tail_share[i], ahead, 1.0 - exp(-delta * 14.0))
			lag = maxf(lag, absf(_tail_share[i]))
		if absf(curve) < 0.001 and lag < 0.001:
			return
		var sk := get_skeleton()
		var goals: Array[Transform3D] = []
		var ways: PackedVector3Array = []
		var sides: PackedVector3Array = []
		for leg in _legs:
			var foot: Transform3D = sk.get_bone_global_pose(leg[2])
			var onto_arc := _arc(curve, (foot * leg[3]).z, leg[4])
			goals.append(onto_arc * foot)
			var hip := sk.get_bone_global_pose(leg[0]).origin
			var way := (foot.origin - hip).normalized()
			var knee := sk.get_bone_global_pose(leg[1]).origin - hip
			ways.append(way)
			sides.append((knee - way * knee.dot(way)).normalized())
		_bend_body(sk, curve)
		for i in _tail.size():
			_turn_in_model(sk, _tail[i], Vector3.UP, deg_to_rad(owner_node.tail_degrees) * _tail_share[i])
		for i in _legs.size():
			_place(sk, _legs[i], goals[i], ways[i], sides[i])

	## Legt eine Pfote, die geradeaus bei z staende, auf den Kreisbogen um den Punkt (1 / curve, 0, 0).
	func _arc(curve: float, z: float, rest_z: float) -> Transform3D:
		if absf(curve) < 0.001:
			return Transform3D.IDENTITY
		var center := Vector3(1.0 / curve, 0, 0)
		var turn := Basis(Vector3.UP, curve * (z - rest_z))
		return Transform3D(turn, center - turn * (center + Vector3(0, 0, z - rest_z)))

	func _bend_body(sk: Skeleton3D, curve: float) -> void:
		var speed := owner_node.life.current_speed()
		var tilt := atan(speed * speed * curve / 9.81) * owner_node.lean
		_turn_in_model(sk, sk.find_bone(owner_node.lean_bone), Vector3.BACK, -tilt)
		for bone_name in owner_node.bends:
			_turn_in_model(sk, sk.find_bone(bone_name), Vector3.UP, deg_to_rad(owner_node.bends[bone_name]) * curve)
		_turn_in_model(sk, sk.find_bone(owner_node.level_bone), Vector3.BACK, tilt * owner_node.level_share)
		for bone_name in owner_node.looks:
			_turn_in_model(sk, sk.find_bone(bone_name), Vector3.UP, deg_to_rad(owner_node.looks[bone_name]) * _share)

	## Zwei-Knochen-IK: Pfote genau an ihren Platz. Das Knie zeigt wie in der Animation (side, quer zum Weg
	## way_was von der Huefte zur Pfote), nur mit dem Bein mitgedreht; so kann es nicht umschlagen.
	func _place(sk: Skeleton3D, leg: Array, goal: Transform3D, way_was: Vector3, side_was: Vector3) -> void:
		var hip := sk.get_bone_global_pose(leg[0]).origin
		var knee := sk.get_bone_global_pose(leg[1]).origin
		var ankle := sk.get_bone_global_pose(leg[2]).origin
		var upper := hip.distance_to(knee)
		var lower := knee.distance_to(ankle)
		var way := goal.origin - hip
		# Kurz vor dem Durchstrecken wird das Bein weich gebremst, sonst schnappt das Knie auf
		var soft := (upper + lower) * SOFT_STRETCH * minf(absf(_share) * 4.0, 1.0) + 0.0001
		var free := upper + lower - soft
		var distance := maxf(way.length(), absf(upper - lower) + 0.001)
		if distance > free:
			distance = free + soft * (1.0 - exp((free - distance) / soft))
		way = way.normalized()
		var side := Quaternion(way_was, way) * side_was
		var along := (upper * upper + distance * distance - lower * lower) / (2.0 * distance)
		var new_knee := hip + way * along + side * sqrt(maxf(upper * upper - along * along, 0.0))
		_aim(sk, leg[0], knee - hip, new_knee - hip)
		ankle = sk.get_bone_global_pose(leg[2]).origin
		_aim(sk, leg[1], ankle - new_knee, hip + way * distance - new_knee)
		var parent := sk.get_bone_global_pose(leg[1]).basis.get_rotation_quaternion()
		sk.set_bone_pose_rotation(leg[2], parent.inverse() * goal.basis.get_rotation_quaternion())

	func _aim(sk: Skeleton3D, bone: int, from: Vector3, to: Vector3) -> void:
		_rotate(sk, bone, Quaternion(from.normalized(), to.normalized()))

	func _turn_in_model(sk: Skeleton3D, bone: int, axis: Vector3, angle: float) -> void:
		_rotate(sk, bone, Quaternion(axis, angle))

	func _rotate(sk: Skeleton3D, bone: int, turn: Quaternion) -> void:
		var parent := sk.get_bone_global_pose(sk.get_bone_parent(bone)).basis.get_rotation_quaternion()
		sk.set_bone_pose_rotation(bone, parent.inverse() * turn * parent * sk.get_bone_pose_rotation(bone))
