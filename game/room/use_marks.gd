class_name UseMarks
extends Node3D
## Zeigt beim Einrichten, von welcher Seite etwas benutzt wird: ein Pfeil zum Moebel hin und die Pfote davor. Rot
## heisst, dass dort eine Wand oder ein Moebel im Weg ist.

const FREE := Color("2f9c82")
const BLOCKED := Color("e4574a")

static var _arrow: ArrayMesh
static var _paw: ArrayMesh

var _marks: Array[Node3D] = []


## selected darf gerade gezogen werden: at und yaw sind dann seine neue Stelle.
func show_for(furnishing: Furnishing, selected: Furnishing.Placed, at := Vector2.ZERO, yaw := 0.0) -> void:
	var used := 0
	for piece in furnishing.placed:
		var chosen := piece == selected
		for side: Dictionary in furnishing.use_sides(piece.data, at, yaw, piece) if chosen else furnishing.use_sides(piece.data, piece.spot, piece.yaw, piece):
			if used == _marks.size():
				_marks.append(_make())
			var mark := _marks[used]
			used += 1
			mark.visible = true
			mark.position = Vector3(side.spot.x, furnishing.height_of(piece.data) + 0.07, side.spot.y)
			mark.rotation.y = side.yaw + PI
			mark.scale = Vector3.ONE * (1.25 if chosen else 1.0)
			mark.get_node(^"Paw").visible = not piece.data is HousingData and piece.data.role != &"cage"
			var color := Color(FREE if side.free else BLOCKED, 0.95 if chosen or not side.free else 0.85)
			for part: MeshInstance3D in mark.find_children("*", "MeshInstance3D", true, false):
				var look := part.material_override as StandardMaterial3D
				look.albedo_color = Color(1, 1, 1, color.a * 0.9) if part.name == "Rim" else color
				# Das Gewaehlte sieht man auch, wenn es hinter dem Moebel liegt
				look.no_depth_test = chosen
	for i in range(used, _marks.size()):
		_marks[i].visible = false


func clear() -> void:
	for mark in _marks:
		mark.visible = false


## Sichtbare Zeichen, zum Pruefen.
func shown() -> Array[Node3D]:
	return _marks.filter(func(mark: Node3D) -> bool: return mark.visible)


func _make() -> Node3D:
	if _arrow == null:
		_arrow = _flat([PackedVector2Array([Vector2(0, -0.30), Vector2(0.21, -0.06), Vector2(0.085, -0.06), Vector2(0.085, 0.12), Vector2(-0.085, 0.12), Vector2(-0.085, -0.06), Vector2(-0.21, -0.06)])])
		_paw = _flat([_oval(Vector2(0, 0.33), Vector2(0.105, 0.082)), _oval(Vector2(-0.125, 0.235), Vector2(0.036, 0.048)), _oval(Vector2(-0.045, 0.19), Vector2(0.038, 0.052)),
				_oval(Vector2(0.045, 0.19), Vector2(0.038, 0.052)), _oval(Vector2(0.125, 0.235), Vector2(0.036, 0.048))])
	var mark := Node3D.new()
	add_child(mark)
	var rim := _part("Rim", _arrow, mark, 5)
	rim.scale = Vector3(1.22, 1, 1.18)
	rim.position = Vector3(0, -0.004, 0.012)
	_part("Arrow", _arrow, mark, 6)
	_part("Paw", _paw, mark, 6)
	return mark


func _part(called: String, mesh: Mesh, to: Node3D, priority: int) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = called
	part.mesh = mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.render_priority = priority
	part.material_override = look
	to.add_child(part)
	return part


static func _oval(center: Vector2, half: Vector2) -> PackedVector2Array:
	var out: PackedVector2Array = []
	for i in 16:
		out.append(center + Vector2.from_angle(TAU * i / 16.0) * half)
	return out


## Flache Figur in der Ebene (x, z) aus einfachen Umrissen.
static func _flat(shapes: Array[PackedVector2Array]) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for shape in shapes:
		for i in Geometry2D.triangulate_polygon(shape):
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(shape[i].x, 0, shape[i].y))
	return tool.commit()
