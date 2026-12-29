class_name LeadRope
extends Node3D
## Halfter und Fuehrstrick. Das Halfter sitzt am Kopfknochen, der Strick haengt von dort zur Hand des Kindes durch; laesst
## es los, liegt das Ende vor dem Tier im Gras. Rechnet in den Metern der Welt.

## Der Ring unter dem Kinn, in der Ruhehaltung (blender_src/pony/halter.py).
const RING := Vector3(0, 0.585, 0.445)
const LENGTH := 1.9
const SEGMENTS := 12
const RADIUS := 0.017

## Dort haelt das Kind den Strick, am Boden unter dem Finger; INF = losgelassen.
var hand := Vector3.INF

var _pet: Pet
var _at_head := BoneAttachment3D.new()
var _handle: Node3D
var _pieces: Array[MeshInstance3D] = []
var _end := Vector3.INF


func _init(pet: Pet) -> void:
	name = "LeadRope"
	_pet = pet
	_handle = PropLook.create(preload("res://game/models/items/pony_handle.glb"))
	add_child(_handle)
	var thread := CylinderMesh.new()
	thread.top_radius = RADIUS
	thread.bottom_radius = RADIUS
	thread.height = 1.0
	thread.radial_segments = 7
	thread.rings = 1
	for i in SEGMENTS:
		var look := StandardMaterial3D.new()
		look.albedo_color = Color("c95f4e") if i % 2 == 0 else Color("fbf3e6")
		var piece := MeshInstance3D.new()
		piece.mesh = thread
		piece.material_override = look
		add_child(piece)
		_pieces.append(piece)


func _ready() -> void:
	var skeleton := _pet.skeleton
	var bone := skeleton.find_bone("head")
	_at_head.name = "Halter"
	skeleton.add_child(_at_head)
	_at_head.bone_idx = bone
	var halter := PropLook.create(preload("res://game/models/items/pony_halter.glb"))
	halter.transform = skeleton.get_bone_global_rest(bone).affine_inverse()
	_at_head.add_child(halter)
	# Erst nach dem Kopf rechnen, sonst haengt der Strick einen Schritt hinterher
	process_priority = 10


func _exit_tree() -> void:
	_at_head.queue_free()


func ring() -> Vector3:
	return (_at_head.get_child(0) as Node3D).global_transform * RING


func _process(delta: float) -> void:
	var from := ring()
	var ahead := _pet.model.global_basis.z
	var goal := from + ahead * 0.42 + _pet.model.global_basis.x * 0.3
	goal.y = Garden.height_at(Vector2(goal.x, goal.z)) + 0.09
	if hand != Vector3.INF:
		var toward := Vector3(hand.x - from.x, 0.0, hand.z - from.z)
		goal = from + toward.limit_length(LENGTH * 0.92)
		goal.y = Garden.height_at(Vector2(goal.x, goal.z)) + 0.72
	_end = goal if _end == Vector3.INF else _end.lerp(goal, 1.0 - exp(-9.0 * delta))
	_handle.global_position = _end
	_handle.global_rotation = Vector3(0.0, atan2(_end.x - from.x, _end.z - from.z), 0.0)
	var slack := sqrt(maxf(LENGTH * LENGTH - from.distance_squared_to(_end), 0.0)) * 0.45
	var before := from
	for i in SEGMENTS:
		var share := float(i + 1) / SEGMENTS
		var next := from.lerp(_end + Vector3.UP * 0.09, share) + Vector3.DOWN * slack * 4.0 * share * (1.0 - share)
		next.y = maxf(next.y, Garden.height_at(Vector2(next.x, next.z)) + RADIUS + 0.03)
		var way := next - before
		var up := way.normalized() if way.length() > 0.0001 else Vector3.UP
		_pieces[i].global_transform = Transform3D(Basis(Quaternion(Vector3.UP, up)).scaled_local(Vector3(1, maxf(way.length(), 0.001) * 1.06, 1)), (before + next) / 2.0)
		before = next
