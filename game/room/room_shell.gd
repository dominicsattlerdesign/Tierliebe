class_name RoomShell
extends Node3D
## Boden, Waende und was daran haengt. Eine Wand verschwindet samt Bildern, sobald die Kamera hinter ihr steht;
## so bleibt der Blick ins Zimmer frei.

const HEIGHT := 3.7
const PANEL := 1.05
const PLANK := 0.34

@export var size := Vector2(8.8, 7.0)
@export var window_center := Vector2(-1.5, 2.2)
@export var window_size := Vector2(2.3, 1.75)
@export var wall_color := Color("f3dcc0")
@export var stripe_color := Color("efd4b4")
@export var panel_color := Color("fbf3e6")
@export var wood_colors: Array[Color] = [Color("d6a472"), Color("cf9a66"), Color("dcae7e"), Color("c8925f")]

## Wand -> Richtung nach innen.
var _walls: Dictionary[Node3D, Vector3] = {}


func _ready() -> void:
	_floor()
	# Rueckwand mit Fenster, links, rechts, vorn; jede in eigenen Koordinaten: X nach rechts, Z in den Raum
	var back := _wall("Back", Vector3(0, 0, -size.y / 2), 0.0, size.x, true)
	var left := _wall("Left", Vector3(-size.x / 2, 0, 0), 90.0, size.y)
	_wall("Right", Vector3(size.x / 2, 0, 0), -90.0, size.y)
	_wall("Front", Vector3(0, 0, size.y / 2), 180.0, size.x)
	_hang(back, "window", window_center)
	_hang(back, "picture_heart", Vector2(3.55, 2.2))
	_hang(left, "picture", Vector2(-0.3, 2.25))
	_hang(left, "picture_heart", Vector2(-2.1, 2.1))
	_outside(back)


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	for wall in _walls:
		wall.visible = (camera.global_position - wall.global_position).dot(_walls[wall]) > 0.05


func _hang(wall: Node3D, model: String, at: Vector2) -> void:
	var node := PropLook.create(load("res://game/models/furniture/%s.glb" % model))
	node.position = Vector3(at.x, at.y, 0.0)
	wall.add_child(node)


func _wall(wall_name: String, at: Vector3, degrees: float, width: float, with_window := false) -> Node3D:
	var wall := Node3D.new()
	wall.name = wall_name
	wall.position = at
	wall.rotation_degrees.y = degrees
	add_child(wall)
	_walls[wall] = wall.basis.z
	var plain := _Builder.new()
	var left := -width / 2
	# Tapete mit breiten, zarten Streifen
	var stripes := roundi(width / 0.44)
	for i in stripes:
		var x0 := left + width * i / stripes
		var x1 := left + width * (i + 1) / stripes
		var color := wall_color if i % 2 == 0 else stripe_color
		if with_window:
			_around_window(plain, x0, x1, color)
		else:
			plain.quad(x0, x1, PANEL, HEIGHT, 0.0, color)
	# Holztaefelung unten: helle Bretter mit Fuge, dazu Leisten
	var boards := roundi(width / 0.3)
	for i in boards:
		plain.board(left + width * i / boards, left + width * (i + 1) / boards, 0.0, PANEL, 0.012, panel_color)
	plain.bar(left, left + width, 0.0, 0.17, 0.045, panel_color)
	plain.bar(left, left + width, PANEL - 0.03, PANEL + 0.05, 0.05, panel_color)
	plain.bar(left, left + width, HEIGHT - 0.12, HEIGHT, 0.06, panel_color)
	var mesh := plain.build(PropLook.material(&"plain"))
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wall.add_child(mesh)
	return wall


