class_name NameTags
extends Control
## Kleine Schilder mit den Namen der Tiere. Sie erscheinen nur ueber dem Tier, auf das die Maus zeigt, und fuer ein paar
## Sekunden, wenn man eins antippt.

const FADE := 6.0
## So lange bleibt ein Schild nach dem Antippen (Sekunden).
const STAYS := 3.0
## So nah am Tier (Bildpunkte) zaehlt auch ein ungenauer Finger, etwa bei kleinen Fischen.
const NEAR := 46.0

## Gerade nicht zeigen, etwa beim Einrichten.
var is_quiet: Callable = func() -> bool: return false

var _tags: Dictionary[PetHome, PanelContainer] = {}
## Wo die Maus steht; INF, solange es keine gibt (Handy).
var _mouse := Vector2.INF
var _tapped: PetHome
var _tapped_for := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func add_home(home: PetHome) -> void:
	var tag := PanelContainer.new()
	var look := UiLook.box(Color(UiLook.CREAM, 0.92), 16, 4, 4)
	look.content_margin_left = 14
	look.content_margin_right = 14
	tag.add_theme_stylebox_override("panel", look)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.modulate.a = 0.0
	tag.visible = false
	tag.add_child(UiLook.label(home.pet_name, 20, UiLook.BROWN, true))
	add_child(tag)
	_tags[home] = tag


func show_name(pet: PetBook.Entry) -> void:
	for home in _tags:
		if home.profile == pet:
			(_tags[home].get_child(0) as Label).text = pet.name
			_tags[home].reset_size()


func tag_of(home: PetHome) -> Control:
	return _tags.get(home)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		_mouse = Vector2.INF
		_tap(event.position)
	elif event is InputEventMouse and event.device != InputEvent.DEVICE_ID_EMULATION:
		_mouse = event.position
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_tap(event.position)


func _tap(at: Vector2) -> void:
	_tapped = pet_at(at)
	_tapped_for = STAYS


## Das Tier an dieser Stelle im Bild: das vorderste getroffene, sonst das naechste gleich daneben.
func pet_at(at: Vector2) -> PetHome:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return null
	var eye := camera.project_ray_origin(at)
	var way := camera.project_ray_normal(at)
	var best: PetHome = null
	var nearest := INF
	var beside: PetHome = null
	var gap := NEAR
	for home in _tags:
		if not home.pet.is_visible_in_tree():
			continue
		var to_home := home.global_transform.affine_inverse()
		var hit := home.pet.touch(to_home * eye, (to_home.basis * way).normalized())
		if not hit.is_empty():
			var distance := eye.distance_to(home.to_global(hit.position))
			if distance < nearest:
				nearest = distance
				best = home
			continue
		var head := home.to_global(home.pet.head_position())
		if not camera.is_position_behind(head) and camera.unproject_position(head).distance_to(at) < gap:
			gap = camera.unproject_position(head).distance_to(at)
			beside = home
	return best if best != null else beside


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	_tapped_for -= delta
	var quiet: bool = is_quiet.call()
	var on_button := get_viewport().gui_get_hovered_control() != null
	var pointed := pet_at(_mouse) if _mouse != Vector2.INF and not on_button and not quiet else null
	for home in _tags:
		var tag := _tags[home]
		var above := _above(home)
		var shown := not quiet and (home == pointed or home == _tapped and _tapped_for > 0.0) and home.pet.is_visible_in_tree() and not camera.is_position_behind(above)
		tag.modulate.a = move_toward(tag.modulate.a, 1.0 if shown else 0.0, delta * FADE)
		tag.visible = tag.modulate.a > 0.0
		if tag.visible:
			tag.position = (camera.unproject_position(above) - Vector2(tag.size.x / 2.0, tag.size.y + 6.0)).round()


## Ein Punkt knapp ueber dem Tier, in der Welt.
func _above(home: PetHome) -> Vector3:
	var pet := home.pet
	if pet.animal.swims:
		return pet.to_global(pet.model.position + Vector3.UP * pet.animal.body_box.end.y)
	var head: float = pet.animal.touch_zones.get(&"head", 0.25)
	return pet.to_global(pet.head_position() + Vector3.UP * head * 1.9)
