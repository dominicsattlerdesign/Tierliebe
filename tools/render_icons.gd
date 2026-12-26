extends SceneTree
## Rendert die Symbole der Oberflaeche aus den 3D-Modellen nach game/icons (braucht ein Fenster):
##   godot --path . --script res://tools/render_icons.gd [-- name ...]

const SIZE := 192
const OUT := "res://game/icons"
## Aus mehreren Modellen zusammengesetzt.
const COMBINED := {"bowl_dry": ["bowl_ceramic", "fill_dry"], "bowl_full": ["bowl_water", "water_fill"]}
const SKIP := ["water_fill", "water_stream", "foam", "window", "picture", "picture_heart", "fill_dry", "fill_wet", "fill_fish", "fill_biscuit", "fill_premium"]
## Blick von oben statt von schraeg vorn.
const FROM_ABOVE := ["rug_round", "rug_long", "toy_feather", "food_mat"]
const FRONTAL := ["heart", "star", "drop", "moon", "coin", "hand", "bag", "note"]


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
	for folder: String in ["items", "furniture"]:
		for file in ResourceLoader.list_directory("res://game/models/" + folder):
			if file.ends_with(".glb") and not file.get_basename() in SKIP:
				models[file.get_basename()] = ["%s/%s" % [folder, file]]
	for icon: String in COMBINED:
		models[icon] = COMBINED[icon].map(func(part: String) -> String: return "items/%s.glb" % part)
	for file in ResourceLoader.list_directory("res://game/data/items"):
		if file.begins_with("wall_") or file.begins_with("floor_"):
			models[file.get_basename()] = []
	var wanted := OS.get_cmdline_user_args()
	for icon in models:
		if not wanted.is_empty() and not icon in wanted:
			continue
		var stage := Node3D.new()
		view.add_child(stage)
		for part: String in models[icon]:
			stage.add_child(PropLook.create(load("res://game/models/" + part)))
		var swatch := models[icon].is_empty()
		if swatch:
			stage.add_child(_swatch(icon))
		environment.environment.ambient_light_energy = 0.95 if swatch else 0.55
		# Im Zimmer sind die Dinge fuer den weissen Fuchs gedaempft, auf den Knoepfen sollen sie leuchten
		for material: StandardMaterial3D in PropLook._materials.values():
			material.albedo_color = PropLook.CALM if swatch else Color.WHITE
		var frontal := icon in FRONTAL or swatch
		stage.rotation_degrees.y = 0.0 if frontal else -28.0
		if icon.begins_with("brush"):
			stage.rotation_degrees = Vector3(50, 0, 35)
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


## Muster einer Tapete oder eines Bodens als kleine Kachel. Verweist die .tres auf ein Bild,
## das es noch nicht gibt, vorher irgendein PNG unter diesem Namen ablegen und importieren.
func _swatch(id: String) -> MeshInstance3D:
	var data := load("res://game/data/items/%s.tres" % id) as SurfaceData
	return SurfaceMaker.floor_mesh(data, Vector2(2.2, 2.2)) if data.is_floor() else SurfaceMaker.wall(data, 2.1, 2.6)
