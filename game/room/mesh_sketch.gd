class_name MeshSketch
## Sammelt Flaechen mit Eckpunktfarben zu einem Mesh.

var _tool := SurfaceTool.new()
var _linear := true
var _faces: Array = []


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


## Kuppe, unten bei floor_y und seitlich bei limit abgeschnitten.
func hill(center: Vector2, radius: float, z: float, floor_y: float, limit: Vector2, color: Color) -> void:
	var points := []
	for i in 40:
		points.append(Vector3(clampf(center.x + cos(TAU * i / 40) * radius, limit.x, limit.y), maxf(center.y - radius * 0.55 + sin(TAU * i / 40) * radius, floor_y), z))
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
func plank(x0: float, x1: float, z0: float, z1: float, color: Color, shift: float, across := false) -> void:
	var r := 0.016
	var gap := color.darkened(0.42)
	var outer := [Vector3(x0, 0, z1), Vector3(x1, 0, z1), Vector3(x1, 0, z0), Vector3(x0, 0, z0)]
	var inner := [Vector3(x0 + r, 0, z1 - r), Vector3(x1 - r, 0, z1 - r), Vector3(x1 - r, 0, z0 + r), Vector3(x0 + r, 0, z0 + r)]
	var uv := func(p: Vector3) -> Vector2: return Vector2(p.z + shift * 3.0, p.x + shift * 7.0) if across else Vector2(p.x + shift * 3.0, p.z + shift * 7.0)
	add(inner, color, Vector3.UP, inner.map(uv))
	var tilt := [Vector3(0, 0.8, 0.6), Vector3(0.6, 0.8, 0), Vector3(0, 0.8, -0.6), Vector3(-0.6, 0.8, 0)]
	for i in 4:
		var k := (i + 1) % 4
		var ring := [outer[i], outer[k], inner[k], inner[i]]
		add(ring, [gap, gap, color, color], [tilt[i], tilt[i], Vector3.UP, Vector3.UP], ring.map(uv))


## Flaches Muster aus einem Umriss um die Mitte (gegen den Uhrzeigersinn).
func shape(center: Vector2, outline: PackedVector2Array, scale: float, turn: float, z: float, color: Color) -> void:
	var points := [Vector3(center.x, center.y, z)]
	for i in outline.size() + 1:
		var p := center + outline[i % outline.size()].rotated(turn) * scale
		points.append(Vector3(p.x, p.y, z))
	add(points, color, Vector3.BACK)
