extends SceneTree
## Rendert die Symbole der Oberflaeche aus den 3D-Modellen nach game/icons (braucht ein Fenster):
##   godot --path . --script res://tools/render_icons.gd [-- name ...]

const SIZE := 192
const OUT := "res://game/icons"
## Aus mehreren Modellen zusammengesetzt.
const COMBINED := {"bowl_dry": ["bowl_ceramic", "fill_dry"], "bowl_full": ["bowl_water", "water_fill"]}
const SKIP := ["water_fill", "water_stream", "foam", "window", "picture", "picture_heart", "fill_dry", "fill_wet", "fill_fish", "fill_biscuit", "fill_premium", "cage", "pen", "cat_corner", "toy_feather_held", "toy_ribbon_held", "toy_hoop_held", "toy_bubbles_held", "garden_scene", "garden_house", "butterfly", "pony_handle", "pony_hoofprint"]
## Blick von oben statt von schraeg vorn.
const FROM_ABOVE := ["rug_round", "rug_long", "toy_feather", "toy_ribbon", "toy_hoop", "food_mat", "cat_deco_rug", "cat_scratch_board", "dog_frisbee"]
## Portraets der Tiere.
const PETS := {"pet_arctic_fox": "res://animals/arctic_fox/arctic_fox.tscn", "pet_hamster": "res://animals/hamster/hamster.tscn", "pet_goldfish": "res://animals/goldfish/goldfish.tscn", "pet_parrot": "res://animals/parrot/parrot.tscn",
		"pet_guppy": "res://animals/guppy/guppy.tscn", "pet_betta": "res://animals/betta/betta.tscn", "pet_neon": "res://animals/neon/neon.tscn", "pet_platy": "res://animals/platy/platy.tscn",
		"pet_cory": "res://animals/cory/cory.tscn", "pet_guinea_pig": "res://animals/guinea_pig/guinea_pig.tscn", "pet_cat": "res://animals/cat/cat.tscn", "pet_aussie": "res://animals/aussie/aussie.tscn", "pet_pony": "res://animals/pony/pony.tscn", "pet_snake": "res://animals/snake/snake.tscn"}
## Der Hund mitten im Kunststueck: Clip und Zeitpunkt.
const TRICKS := {"trick_sit": [&"sit", 0.0], "trick_paw": [&"give_paw", 2.2], "trick_speak": [&"bark", 0.5], "trick_pretty": [&"sit_pretty", 2.2], "trick_roll": [&"roll", 1.9], "trick_dance": [&"joy", 0.9]}
## Mit mehr Moeglichkeiten fotografiert das Spiel selbst (LookPortrait).
const MOST_LOOKS := 60
const FRONTAL := ["place_garden", "place_house", "heart", "friends", "star", "drop", "moon", "coin", "hand", "bag", "note", "free_flight", "tasks", "warmth"]


var _looks := {}


