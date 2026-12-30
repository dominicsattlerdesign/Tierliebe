class_name SnakeBody
extends Node
## Legt den langen Koerper der Schlange hinter ihren Kopf.
##
## Die Clips bewegen nur Hals und Kopf. Dieser Knoten merkt sich den Weg, den die Schlange genommen hat, und fuehrt jedes
## Glied genau dort entlang, mit einer Welle, die am Boden stehen bleibt: So schiebt sie sich wirklich vorwaerts, statt zu
## rutschen, auch ueber Aeste. Beim Ausruhen legt sich der Koerper zu einem Kringel; wie weit, sagt der Knochen coil.
## Alles ist reine Darstellung und rechnet in den Koordinaten des Elternknotens der Schlange.

## Abstand der gemerkten Wegpunkte.
const DOT := 0.07
## Staerker knickt der Koerper zwischen zwei Gliedern nicht.
const MAX_BEND := deg_to_rad(38.0)
## So dick ist sie auf ihrer ganzen Laenge, vom Hals bis zur Schwanzspitze (wie GIRTH in snakebuild/shape.py).
const GIRTH: Array[Vector2] = [Vector2(0.0, 0.108), Vector2(0.20, 0.108), Vector2(0.50, 0.124), Vector2(0.90, 0.138), Vector2(1.40, 0.138),
		Vector2(1.85, 0.122), Vector2(2.25, 0.096), Vector2(2.60, 0.064), Vector2(2.85, 0.036), Vector2(3.02, 0.013)]

## Die ganze Schlange; ihr Ort ist die Stelle, an der der Hals den Boden verlaesst.
@export var body: Node3D
@export var skeleton: Skeleton3D
@export var spine_prefix := "spine_"
@export var neck_bone: StringName = &"neck"
@export var coil_bone: StringName = &"coil"
@export_group("Schlaengeln")
## Wie weit die Welle zur Seite geht und wie lang sie ist.
@export var sway := 0.125
@export var wave_length := 1.15
@export_group("Kringel")
@export var coil_start := 0.20
## So viel weiter liegt jede Runde aussen.
@export var coil_gap := 0.275

## Weg im Zuhause mitnehmen; ohne Spiel drumherum (Vorschau) liegt sie einfach lose da, auch wenn man sie dreht.
var follows := false
## So weit reicht das Zuhause: Kein Teil des Koerpers kommt darueber hinaus. Leer = keine Grenze.
var limits := Rect2()
## 1 = am Boden, 0 = auf einem Ast: Dort liegt sie gestreckt und kringelt sich nicht.
var on_ground := 1.0

var _layer: _Layer


func _ready() -> void:
	_layer = _Layer.new()
	_layer.name = "SnakeBody"
	_layer.owner_node = self
	_layer.setup()
	# Das Skelett baut seine Kinder gerade noch auf
	skeleton.add_child.call_deferred(_layer)


## Neu hingesetzt: Der Koerper liegt lose im Bogen um sie herum.
func settle() -> void:
	_layer.trail.clear()


## Ein Bissen rutscht sichtbar nach hinten.
func swallow() -> void:
	_layer.gulp = 0.0


## Mitte eines Glieds in den Koordinaten des Elternknotens; 0 = Hals, 1 = Schwanzspitze.
func point_at(share: float) -> Vector3:
	return _layer.spots[clampi(roundi(share * (_layer.spots.size() - 1)), 0, _layer.spots.size() - 1)] if not _layer.spots.is_empty() else body.position


func spots() -> PackedVector3Array:
	return _layer.spots


static func radius_at(along: float) -> float:
	for i in range(1, GIRTH.size()):
		if along <= GIRTH[i].x:
			return lerpf(GIRTH[i - 1].y, GIRTH[i].y, inverse_lerp(GIRTH[i - 1].x, GIRTH[i].x, along))
	return GIRTH[-1].y