func _around_window(plain: _Builder, x0: float, x1: float, color: Color) -> void:
	var a := window_center.x - window_size.x / 2
	var b := window_center.x + window_size.x / 2
	var low := window_center.y - window_size.y / 2
	var high := window_center.y + window_size.y / 2
	for part: Vector2 in [Vector2(x0, minf(x1, a)), Vector2(maxf(x0, b), x1)]:
		if part.y > part.x:
			plain.quad(part.x, part.y, PANEL, HEIGHT, 0.0, color)
	var m0 := maxf(x0, a)
	var m1 := minf(x1, b)
	if m1 > m0:
		plain.quad(m0, m1, PANEL, low, 0.0, color)
		plain.quad(m0, m1, high, HEIGHT, 0.0, color)


## Ein kleines Winterbild hinter dem Fenster.
func _outside(wall: Node3D) -> void:
	var view := _Builder.new()
	var x := window_center.x
	view.gradient(x - 6.0, x + 6.0, 0.6, 6.5, -4.0, Color("fbeedd"), Color("8fc6ea"))
	for hill: Array in [[-2.6, 1.0, 3.0, -3.8, "cfe3f0"], [2.3, 0.7, 3.4, -3.7, "dcebf5"], [-0.6, -1.5, 3.9, -3.5, "f4f9fd"]]:
		view.disc(Vector2(x + hill[0], hill[1] - 1.6), hill[2], hill[3], Color(hill[4] as String))
	for tree: Vector2 in [Vector2(-1.5, 1.75), Vector2(-1.05, 1.95), Vector2(1.3, 1.62)]:
		for k in 3:
			view.triangle(Vector2(x + tree.x, tree.y + 0.25 + k * 0.2), 0.27 - k * 0.055, 0.36, -3.3 + k * 0.01, Color("6fa99a").lightened(0.12 * k))
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	var mesh := view.build(material, false)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wall.add_child(mesh)


func _floor() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var floor_builder := _Builder.new()
	var rows := roundi(size.y / PLANK)
	for row in rows:
		var z0 := -size.y / 2 + size.y * row / rows
		var x := -size.x / 2 - random.randf_range(0.2, 1.8)
		while x < size.x / 2:
			var next := x + random.randf_range(1.5, 2.6)
			floor_builder.plank(maxf(x, -size.x / 2), minf(next, size.x / 2), z0, z0 + size.y / rows,
					wood_colors[random.randi() % wood_colors.size()], random.randf())
			x = next
	var mesh := floor_builder.build(PropLook.material(&"wood"))
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)


