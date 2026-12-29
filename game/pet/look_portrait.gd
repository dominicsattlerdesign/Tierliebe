class_name LookPortrait
extends SubViewport
## Fotografiert ein Tier in seinem ausgesuchten Aussehen. Fuer Tiere mit so vielen Moeglichkeiten, dass es nicht zu
## jeder ein fertiges Bild geben kann. Bis das Foto da ist, zeigt das Bild die Tierart; danach steht es auf der Platte.

const SIZE := 192
const FOLDER := "user://portraits"

static var _known: Dictionary[String, ImageTexture] = {}

var _animal: AnimalData
var _worn: Dictionary[StringName, LookData]
var _picture: ImageTexture
var _path := ""


static func of(animal: AnimalData, worn: Dictionary[StringName, LookData]) -> Texture2D:
	if animal.looks.all(func(part: LookPart) -> bool: return worn[part.id] == part.choices[0]):
		return animal.portrait
	var key := animal.picture_name(worn)
	if _known.has(key):
		return _known[key]
	var stored := "%s/%s.png" % [FOLDER, key.md5_text()]
	var image := Image.load_from_file(stored) if FileAccess.file_exists(stored) else null
	var is_ready := image != null and image.get_size() == Vector2i(SIZE, SIZE)
	if not is_ready:
		image = animal.portrait.get_image()
		if image.is_compressed():
			image.decompress()
		image.convert(Image.FORMAT_RGBA8)
	var picture := ImageTexture.create_from_image(image)
	_known[key] = picture
	if not is_ready and DisplayServer.get_name() != "headless":
		var booth := LookPortrait.new()
		booth._animal = animal
		booth._worn = worn
		booth._picture = picture
		booth._path = stored
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(booth)
	return picture


## Kopf und Schultern von schraeg vorn; wer am Boden liegt (AnimalData.stage_box), ist ganz zu sehen.
static func aim(camera: Camera3D, animal: AnimalData) -> void:
	if not animal.stage_box.has_volume():
		camera.look_at_from_position(Vector3(0.75, 0.85, 2.5), Vector3(0.0, 0.57, 0.1))
	else:
		camera.look_at_from_position(Vector3(0.75, 1.45, 4.1), Vector3(-0.28, 0.24, -0.1))


func _ready() -> void:
	size = Vector2i(SIZE, SIZE) * 2
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	var surroundings := WorldEnvironment.new()
	surroundings.environment = Environment.new()
	surroundings.environment.background_mode = Environment.BG_COLOR
	surroundings.environment.background_color = Color(0, 0, 0, 0)
	surroundings.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	surroundings.environment.ambient_light_color = Color(1.0, 0.96, 0.92)
	surroundings.environment.ambient_light_energy = 0.7
	add_child(surroundings)
	for light: Array in [[Vector3(-42, 35, 0), 1.15], [Vector3(-15, -60, 0), 0.35]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = light[0]
		sun.light_energy = light[1]
		add_child(sun)
	var camera := Camera3D.new()
	camera.fov = 24
	add_child(camera)
	aim(camera, _animal)
	var pet := _animal.scene.instantiate()
	add_child(pet)
	(pet.get_node(_animal.life_path) as IdleLife).blink_pause = Vector2(99, 99)
	var coat := pet.get_node(_animal.coat_path) as PetLook
	coat.wear(_worn)
	var patience := 240
	while patience > 0 and (patience > 228 or coat is CoatPainter and not (coat as CoatPainter).is_painted()):
		patience -= 1
		await get_tree().process_frame
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i in 2:
		await RenderingServer.frame_post_draw
	if patience > 0:
		var image := get_texture().get_image()
		image.convert(Image.FORMAT_RGBA8)
		image.fix_alpha_edges()
		image.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
		_picture.set_image(image)
		DirAccess.make_dir_recursive_absolute(FOLDER)
		image.save_png(_path)
	queue_free()