class _Layer extends SkeletonModifier3D:
	## Weiter weg als beim Besuch (Meter).
	const FAR_AWAY := 6.2

	var owner_node: SnakeBody
	## Gemerkter Weg, das Neueste zuletzt, und wie stark sie dort schlaengelt.
	var trail: PackedVector3Array = []
	var trail_sway: PackedFloat32Array = []
	## Zurueckgelegte Strecke am letzten Punkt; daran haengt die Welle.
	var gone := 0.0
	var spots: PackedVector3Array = []
	var gulp := INF

	var _bones: PackedInt32Array = []
	var _rests: Array[Basis] = []
	var _radius: PackedFloat32Array = []
	var _step := 0.1
	var _neck := -1
	var _coil := -1
	var _neck_rest: Basis
	var _to_root: Transform3D
	var _rel: Transform3D
	var _lift: PackedFloat32Array = []
	var _lift_goal: PackedFloat32Array = []
	var _turn := 0
	var _side := 1.0
	var _coiled := 0.0
	var _coil_yaw := 0.0
	var _breath := 0.0
	var _length := 3.0
	var _poses: Array[Transform3D] = []
	var _waited := 0.0
	var _skipped := 0

	func setup() -> void:
		var sk := owner_node.skeleton
		while true:
			var bone := sk.find_bone("%s%02d" % [owner_node.spine_prefix, _bones.size() + 1])
			if bone < 0:
				break
			_bones.append(bone)
			_rests.append(sk.get_bone_global_rest(bone).basis)
		_step = sk.get_bone_global_rest(_bones[0]).origin.distance_to(sk.get_bone_global_rest(_bones[1]).origin)
		_length = _step * _bones.size()
		for i in _bones.size() + 1:
			_radius.append(SnakeBody.radius_at(i * _step))
		_neck = sk.find_bone(owner_node.neck_bone)
		_coil = sk.find_bone(owner_node.coil_bone)
		_neck_rest = sk.get_bone_global_rest(_neck).basis
		_to_root = sk.get_bone_global_rest(sk.get_bone_parent(_bones[0])).affine_inverse()
		var up: Node = sk
		while up != owner_node.body:
			_rel = (up as Node3D).transform * _rel
			up = up.get_parent()
		_lift.resize(_bones.size() + 1)
		_lift_goal.resize(_bones.size() + 1)

	func _process_modification_with_delta(delta: float) -> void:
		var sk := get_skeleton()
		var frame := owner_node.body.transform if owner_node.follows else Transform3D.IDENTITY
		frame = Transform3D(frame.basis.orthonormalized(), frame.origin)
		_remember(frame)
		# Von weitem reicht jedes zweite Bild, ausserhalb des Bildes jedes achte
		_waited += delta
		_skipped += 1
		if _skipped < _pause() and _poses.size() == _bones.size():
			for i in _bones.size():
				sk.set_bone_pose(_bones[i], _poses[i])
			return
		delta = _waited
		_waited = 0.0
		_skipped = 0
		var place := frame * _rel
		var neck := place * sk.get_bone_global_pose(_neck)
		var backward := -((neck.basis * _neck_rest.inverse() * _rel.basis.inverse()).z).normalized()
		var path := _path(frame, neck.origin, backward, delta)
		_lay(path, neck.origin, backward, delta)
		_dress(sk, place, delta)

	## Alle wie viele Bilder der Koerper neu gelegt wird.
	func _pause() -> int:
		var body := owner_node.body
		var camera := body.get_viewport().get_camera_3d()
		if camera == null:
			return 1
		var at := body.global_position
		if not body.is_visible_in_tree() or not camera.is_position_in_frustum(at) and camera.global_position.distance_to(at) > FAR_AWAY * 0.5:
			return 8
		return 2 if camera.global_position.distance_to(at) > FAR_AWAY else 1

	## Haelt den Weg fest; nach einem Sprung an einen anderen Ort beginnt er neu.
	func _remember(frame: Transform3D) -> void:
		var here := frame.origin
		if not trail.is_empty() and trail[-1].distance_to(here) > 1.0:
			trail.clear()
		if trail.is_empty():
			_lie_loose(frame)
		var way := here.distance_to(trail[-1])
		if way >= DOT:
			trail.append(here)
			trail_sway.append(owner_node.on_ground)
			gone += way
			if trail.size() > 90:
				trail = trail.slice(-70)
				trail_sway = trail_sway.slice(-70)

	## Ein loser Bogen, der auch in ein kleines Zuhause passt.
	func _lie_loose(frame: Transform3D) -> void:
		trail_sway.clear()
		var points: PackedVector3Array = []
		var turned := 0.0
		var at := frame.origin
		var dir := -frame.basis.z
		var limits := owner_node.limits
		var side := 1.0
		if limits.has_area():
			# Zur Mitte des Zuhauses hin
			var inward := Vector3(limits.get_center().x, at.y, limits.get_center().y) - at
			side = signf(dir.cross(inward).y) if absf(dir.cross(inward).y) > 0.01 else 1.0
		while points.size() * DOT < _length + 0.4:
			points.append(at)
			dir = dir.rotated(Vector3.UP, side * DOT / (0.36 + 0.055 * turned))
			turned += DOT / (0.36 + 0.055 * turned)
			at += dir * DOT
		points.reverse()
		trail = points
		trail_sway.resize(points.size())
		trail_sway.fill(0.0)
		_coiled = 0.0

	## Der Weg vom Hals bis zum Schwanz: erst der erhobene Bogen, dann die Spur oder der Kringel.
	func _path(frame: Transform3D, neck: Vector3, backward: Vector3, _delta: float) -> PackedVector3Array:
		var out: PackedVector3Array = []
		var thick := SnakeBody.GIRTH[0].y
		var foot := frame.origin + frame.basis.y * thick
		var share := clampf(get_skeleton().get_bone_pose_position(_coil).distance_to(get_skeleton().get_bone_rest(_coil).origin), 0.0, 1.0) * owner_node.on_ground
		if share > 0.001 and _coiled <= 0.001:
			_coil_yaw = atan2(-frame.basis.z.x, -frame.basis.z.z)
			_side = _roomier_side(foot, _coil_yaw)
		_coiled = share
		var blend := smoothstep(0.0, 1.0, share)

		# Spur samt Welle
		var last := trail.size() - 1
		var spur: PackedVector3Array = [foot]
		var done := trail[last].distance_to(frame.origin)
		var from := frame.origin
		for i in range(last, -1, -1):
			var at := trail[i]
			var way := at - from
			var far := way.length()
			if far > 0.0005:
				done += far if i < last else 0.0
				var aside := Vector3(way.z, 0.0, -way.x).normalized()
				var absolute := gone - (done - trail[last].distance_to(frame.origin))
				var wave := sin(absolute * TAU / owner_node.wave_length) * owner_node.sway * trail_sway[i] * smoothstep(0.05, 0.75, done)
				spur.append(at + Vector3.UP * thick + aside * wave)
			from = at
			if done > _length + 0.2:
				break
		if blend > 0.0:
			_wind(spur, foot, blend)

		# Erhobener Bogen: vom Kopf zurueck, hinunter und flach in die Spur hinein
		var tail_way := spur[mini(3, spur.size() - 1)] - foot
		tail_way = tail_way.normalized() if tail_way.length() > 0.01 else -frame.basis.z
		var drop := maxf(neck.y - foot.y, 0.0)
		var hold := 0.05 + 0.26 * drop + 0.20 * Vector2(neck.x - foot.x, neck.z - foot.z).length()
		var a := neck + backward * (0.08 + 0.30 * drop)
		var b := foot - tail_way * hold
		for i in 9:
			var t := i / 9.0
			out.append(neck.bezier_interpolate(a, b, foot, t))
		out.append_array(spur)
		return out

	## Zieht die Spur zum Kringel zusammen: eine Spirale, die am Hals beginnt und nach aussen laeuft.
	func _wind(spur: PackedVector3Array, foot: Vector3, blend: float) -> void:
		var dir := Vector3(sin(_coil_yaw), 0.0, cos(_coil_yaw))
		var at := foot
		var bend := owner_node.coil_start
		var before := foot
		var limits := owner_node.limits
		for i in range(1, spur.size()):
			var far := spur[i].distance_to(before)
			before = spur[i]
			# Auch lange Stuecke rund legen
			var parts := maxi(ceili(far / 0.05), 1)
			for k in parts:
				var turn := far / parts / bend
				dir = dir.rotated(Vector3.UP, _side * turn)
				bend += owner_node.coil_gap * turn / TAU
				at += dir * far / parts
			var goal := at
			if limits.has_area():
				goal.x = clampf(goal.x, limits.position.x + 0.14, limits.end.x - 0.14)
				goal.z = clampf(goal.z, limits.position.y + 0.14, limits.end.y - 0.14)
			spur[i] = spur[i].lerp(goal, blend)

	func _roomier_side(foot: Vector3, yaw: float) -> float:
		var limits := owner_node.limits
		if not limits.has_area():
			return 1.0
		var left := Vector2(cos(yaw), -sin(yaw))
		var center := limits.get_center() - Vector2(foot.x, foot.z)
		return 1.0 if left.dot(center) > 0.0 else -1.0

	## Legt die Glieder nacheinander auf den Weg; jedes behaelt seine Laenge und knickt nur sanft.
	func _lay(path: PackedVector3Array, neck: Vector3, backward: Vector3, delta: float) -> void:
		var count := _bones.size()
		spots.resize(count + 1)
		spots[0] = neck
		var dir := backward
		var piece := 0
		var start := path[0]
		var into := 0.0
		var limits := owner_node.limits
		for i in range(1, count + 1):
			# Ein halbes Glied vorausschauen
			var want := _step * (i + 0.45)
			while piece < path.size() - 1:
				var long := path[piece].distance_to(path[piece + 1])
				if into + long >= want:
					start = path[piece].lerp(path[piece + 1], (want - into) / maxf(long, 0.0001))
					break
				into += long
				piece += 1
			if piece >= path.size() - 1:
				start = path[-1]
			var to := start - spots[i - 1]
			var along := (path[mini(piece + 1, path.size() - 1)] - path[mini(piece, path.size() - 2)]).normalized()
			var wish := to.normalized() if to.length() > _step * 0.5 else along
			var angle := dir.angle_to(wish)
			if angle > MAX_BEND:
				var axis := dir.cross(wish)
				axis = axis.normalized() if axis.length() > 0.001 else Vector3.UP
				wish = dir.rotated(axis, MAX_BEND)
			dir = wish
			var next := spots[i - 1] + dir * _step
			if limits.has_area():
				var r := _radius[i]
				next.x = clampf(next.x, limits.position.x + r, limits.end.x - r)
				next.z = clampf(next.z, limits.position.y + r, limits.end.y - r)
			next.y = maxf(next.y, _radius[0])
			spots[i] = next
			dir = (next - spots[i - 1]).normalized()
		_climb_over(delta)

	## Kreuzt sie ihren eigenen Koerper, gleitet das vordere Stueck darueber.
	func _climb_over(delta: float) -> void:
		_turn = (_turn + 1) % 3
		var count := spots.size()
		if _turn == 0:
			_lift_goal.fill(0.0)
			for i in range(4, count - 6):
				for k in range(i + 6, count):
					var both := (_radius[i] + _radius[k]) * 0.92
					var dx := spots[i].x - spots[k].x
					var dz := spots[i].z - spots[k].z
					var near := dx * dx + dz * dz
					if near < both * both and absf(spots[i].y - spots[k].y) < both:
						_lift_goal[i] = maxf(_lift_goal[i], sqrt(both * both - near) - (spots[i].y - spots[k].y))
			for round in 2:
				for i in range(1, count - 1):
					_lift_goal[i] = maxf(_lift_goal[i], (_lift_goal[i - 1] + _lift_goal[i + 1]) * 0.42)
		var ease_in := 1.0 - exp(-delta * 7.0)
		for i in count:
			_lift[i] += (_lift_goal[i] - _lift[i]) * ease_in

	func _dress(sk: Skeleton3D, place: Transform3D, delta: float) -> void:
		_breath = fmod(_breath + delta * 0.32, 1.0)
		gulp += delta * 0.55
		var back := _to_root * Transform3D(place.basis.orthonormalized(), place.origin).affine_inverse()
		var up := Vector3.UP
		var from := spots[0]
		_poses.resize(_bones.size())
		for i in _bones.size():
			# Duenne Stuecke liegen tiefer als dicke
			var to := spots[i + 1] + Vector3.UP * (_radius[i + 1] - _radius[0] + _lift[i + 1])
			if i == 0:
				to = spots[1]
			var way := (to - from).normalized()
			up = up.lerp(Vector3.UP, 0.35 * (1.0 - absf(way.y)))
			up = (up - way * up.dot(way)).normalized()
			var turned := Basis(up.cross(-way), up, -way)
			var pose := back * Transform3D(turned * _rel.basis * _rests[i], from)
			var bone := _bones[i]
			var wide := 1.0 + 0.028 * (0.5 - 0.5 * cos(_breath * TAU)) * smoothstep(1.0, 5.0, i) * smoothstep(14.0, 9.0, i)
			wide += 0.20 * exp(-pow((i - gulp * 11.0) / 1.5, 2.0)) * smoothstep(1.35, 0.7, gulp)
			_poses[i] = Transform3D(pose.basis.orthonormalized().scaled_local(Vector3(wide, 1.0, wide)), pose.origin)
			sk.set_bone_pose(bone, _poses[i])
			from = to
