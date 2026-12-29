class_name SwingDoor
extends Node
## Die zweifluegelige Gartentuer. Wer hindurch will, haelt sie auf (hold) und laesst sie danach los (release). Sie hat
## zwei Modelle, eins im Zimmer und eins in der Hauswand draussen; beide bewegen sich gleich.

const OPEN := deg_to_rad(104.0)
const SPEED := 3.6

var angle := 0.0

## Fluegel -> [Angel, Richtung].
var _wings: Dictionary[MeshInstance3D, Array] = {}
var _holders: Array[Object] = []


## outward: 1 = die Fluegel gehen nach hinten auf (-Z des Modells), -1 = nach vorn.
func add(model: Node3D, outward := 1.0) -> void:
	for mesh in PropLook.meshes(model):
		if not mesh.name.begins_with("wing"):
			continue
		var is_left := mesh.name.begins_with("wing_left")
		var box := mesh.get_aabb()
		_wings[mesh] = [Vector3(box.position.x if is_left else box.end.x, 0.0, box.get_center().z), outward * (1.0 if is_left else -1.0)]


func hold(who: Object) -> void:
	if who not in _holders:
		_holders.append(who)


func release(who: Object) -> void:
	_holders.erase(who)


func is_open() -> bool:
	return angle > OPEN * 0.85


func is_shut() -> bool:
	return angle <= 0.01


func _process(delta: float) -> void:
	var goal := 0.0 if _holders.is_empty() else OPEN
	if angle == goal:
		return
	angle = move_toward(angle, goal, delta * SPEED)
	for wing in _wings:
		var hinge: Vector3 = _wings[wing][0]
		var turn := Basis(Vector3.UP, angle * float(_wings[wing][1]))
		wing.transform = Transform3D(turn, hinge - turn * hinge)
