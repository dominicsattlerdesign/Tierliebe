class_name Butterflies
extends Node3D
## Ein paar Schmetterlinge, die von Blume zu Blume flattern. Kommt ein Tier zu nah, fliegen sie weiter.

const COLORS: Array[Color] = [Color("f7b04a"), Color("f28fb0"), Color("8fb6f0"), Color("fff3c4"), Color("c79be8")]
const SPEED := 0.9
const SHY := 0.75


class Flier:
	var node: Node3D
	var wings: Array[Node3D] = []
	var to := Vector3.ZERO
	## So lange sitzt es noch auf der Blume.
	var sits := 0.0
	var phase := 0.0


var fliers: Array[Flier] = []
## Tiere, vor denen sie Abstand halten: liefert ihre Orte in der Welt.
var pets: Callable = func() -> Array[Vector3]: return [] as Array[Vector3]

var _clock := 0.0


func _ready() -> void:
	var model: PackedScene = load("res://game/models/garden/butterfly.glb")
	for i in COLORS.size():
		var flier := Flier.new()
		flier.node = Node3D.new()
		flier.phase = i * 1.7
		for side: float in [1.0, -1.0]:
			var hinge := Node3D.new()
			var wing := model.instantiate() as Node3D
			wing.scale.x = side
			var look := StandardMaterial3D.new()
			look.albedo_color = COLORS[i] * Color(0.92, 0.92, 0.92)
			look.vertex_color_use_as_albedo = true
			look.cull_mode = BaseMaterial3D.CULL_DISABLED
			look.roughness = 0.9
			for mesh in PropLook.meshes(wing):
				mesh.material_override = look
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			hinge.add_child(wing)
			flier.node.add_child(hinge)
			flier.wings.append(hinge)
		add_child(flier.node)
		flier.node.position = _somewhere()
		_leave(flier)
		fliers.append(flier)


func _somewhere() -> Vector3:
	if randf() < 0.6:
		var flower: Vector2 = GardenLayout.FLOWERS.pick_random()[1]
		return Vector3(flower.x + randf_range(-0.6, 0.6), 0.86, flower.y - 0.15)
	var half := GardenLayout.SIZE * 0.36
	return Vector3(randf_range(-half.x, half.x), randf_range(0.5, 1.2), randf_range(-half.y, half.y))


func _leave(flier: Flier) -> void:
	flier.to = _somewhere()
	flier.sits = 0.0


## Der naechste bei einem Ort in der Welt.
func nearest(to: Vector3) -> Flier:
	var best := fliers[0]
	for flier in fliers:
		if flier.node.global_position.distance_to(to) < best.node.global_position.distance_to(to):
			best = flier
	return best


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_clock += delta
	var near: Array[Vector3] = pets.call()
	for flier in fliers:
		var at := flier.node.global_position
		if near.any(func(pet: Vector3) -> bool: return Vector2(pet.x - at.x, pet.z - at.z).length() < SHY and at.y - pet.y < 1.1):
			if flier.sits > 0.0 or flier.node.position.distance_to(flier.to) < 1.0:
				_leave(flier)
			flier.node.position.y += delta * 1.1
		if flier.sits > 0.0:
			flier.sits -= delta
			_flap(flier, 0.35 + 0.3 * sin(_clock * 2.2 + flier.phase))
			if flier.sits <= 0.0:
				_leave(flier)
			continue
		var way := flier.to - flier.node.position
		if way.length() < 0.12:
			flier.sits = randf_range(3.0, 8.0) if flier.to.y < 0.9 else 0.01
			continue
		var side := way.cross(Vector3.UP).normalized() * sin(_clock * 1.9 + flier.phase * 3.0) * 0.7
		var step := (way.normalized() + side + Vector3.UP * sin(_clock * 3.1 + flier.phase) * 0.55) * SPEED * minf(1.0, way.length() + 0.25)
		flier.node.position += step * delta
		flier.node.position.y = clampf(flier.node.position.y, 0.35, 1.9)
		flier.node.rotation.y = lerp_angle(flier.node.rotation.y, atan2(step.x, step.z), 1.0 - exp(-5.0 * delta))
		_flap(flier, 0.45 + 0.75 * sin(_clock * 17.0 + flier.phase))


func _flap(flier: Flier, lift: float) -> void:
	flier.wings[0].rotation.z = lift
	flier.wings[1].rotation.z = -lift
