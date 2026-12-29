class_name NameTags
extends Control
## Kleine Schilder mit den Namen der Tiere, die ueber ihren Koepfen mitschweben.

const FADE := 5.0

## Gerade nicht zeigen, etwa beim Einrichten.
var is_quiet: Callable = func() -> bool: return false

var _tags: Dictionary[PetHome, PanelContainer] = {}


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


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var quiet: bool = is_quiet.call()
	for home in _tags:
		var tag := _tags[home]
		var above := _above(home)
		var shown := not quiet and not camera.is_position_behind(above)
		if shown:
			tag.position = (camera.unproject_position(above) - Vector2(tag.size.x / 2.0, tag.size.y + 6.0)).round()
			shown = get_rect().grow(30.0).intersects(Rect2(tag.position, tag.size))
		tag.modulate.a = move_toward(tag.modulate.a, 1.0 if shown else 0.0, delta * FADE)
		tag.visible = tag.modulate.a > 0.0


## Ein Punkt knapp ueber dem Tier, in der Welt.
func _above(home: PetHome) -> Vector3:
	var pet := home.pet
	if pet.animal.swims:
		return pet.to_global(pet.model.position + Vector3.UP * pet.animal.body_box.end.y)
	var head: float = pet.animal.touch_zones.get(&"head", 0.25)
	return pet.to_global(pet.head_position() + Vector3.UP * head * 1.9)
