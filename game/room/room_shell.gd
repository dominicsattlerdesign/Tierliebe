class_name RoomShell
extends Node3D
## Boden, Waende und was daran haengt. Eine Wand verschwindet samt Bildern, sobald die Kamera hinter ihr steht;
## so bleibt der Blick ins Zimmer frei.

const HEIGHT := 4.0

## Fenster und Tueren je Wand: [Modell, Mitte, Groesse der Oeffnung], in den Koordinaten der Wand.
const OPENINGS: Dictionary[StringName, Array] = {
	&"Back": [["window", Vector2(-3.0, 2.2), Vector2(2.3, 1.75)], ["garden_door", Vector2(2.75, 1.3), Vector2(1.9, 2.6)]],
	&"Right": [["window", Vector2(3.0, 2.2), Vector2(2.3, 1.75)]],
}
## Was sonst an den Waenden haengt: [Modell, Mitte].
const PICTURES: Dictionary[StringName, Array] = {
	&"Back": [["wall_clock", Vector2(-6.1, 2.65)], ["picture_heart", Vector2(5.1, 2.95)], ["picture", Vector2(6.15, 2.95)]],
	&"Left": [["picture", Vector2(0.75, 2.35)], ["picture_heart", Vector2(-0.45, 2.3)], ["picture_heart", Vector2(-3.4, 2.35)]],
	&"Right": [["picture", Vector2(-1.75, 2.25)], ["picture_heart", Vector2(-0.55, 2.25)]],
}

@export var size := Vector2(15.0, 11.0)
## Bis etwas anderes ausgesucht ist.
@export var wallpaper: SurfaceData = preload("res://game/data/items/wall_stripes.tres")
@export var flooring: SurfaceData = preload("res://game/data/items/floor_oak.tres")

## Wand -> Richtung nach innen.
var _walls: Dictionary[Node3D, Vector3] = {}
var _wall_widths: Dictionary[Node3D, float] = {}
var _papers: Array[MeshInstance3D] = []
var _floor: MeshInstance3D
## Was an den Waenden schon haengt, fuer Furnishing.on_walls.
var taken: Array = []


func _ready() -> void:
	# Rueckwand mit Fenster, links, rechts, vorn; jede in eigenen Koordinaten: X nach rechts, Z in den Raum
	_wall("Back", Vector3(0, 0, -size.y / 2), 0.0, size.x)
	_wall("Left", Vector3(-size.x / 2, 0, 0), 90.0, size.y)
	_wall("Right", Vector3(size.x / 2, 0, 0), -90.0, size.y)
	_wall("Front", Vector3(0, 0, size.y / 2), 180.0, size.x)
	for wall in _walls:
		for entry: Array in OPENINGS.get(wall.name, []) + PICTURES.get(wall.name, []):
			_hang(wall, entry[0], entry[1])
		if OPENINGS.has(wall.name):
			_outside(wall, _wall_widths[wall])
	_paper_walls()
	_lay_floor()


## Tapete oder Boden wechseln; null aendert nichts.
func use(surface: SurfaceData) -> void:
	if surface == null:
		return
	if surface.slot == &"wallpaper" and surface != wallpaper:
		wallpaper = surface
		_paper_walls()
	elif surface.slot == &"floor" and surface != flooring:
		flooring = surface
		_lay_floor()


func _paper_walls() -> void:
	for paper in _papers:
		paper.queue_free()
	_papers.clear()
	for wall in _walls:
		var holes: Array[Rect2] = []
		for entry: Array in OPENINGS.get(wall.name, []):
			holes.append(Rect2(entry[1] - entry[2] / 2.0, entry[2]))
		var paper := SurfaceMaker.wall(wallpaper, _wall_widths[wall], HEIGHT, holes)
		wall.add_child(paper)
		_papers.append(paper)


