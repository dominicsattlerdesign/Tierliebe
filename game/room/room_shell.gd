class_name RoomShell
extends Node3D
## Boden, Waende und was daran haengt. Eine Wand verschwindet samt Bildern, sobald die Kamera hinter ihr steht;
## so bleibt der Blick ins Zimmer frei.

const HEIGHT := 3.7

@export var size := Vector2(8.8, 7.0)
@export var window_center := Vector2(-1.5, 2.2)
@export var window_size := Vector2(2.3, 1.75)
## Bis etwas anderes ausgesucht ist.
@export var wallpaper: SurfaceData = preload("res://game/data/items/wall_stripes.tres")
@export var flooring: SurfaceData = preload("res://game/data/items/floor_oak.tres")

## Wand -> Richtung nach innen.
var _walls: Dictionary[Node3D, Vector3] = {}
var _wall_widths: Dictionary[Node3D, float] = {}
var _papers: Array[MeshInstance3D] = []
var _floor: MeshInstance3D


func _ready() -> void:
	# Rueckwand mit Fenster, links, rechts, vorn; jede in eigenen Koordinaten: X nach rechts, Z in den Raum
	var back := _wall("Back", Vector3(0, 0, -size.y / 2), 0.0, size.x)
	var left := _wall("Left", Vector3(-size.x / 2, 0, 0), 90.0, size.y)
	_wall("Right", Vector3(size.x / 2, 0, 0), -90.0, size.y)
	_wall("Front", Vector3(0, 0, size.y / 2), 180.0, size.x)
	_hang(back, "window", window_center)
	_hang(back, "picture_heart", Vector2(3.55, 2.2))
	_hang(left, "picture", Vector2(-0.3, 2.25))
	_hang(left, "picture_heart", Vector2(-2.1, 2.1))
	_outside(back)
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
		var hole := Rect2(window_center - window_size / 2, window_size) if wall.name == &"Back" else Rect2()
		var paper := SurfaceMaker.wall(wallpaper, _wall_widths[wall], HEIGHT, hole)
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
	for wall in _walls:
		wall.visible = (camera.global_position - wall.global_position).dot(_walls[wall]) > 0.05


func _hang(wall: Node3D, model: String, at: Vector2) -> void:
	var node := PropLook.create(load("res://game/models/furniture/%s.glb" % model))
	node.position = Vector3(at.x, at.y, 0.0)
	wall.add_child(node)


func _wall(wall_name: String, at: Vector3, degrees: float, width: float) -> Node3D:
	var wall := Node3D.new()
	wall.name = wall_name
	wall.position = at
	wall.rotation_degrees.y = degrees
	add_child(wall)
	_walls[wall] = wall.basis.z
	_wall_widths[wall] = width
	return wall


## Ein kleines Winterbild hinter dem Fenster.
func _outside(wall: Node3D) -> void:
	var view := MeshSketch.new()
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
