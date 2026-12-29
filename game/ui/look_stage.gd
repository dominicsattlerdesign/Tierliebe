class_name LookStage
extends SubViewportContainer
## Kleine Buehne mit einem Tier, das man von allen Seiten anschauen kann: ziehen dreht, Mausrad oder zwei Finger holen es
## heran. Es ist eine eigene Ausgabe des Tiers, das im Zimmer bleibt davon unberuehrt.

const TURN := 0.45
const PITCH := Vector2(-6.0, 48.0)
const ZOOM := Vector2(0.45, 1.25)
## Dreht sich langsam von selbst, bis man es anfasst (Grad je Sekunde).
const IDLE_TURN := 14.0

var _view := SubViewport.new()
var _arm := Node3D.new()
var _camera := Camera3D.new()
var _ground := MeshInstance3D.new()
var _pet: Node3D
var _animal: AnimalData
var _yaw := 25.0
var _pitch := 12.0
var _far := 3.0
var _near := 1.0
var _touched := false
var _touches: Dictionary[int, Vector2] = {}


func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_view)
	var surroundings := WorldEnvironment.new()
	var look := Environment.new()
	look.background_mode = Environment.BG_COLOR
	look.background_color = Color(0, 0, 0, 0)
	look.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	look.ambient_light_color = Color(1.0, 0.96, 0.92)
	look.ambient_light_energy = 0.85
	look.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	look.tonemap_white = 2.0
	surroundings.environment = look
	_view.add_child(surroundings)
	for light: Array in [[Vector3(-42, 35, 0), 1.2, true], [Vector3(-15, -60, 0), 0.35, false]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = light[0]
		sun.light_energy = light[1]
		sun.shadow_enabled = light[2]
		sun.shadow_opacity = 0.6
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 12.0
		_view.add_child(sun)
	var disc := CylinderMesh.new()
	disc.height = 0.06
	disc.radial_segments = 64
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("e9d2ae")
	paint.roughness = 1.0
	disc.material = paint
	_ground.mesh = disc
	_view.add_child(_ground)
	_camera.fov = 28.0
	_arm.add_child(_camera)
	_view.add_child(_arm)


## Stellt ein Tier auf die Buehne; null raeumt sie leer.
func show_animal(animal: AnimalData) -> void:
	if _pet != null:
		_pet.queue_free()
		_pet = null
	_animal = animal
	_touches.clear()
	if animal == null:
		return
	_pet = animal.scene.instantiate()
	_view.add_child(_pet)
	var box := animal.stage_box if animal.stage_box.has_volume() else _bounds(_pet)
	var disc := _ground.mesh as CylinderMesh
	disc.top_radius = maxf(box.size.x, box.size.z) * 0.72
	disc.bottom_radius = disc.top_radius * 1.06
	_ground.visible = not animal.swims
	_ground.position.y = -disc.height / 2.0
	_arm.position = box.get_center()
	_far = box.size.length() * 0.5 / tan(deg_to_rad(_camera.fov / 2.0)) * 1.08
	_near = 1.0
	_yaw = 25.0
	_pitch = 12.0
	_touched = false
	_aim()


func wear(looks: Dictionary[StringName, LookData]) -> void:
	(_pet.get_node(_animal.coat_path) as PetLook).wear(looks)


static func _bounds(of: Node3D) -> AABB:
	var box := AABB()
	for mesh: MeshInstance3D in of.find_children("*", "MeshInstance3D", true, false):
		var to_top := Transform3D.IDENTITY
		var node: Node = mesh
		while node != of:
			to_top = (node as Node3D).transform * to_top if node is Node3D else to_top
			node = node.get_parent()
		var own := to_top * mesh.get_aabb()
		box = own if box.size == Vector3.ZERO else box.merge(own)
	return box


func _process(delta: float) -> void:
	if _pet == null or not is_visible_in_tree():
		return
	if not _touched:
		_yaw += IDLE_TURN * delta
	_aim()


func _aim() -> void:
	_arm.rotation = Vector3(deg_to_rad(-_pitch), deg_to_rad(_yaw), 0.0)
	_camera.position = Vector3(0.0, 0.0, _far * _near)


func turn(relative: Vector2) -> void:
	_touched = true
	_yaw -= relative.x * TURN
	_pitch = clampf(_pitch + relative.y * TURN, PITCH.x, PITCH.y)


func zoom(factor: float) -> void:
	_near = clampf(_near * factor, ZOOM.x, ZOOM.y)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
		else:
			_touches.erase(event.index)
	elif event is InputEventScreenDrag and _touches.has(event.index):
		if _touches.size() == 2:
			var before := _span()
			_touches[event.index] = event.position
			zoom(before / maxf(_span(), 1.0))
		else:
			_touches[event.index] = event.position
			turn(event.relative)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		turn(event.relative)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom(1.0 / 1.1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom(1.1)


func _span() -> float:
	var points := _touches.values()
	return (points[0] as Vector2).distance_to(points[1])