func _lay_floor() -> void:
	if _floor != null:
		_floor.queue_free()
	_floor = SurfaceMaker.floor_mesh(flooring, size)
	add_child(_floor)


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var at := to_local(camera.global_position)
	var outside := absf(at.x) > size.x / 2.0 or absf(at.z) > size.y / 2.0
	for wall in _walls:
		# Von draussen gesehen waere eine Wand kurz davor nur ein schmaler Streifen quer durchs Bild
		wall.visible = (at - wall.position).dot(_walls[wall]) > (2.5 if outside else 0.05)


func _hang(wall: Node3D, model: String, at: Vector2) -> void:
	var node := PropLook.create(load("res://game/models/furniture/%s.glb" % model))
	node.position = Vector3(at.x, at.y, 0.0)
	if wall.name == &"Right":
		# Von dort kommt das Hauptlicht; die Vorhaenge wuerden quer durchs Zimmer Schatten werfen
		for mesh in PropLook.meshes(node):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wall.add_child(node)
	var box := PropLook.bounds(node)
	var middle := wall.transform * Vector3(at.x + box.get_center().x, 0.0, 0.2)
	taken.append([Vector2(middle.x, middle.z), Vector2(box.size.x + 0.06, 0.4), wall.rotation.y, at.y + box.position.y, at.y + box.end.y])


func _wall(wall_name: String, at: Vector3, degrees: float, width: float) -> Node3D:
	var wall := Node3D.new()
	wall.name = wall_name
	wall.position = at
	wall.rotation_degrees.y = degrees
	add_child(wall)
	_walls[wall] = wall.basis.z
	_wall_widths[wall] = width
	return wall


## Eine kleine Winterlandschaft vor den Fenstern dieser Wand. Sie steht dicht dahinter und endet knapp ueber den
## Fenstern, damit man sie von oben nicht ueber die Wand hinweg sieht.
func _outside(wall: Node3D, width: float) -> void:
	const TOP := 3.35
	var view := MeshSketch.new()
	var half := width / 2.0 - 0.05
	view.gradient(-half, half, -0.3, TOP, -0.62, Color("fbeedd"), Color("8fc6ea"))
	var x := -half + 1.0
	var k := 0
	while x < half:
		view.hill(Vector2(x, 1.25 + 0.2 * (k % 2)), 1.7 + 0.25 * (k % 3), -0.6 + 0.01 * (k % 2), -0.3, Vector2(-half, half), Color("cfe3f0") if k % 2 else Color("dcebf5"))
		x += 1.9
		k += 1
	view.quad(-half, half, -0.3, 1.0, -0.57, Color("f4f9fd"))
	x = -half + 0.4
	k = 0
	while x < half - 0.3:
		var foot := 0.8 + 0.18 * sin(k * 2.1)
		var tall := 0.8 + 0.25 * sin(k * 1.3)
		for ring in 3:
			view.triangle(Vector2(x, foot + (0.1 + ring * 0.2) * tall), (0.27 - ring * 0.055) * tall, 0.36 * tall, -0.55 + ring * 0.01, Color("6fa99a").lightened(0.12 * ring))
		x += 0.6 + 0.7 * absf(sin(k * 1.7))
		k += 1
	# Die Wand hat eine Dicke: Enden und Oberkante verdecken die Landschaft von aussen und oben
	const BACK := -0.66
	for side: float in [-width / 2.0, width / 2.0]:
		view.add([Vector3(side, 0, 0), Vector3(side, 0, BACK), Vector3(side, HEIGHT, BACK), Vector3(side, HEIGHT, 0)], Color("e2d3bd"), Vector3.RIGHT)
	view.add([Vector3(-width / 2.0, HEIGHT, 0), Vector3(width / 2.0, HEIGHT, 0), Vector3(width / 2.0, HEIGHT, BACK), Vector3(-width / 2.0, HEIGHT, BACK)], Color("efe3d0"), Vector3.UP)
	var material := StandardMaterial3D.new()
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	var mesh := view.build(material, false)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wall.add_child(mesh)
