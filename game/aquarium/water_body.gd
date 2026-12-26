class_name WaterBody
extends Node3D
## Das Wasser im Becken: Tiefe an den Rueckwaenden, ein Hauch Farbe davor, bewegte Oberflaeche und Lichtstrahlen.

var size := Vector2.ONE
var depth := 2.7

var _front := MeshInstance3D.new()
var _back := MeshInstance3D.new()
var _top := MeshInstance3D.new()
var _rays := Node3D.new()
var _shell := ShaderMaterial.new()
var _wall := ShaderMaterial.new()
var _surface := ShaderMaterial.new()
var _beam := ShaderMaterial.new()
## Zwei Ringe auf dem Wasser: Ort und Alter.
var _rings := [Vector3(0, 0, 99), Vector3(0, 0, 99)]
var _next_ring := 0
## 0 = voll, 1 = beim Wasserwechsel halb leer.
var _drained := 0.0


func _init() -> void:
	var net := preload("res://game/aquarium/caustics.png")
	for entry: Array in [[_front, _shell, "water", 2], [_back, _wall, "water", -4], [_top, _surface, "surface", 3]]:
		var look: ShaderMaterial = entry[1]
		look.shader = load("res://game/aquarium/%s.gdshader" % entry[2])
		look.render_priority = entry[3]
		look.set_shader_parameter(&"caustics", net)
		add_child(entry[0])
		(entry[0] as MeshInstance3D).material_override = look
		(entry[0] as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wall.set_shader_parameter(&"back", 1.0)
	_beam.shader = preload("res://game/aquarium/rays.gdshader")
	_beam.render_priority = 1
	add_child(_rays)


func fill(new_size: Vector2, new_depth: float, below: float) -> void:
	size = new_size
	depth = new_depth
	var tall := depth + below
	var box := BoxMesh.new()
	box.size = Vector3(size.x - 0.02, tall, size.y - 0.02)
	_front.mesh = _sides(box.size, false)
	_back.mesh = _sides(box.size, true)
	for wall: MeshInstance3D in [_front, _back]:
		wall.position.y = -below
	for look: ShaderMaterial in [_shell, _wall]:
		look.set_shader_parameter(&"tall", tall)
	var plane := PlaneMesh.new()
	plane.size = size - Vector2.ONE * 0.02
	plane.subdivide_width = roundi(size.x * 5)
	plane.subdivide_depth = roundi(size.y * 5)
	_top.mesh = plane
	_top.position.y = depth
	for child in _rays.get_children():
		child.queue_free()
	for i in 3:
		var beam := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(size.x * 0.75, depth)
		quad.material = _beam
		beam.mesh = quad
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.position = Vector3((i - 1) * size.x * 0.1, depth / 2.0, (i - 1) * size.y * 0.28)
		beam.rotation = Vector3(0, (i - 1) * 0.3, 0.12)
		_rays.add_child(beam)


## Vier Waende ohne Deckel und Boden, nach aussen oder nach innen gewandt.
func _sides(box: Vector3, inward: bool) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := box / 2.0
	for turn in 4:
		var wide := half.x if turn % 2 == 0 else half.z
		var far := half.z if turn % 2 == 0 else half.x
		var spin := Basis(Vector3.UP, turn * PI / 2)
		var corners := [Vector3(-wide, 0, far), Vector3(wide, 0, far), Vector3(wide, box.y, far), Vector3(-wide, box.y, far)]
		for i: int in [0, 1, 2, 0, 2, 3] if inward else [0, 2, 1, 0, 3, 2]:
			tool.set_normal(spin * (Vector3.FORWARD if inward else Vector3.BACK))
			tool.set_uv(Vector2(1.0 if i in [1, 2] else 0.0, 1.0 if i > 1 else 0.0))
			tool.add_vertex(spin * corners[i])
	return tool.commit()


## Ring auf dem Wasser, wo etwas hineinfaellt.
func ripple(at: Vector2) -> void:
	_rings[_next_ring] = Vector3(at.x, at.y, 0.0)
	_next_ring = 1 - _next_ring


## Wasserwechsel: Der Spiegel sinkt und steigt wieder.
func change() -> void:
	var tween := create_tween()
	tween.tween_method(_drain, 0.0, 1.0, 1.4).set_trans(Tween.TRANS_SINE)
	tween.tween_method(_drain, 1.0, 0.0, 2.2).set_trans(Tween.TRANS_SINE)


func _drain(share: float) -> void:
	_drained = share
	_top.position.y = level()
	for wall: MeshInstance3D in [_front, _back]:
		wall.scale.y = 1.0 - 0.13 * share


func level() -> float:
	return depth * (1.0 - 0.13 * _drained)


func show_quality(murk: float, algae: float) -> void:
	_shell.set_shader_parameter(&"murk", murk)
	_shell.set_shader_parameter(&"algae", algae)
	_wall.set_shader_parameter(&"murk", murk)


func show_light(mode: Dictionary) -> void:
	for look: ShaderMaterial in [_shell, _wall]:
		look.set_shader_parameter(&"tint", mode.tint)
		look.set_shader_parameter(&"deep", mode.deep)
	_shell.set_shader_parameter(&"strength", mode.veil)
	_wall.set_shader_parameter(&"strength", mode.wall)
	_surface.set_shader_parameter(&"tint", mode.tint)
	_surface.set_shader_parameter(&"light", mode.light)
	_beam.set_shader_parameter(&"light", mode.light)
	_beam.set_shader_parameter(&"strength", mode.rays)


func _process(delta: float) -> void:
	for i in 2:
		_rings[i].z += delta
		_surface.set_shader_parameter([&"ring_a", &"ring_b"][i], _rings[i])
	# Von oben liegt die Oberflaeche vor dem Fisch, von unten hinter ihm
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		_surface.render_priority = 3 if to_local(camera.global_position).y > depth else -3