## Sammelt Flaechen mit Eckpunktfarben zu einem Mesh.
class _Builder:
	var _tool := SurfaceTool.new()

	func _init() -> void:
		_tool.begin(Mesh.PRIMITIVE_TRIANGLES)

	func build(material: Material, linear := true) -> MeshInstance3D:
		_linear = linear
		_flush()
		_tool.generate_tangents()
		var mesh := MeshInstance3D.new()
		mesh.mesh = _tool.commit()
		mesh.material_override = material
		return mesh

	var _linear := true
	var _faces: Array = []

	func _flush() -> void:
		for face: Array in _faces:
			var points: Array = face[0]
			for i in range(1, points.size() - 1):
				for k: int in [0, i + 1, i]:
					var color: Color = face[1][k] if face[1] is Array else face[1]
					_tool.set_color(color.srgb_to_linear() if _linear else color)
					_tool.set_normal(face[2][k] if face[2] is Array else face[2])
					_tool.set_uv(face[3][k] if face.size() > 3 else Vector2(points[k].x, points[k].y))
					_tool.add_vertex(points[k])

	## Punkte gegen den Uhrzeigersinn, von vorn gesehen.
	func add(points: Array, color: Variant, normal: Variant, uvs: Array = []) -> void:
		_faces.append([points, color, normal, uvs] if not uvs.is_empty() else [points, color, normal])

	func quad(x0: float, x1: float, y0: float, y1: float, z: float, color: Color) -> void:
		add([Vector3(x0, y0, z), Vector3(x1, y0, z), Vector3(x1, y1, z), Vector3(x0, y1, z)], color, Vector3.BACK)

	func gradient(x0: float, x1: float, y0: float, y1: float, z: float, low: Color, high: Color) -> void:
		add([Vector3(x0, y0, z), Vector3(x1, y0, z), Vector3(x1, y1, z), Vector3(x0, y1, z)], [low, low, high, high], Vector3.BACK)

	func disc(center: Vector2, radius: float, z: float, color: Color) -> void:
		var points := []
		for i in 40:
			points.append(Vector3(center.x + cos(TAU * i / 40) * radius, maxf(center.y + sin(TAU * i / 40) * radius, 0.6), z))
		add(points, color, Vector3.BACK)

	func triangle(base: Vector2, half: float, height: float, z: float, color: Color) -> void:
		add([Vector3(base.x - half, base.y, z), Vector3(base.x + half, base.y, z), Vector3(base.x, base.y + height, z)], color, Vector3.BACK)

	## Vorstehende Leiste mit Oberkante.
	func bar(x0: float, x1: float, y0: float, y1: float, depth: float, color: Color) -> void:
		var r := minf(0.018, (y1 - y0) * 0.4)
		quad(x0, x1, y0, y1 - r, depth, color)
		add([Vector3(x0, y1 - r, depth), Vector3(x1, y1 - r, depth), Vector3(x1, y1, depth - r), Vector3(x0, y1, depth - r)], color,
				[Vector3.BACK, Vector3.BACK, Vector3.UP, Vector3.UP])
		add([Vector3(x0, y1, depth - r), Vector3(x1, y1, depth - r), Vector3(x1, y1, 0), Vector3(x0, y1, 0)], color, Vector3.UP)
		add([Vector3(x0, y0, 0), Vector3(x1, y0, 0), Vector3(x1, y0, depth), Vector3(x0, y0, depth)], color, Vector3.DOWN)

	## Senkrechtes Brett, dessen Kanten rund in die Fuge laufen.
	func board(x0: float, x1: float, y0: float, y1: float, z: float, color: Color) -> void:
		var r := 0.022
		quad(x0 + r, x1 - r, y0, y1, z, color)
		var gap := color.darkened(0.16)
		add([Vector3(x0, y0, 0), Vector3(x0 + r, y0, z), Vector3(x0 + r, y1, z), Vector3(x0, y1, 0)], [gap, color, color, gap],
				[Vector3(-0.7, 0, 0.7), Vector3.BACK, Vector3.BACK, Vector3(-0.7, 0, 0.7)])
		add([Vector3(x1 - r, y0, z), Vector3(x1, y0, 0), Vector3(x1, y1, 0), Vector3(x1 - r, y1, z)], [color, gap, gap, color],
				[Vector3.BACK, Vector3(0.7, 0, 0.7), Vector3(0.7, 0, 0.7), Vector3.BACK])

	## Bodendiele mit weich gerundeten Kanten.
	func plank(x0: float, x1: float, z0: float, z1: float, color: Color, shift: float) -> void:
		var r := 0.016
		var gap := color.darkened(0.42)
		var outer := [Vector3(x0, 0, z1), Vector3(x1, 0, z1), Vector3(x1, 0, z0), Vector3(x0, 0, z0)]
		var inner := [Vector3(x0 + r, 0, z1 - r), Vector3(x1 - r, 0, z1 - r), Vector3(x1 - r, 0, z0 + r), Vector3(x0 + r, 0, z0 + r)]
		var uv := func(p: Vector3) -> Vector2: return Vector2(p.x + shift * 3.0, p.z + shift * 7.0)
		add(inner, color, Vector3.UP, inner.map(uv))
		var tilt := [Vector3(0, 0.8, 0.6), Vector3(0.6, 0.8, 0), Vector3(0, 0.8, -0.6), Vector3(-0.6, 0.8, 0)]
		for i in 4:
			var k := (i + 1) % 4
			var ring := [outer[i], outer[k], inner[k], inner[i]]
			add(ring, [gap, gap, color, color], [tilt[i], tilt[i], Vector3.UP, Vector3.UP], ring.map(uv))