func _initialize() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(SIZE, SIZE) * 2
	view.transparent_bg = true
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_8X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0, 0, 0, 0)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color(1.0, 0.96, 0.92)
	environment.environment.ambient_light_energy = 0.55
	view.add_child(environment)
	for light: Array in [[Vector3(-42, 35, 0), 1.15], [Vector3(-15, -60, 0), 0.35]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = light[0]
		sun.light_energy = light[1]
		view.add_child(sun)
	var camera := Camera3D.new()
	camera.fov = 24
	view.add_child(camera)
	DirAccess.make_dir_recursive_absolute(OUT)

	var models: Dictionary[String, Array] = {}
	for folder: String in ["items", "furniture", "hamster", "guinea", "cat", "aquarium", "aviary", "terrarium", "garden"]:
		for file in ResourceLoader.list_directory("res://game/models/" + folder):
			if file.ends_with(".glb") and not file.get_basename() in SKIP and not _is_part(file):
				models[file.get_basename()] = ["%s/%s" % [folder, file]]
	for icon: String in COMBINED:
		models[icon] = COMBINED[icon].map(func(part: String) -> String: return "items/%s.glb" % part)
	for file in ResourceLoader.list_directory("res://game/data/items"):
		if (file.begins_with("wall_") or file.begins_with("floor_")) and not models.has(file.get_basename()):
			models[file.get_basename()] = []
	models["hamster_cage"] = ["furniture/cage.glb"]
	models["guinea_pen"] = ["furniture/pen.glb"]
	models["cat_corner"] = ["furniture/cat_corner.glb"]
	for wheel: String in ["wheel_simple", "wheel_wood", "wheel_premium"]:
		models[wheel] = []
	for pet: String in PETS.keys() + TRICKS.keys():
		models[pet] = []
	# Tiere, deren Farben man sich aussucht: ein Bild je Kombination, etwa looks/cat_red_blue
	DirAccess.make_dir_recursive_absolute(OUT + "/looks")
	for file in ResourceLoader.list_directory("res://game/data/animals"):
		var animal := load("res://game/data/animals/" + file) as AnimalData
		if animal == null:
			quit(1)
			return
		if not animal.has_choice() or animal.looks.reduce(func(count: int, part: LookPart) -> int: return count * part.choices.size(), 1) > MOST_LOOKS:
			continue
		var mixes: Array[Dictionary] = [{}]
		for part in animal.looks:
			var more: Array[Dictionary] = []
			for mix in mixes:
				for choice in part.choices:
					more.append(mix.merged({part.id: choice.id}))
			mixes = more
		for mix in mixes:
			var worn := animal.looks_of(Dictionary(mix, TYPE_STRING_NAME, &"", null, TYPE_STRING_NAME, &"", null))
			_looks[animal.picture_name(worn)] = [animal, worn]
	for look: String in _looks:
		models[look] = []
	var wanted := OS.get_cmdline_user_args()
	for icon in models:
		if not wanted.is_empty() and not icon in wanted and not (icon.get_base_dir() == "looks" and "looks" in wanted):
			continue
		var stage := Node3D.new()
		view.add_child(stage)
		for part: String in models[icon]:
			stage.add_child(PropLook.create(load("res://game/models/" + part)))
		if icon.begins_with("wheel_"):
			stage.add_child((load("res://game/data/items/%s.tres" % icon) as FurnitureData).build())
		elif PETS.has(icon) or TRICKS.has(icon) or _looks.has(icon):
			await _portrait(icon, view, stage, camera, environment.environment)
			continue
		var swatch: bool = models[icon].is_empty() and stage.get_child_count() == 0
		if swatch:
			stage.add_child(_swatch(icon))
		environment.environment.ambient_light_energy = 0.95 if swatch else 0.55
		# Im Zimmer sind die Dinge fuer den weissen Fuchs gedaempft, auf den Knoepfen sollen sie leuchten
		for material: Material in PropLook._materials.values():
			if not material is StandardMaterial3D or material.resource_name == &"glow":
				continue
			material.albedo_color = PropLook.CALM if swatch else Color.WHITE
		var frontal := icon in FRONTAL or swatch
		stage.rotation_degrees.y = 0.0 if frontal else -28.0
		if icon.begins_with("brush") or icon == "pony_brush":
			stage.rotation_degrees = Vector3(50, 0, 35)
		elif icon == "bird_mister":
			stage.rotation_degrees = Vector3(-90, -25, 0)
		elif icon.begins_with("collar"):
			stage.rotation_degrees = Vector3(30, -12, 0)
		var box := stage.transform * PropLook.bounds(stage)
		var center := box.get_center()
		var pitch := 72.0 if icon.begins_with("floor_") else 62.0 if icon in FROM_ABOVE else 4.0 if frontal else 26.0
		var back := Vector3(0, sin(deg_to_rad(pitch)), cos(deg_to_rad(pitch)))
		# So weit weg, dass jede Ecke des Quaders ins Bild passt
		var distance := 0.1
		var right := Vector3.RIGHT
		var up := back.cross(right)
		for i in 8:
			var corner := box.get_endpoint(i) - center
			distance = maxf(distance, maxf(absf(corner.dot(right)), absf(corner.dot(up))) * 0.97 / tan(deg_to_rad(12)) + corner.dot(back))
		camera.look_at_from_position(center + back * distance, center)
		await process_frame
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var image := view.get_texture().get_image()
		image.convert(Image.FORMAT_RGBA8)
		image.fix_alpha_edges()
		image.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
		image.save_png("%s/%s.png" % [OUT, icon])
		stage.free()
	quit()


## Fuellungen, Einstreuflaechen und Raeder allein brauchen kein Bild.
func _is_part(file: String) -> bool:
	return file.begins_with("bit_") or file == "pebble.glb" or file.begins_with("ham_fill") or file.begins_with("bedding_") or file.ends_with("_rotor.glb") or file.begins_with("ham_bottle_water") or file.begins_with("bird_fill") or file == "bird_water.glb" or file.begins_with("pig_fill") or file.begins_with("pig_bedding") or file == "pig_water.glb" or file.begins_with("cat_fill") or file == "cat_water.glb" or file.begins_with("pony_fill") or file.begins_with("ter_fill") or file.begins_with("ter_ground") or file == "ter_water.glb"


## Kopf und Schultern des Tiers von schraeg vorn.
func _portrait(icon: String, view: SubViewport, stage: Node3D, camera: Camera3D, look: Environment) -> void:
	var pet: Node3D = load(PETS["pet_aussie" if TRICKS.has(icon) else icon]).instantiate() if PETS.has(icon) or TRICKS.has(icon) else _looks[icon][0].scene.instantiate()
	stage.add_child(pet)
	if _looks.has(icon):
		(pet.get_node(_looks[icon][0].coat_path) as PetLook).wear(_looks[icon][1])
	if icon in ["pet_aussie", "pet_pony"] or TRICKS.has(icon):
		var worn: Dictionary[StringName, StringName] = {}
		var coat := pet.get_node(^"Coat") as CoatPainter
		coat.wear((load("res://game/data/animals/%s.tres" % ("pony" if icon == "pet_pony" else "aussie")) as AnimalData).looks_of(worn))
		while not coat.is_painted():
			await process_frame
	(pet.get_node(^"IdleLife") as IdleLife).blink_pause = Vector2(99, 99)
	if pet.has_node(^"FurQuality"):
		(pet.get_node(^"FurQuality") as FurQuality).level = FurQuality.Level.HIGH
	look.ambient_light_energy = 0.7
	if pet.has_node(^"BirdLook"):
		camera.look_at_from_position(Vector3(0.95, 0.75, 2.35), Vector3(0.0, 0.52, 0.0))
	elif icon == "pet_pony":
		camera.look_at_from_position(Vector3(1.05, 1.0, 2.9), Vector3(0.0, 0.76, 0.1))
	elif icon == "pet_snake":
		LookPortrait.aim(camera, load("res://game/data/animals/snake.tres") as AnimalData)
	elif pet.has_node(^"FurQuality"):
		camera.look_at_from_position(Vector3(0.75, 0.85, 2.5), Vector3(0.0, 0.57, 0.1))
	else:
		# Der Fisch hat seinen Ursprung in der Mitte und ist lang statt hoch
		pet.scale = Vector3.ONE / (pet.get_node(^"Model") as Node3D).scale.x
		var long := 1.2 if icon == "pet_betta" else 1.05 if icon == "pet_guppy" else 1.0
		var from := Vector3(2.6, 0.35, 1.05) if icon == "pet_neon" else Vector3(1.75, 0.35, 2.2)
		camera.look_at_from_position(from * long, Vector3(0.0, 0.0, -0.15 * long * long))
	# Erst einrichten lassen, dann zeichnen: Nur das letzte Bild wird gebraucht
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for i in 12:
		await process_frame
	if TRICKS.has(icon):
		var life := pet.get_node(^"IdleLife") as IdleLife
		life.process_mode = Node.PROCESS_MODE_DISABLED
		for other in pet.find_children("*", "AnimationPlayer", true, false):
			(other as AnimationPlayer).active = false
		var player := life.player
		player.active = true
		player.play(TRICKS[icon][0])
		player.seek(TRICKS[icon][1], true)
		player.pause()
		camera.look_at_from_position(Vector3(1.0, 0.8, 3.1), Vector3(0.0, 0.40, 0.0))
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i in 2:
		await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	image.fix_alpha_edges()
	image.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	image.save_png("%s/%s.png" % [OUT, icon])
	stage.free()


## Muster einer Tapete oder eines Bodens als kleine Kachel. Verweist die .tres auf ein Bild,
## das es noch nicht gibt, vorher irgendein PNG unter diesem Namen ablegen und importieren.
func _swatch(id: String) -> MeshInstance3D:
	var data := load("res://game/data/items/%s.tres" % id) as SurfaceData
	return SurfaceMaker.floor_mesh(data, Vector2(2.2, 2.2)) if data.is_floor() else SurfaceMaker.wall(data, 2.1, 2.6)
