class_name Garden
extends Node3D
## Der Garten hinter dem Haus: Wiese, Beete, Teich, Zaun und alles, was das Kind dort aufstellt. Er liegt in denselben
## Koordinaten wie das Wohnzimmer, gleich hinter dessen Gartentuer. Was fest steht, kommt aus GardenLayout.

## Mitte in der Welt.
const CENTER := Vector3(0, 0, -15.1)
## Vor und hinter der Gartentuer, in der Welt (x, z).
const HERE := Vector2(2.75, -4.7)
const THERE := Vector2(2.75, -7.0)
## So weit vor der Mitte steht die Hauswand.
const HOUSE := 9.1
const HABITAT: HabitatData = preload("res://game/data/habitats/garden.tres")
const PADDOCK: HabitatData = preload("res://game/data/habitats/pony_paddock.tres")
const SCENERY: Array[String] = ["res://game/models/garden/garden_scene.glb", "res://game/models/garden/garden_house.glb"]

var furnishing := Furnishing.new()
var butterflies := Butterflies.new()
## Mitte der Ponyweide; um sie kreist die Kamera, wenn man ein Pony besucht.
var paddock := Node3D.new()
## Das Tor zwischen Weide und Garten.
var gate := SwingDoor.new()
## Baeume, durch die man hindurchsehen kann, wenn sie das Tier verdecken (SeeThrough).
var trees: Array[Furnishing.Placed] = []
## Futter in den Naepfen draussen, je Tier; setzt und liest Outing.
var food: Dictionary = {}

var _facade: Node3D
var _was_saved := false
var _is_built := false


func _init() -> void:
	name = "Garden"
	position = CENTER
	furnishing.name = "Furnishing"
	furnishing.room_size = GardenLayout.SIZE
	furnishing.ground = func(at: Vector2) -> float: return height_at(at + Vector2(CENTER.x, CENTER.z))
	for block: Array in GardenLayout.BLOCKS:
		furnishing.reserved.append([block[0], block[1], 0.0, block[2]])
	# Vor der Tuer und mitten auf dem Huegel steht nichts
	furnishing.keep_clear = [[_here(THERE) - Vector2(0, 0.4), Vector2(1.9, 2.2)], [GardenLayout.HILL, Vector2.ONE * GardenLayout.HILL_RADIUS * 1.1]]
	furnishing.areas = {PADDOCK.id: GardenLayout.PADDOCK}
	for side: float in [-1.0, 1.0]:
		furnishing.keep_clear.append([GardenLayout.GATE + Vector2(0, side * 0.95), Vector2(GardenLayout.GATE_WIDTH, 1.8)])
	add_child(furnishing)
	paddock.name = "Paddock"
	paddock.position = Vector3(GardenLayout.PADDOCK.get_center().x, 0.0, GardenLayout.PADDOCK.get_center().y)
	add_child(paddock)
	gate.name = "Gate"
	add_child(gate)


func _here(world: Vector2) -> Vector2:
	return world - Vector2(CENTER.x, CENTER.z)


## Bodenhoehe an einem Ort der Welt (x, z); derselbe Huegel wie in lawn.gdshader.
static func height_at(world: Vector2) -> float:
	var d := minf(world.distance_to(GardenLayout.HILL + Vector2(CENTER.x, CENTER.z)) / GardenLayout.HILL_RADIUS, 1.0)
	return GardenLayout.HILL_HEIGHT * pow(1.0 - d * d, 2.0)


func is_built() -> bool:
	return _is_built


## Laedt die Landschaft schon einmal im Hintergrund.
func fetch() -> void:
	for path in SCENERY:
		ResourceLoader.load_threaded_request(path)


func is_loaded() -> bool:
	return SCENERY.all(func(path: String) -> bool: return ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED)


## Die Landschaft laedt im Hintergrund; wer sie sofort braucht, ruft hier.
func build(door: SwingDoor) -> void:
	if _is_built:
		return
	_is_built = true
	var scene := PropLook.create(_scenery(0))
	add_child(scene)
	gate.add(scene)
	for mesh in PropLook.meshes(scene):
		if mesh.name.begins_with("tree") or mesh.name == &"paddock_arch":
			var tree := Furnishing.Placed.new()
			tree.node = mesh
			tree.bounds = mesh.get_aabb()
			trees.append(tree)
		elif not mesh.name.begins_with("garden") and not mesh.name.begins_with("wing") and mesh.name != &"paddock":
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_facade = PropLook.create(_scenery(1))
	_facade.position.z = HOUSE
	add_child(_facade)
	var frame := PropLook.create(load("res://game/models/furniture/garden_door.glb"))
	frame.position = Vector3(Garden.THERE.x, 1.3, -0.02)
	frame.rotation.y = PI
	_facade.add_child(frame)
	door.add(frame, -1.0)
	var hall := DoorView.house()
	hall.position = Vector3(Garden.THERE.x, 0.0, 0.0)
	hall.rotation.y = PI
	_facade.add_child(hall)
	for mesh in PropLook.meshes(_facade):
		# Die Sonne steht hinter dem Haus; sein Schatten laege sonst ueber der halben Wiese
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sow()
	add_child(butterflies)


func _scenery(which: int) -> PackedScene:
	if ResourceLoader.load_threaded_get_status(SCENERY[which]) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		return load(SCENERY[which])
	return ResourceLoader.load_threaded_get(SCENERY[which])


func _sow() -> void:
	var look := ShaderMaterial.new()
	look.shader = preload("res://game/world/lawn.gdshader")
	look.set_shader_parameter(&"structure", load("res://game/models/structure/plush.png"))
	look.set_shader_parameter(&"hill", Vector4(GardenLayout.HILL.x + CENTER.x, GardenLayout.HILL.y + CENTER.z, GardenLayout.HILL_RADIUS, GardenLayout.HILL_HEIGHT))
	for part: Array in [[Vector2(150, 150), 0, Vector3(0, -0.03, 0)], [Vector2(25, 18.0), Vector2i(50, 36), Vector3.ZERO], [Vector2(25, 9.2), Vector2i.ONE, Vector3(0, 0, -13.6)]]:
		var lawn := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = part[0]
		if part[1] is Vector2i:
			plane.subdivide_width = part[1].x
			plane.subdivide_depth = part[1].y
		lawn.mesh = plane
		lawn.material_override = look
		lawn.position = part[2]
		lawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(lawn)


func _process(_delta: float) -> void:
	if _facade == null:
		return
	# Steht die Kamera im Haus, ist die Wand nicht im Weg
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		_facade.visible = to_local(camera.global_position).z < HOUSE - 0.35


## Was von Anfang an da ist.
func furnish(inventory: Inventory) -> void:
	if _was_saved:
		return
	for id in HABITAT.start_items:
		if not inventory.owns(id):
			inventory.add(id, HABITAT.start_items[id])
	for entry: Array in HABITAT.start_layout:
		furnishing.place(Catalog.find(StringName(str(entry[0]))) as FurnitureData, Vector2(entry[1], entry[2]), deg_to_rad(entry[3]), false)


func to_save() -> Dictionary:
	var out := furnishing.to_save()
	out["food"] = food
	return out


func from_save(saved: Dictionary) -> void:
	_was_saved = true
	furnishing.from_save(saved)
	food = saved.food if saved.get("food") is Dictionary else {}
