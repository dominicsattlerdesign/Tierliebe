class_name Aquarium
extends Enclosure
## Das Aquarium als Zuhause: Becken in vier Groessen, Wasser, Bodengrund, Technik und Licht. Welche Fischart darin
## lebt, steht wie bei jedem Tier in AnimalData.

## Ein anderes Becken: Die Kamera muss neu Mass nehmen.
signal view_changed

## Lichtstimmungen; die mit lamp gibt es nur mit der farbigen Aquariumbeleuchtung.
const LIGHTS: Array[Dictionary] = [
	{"id": &"day", "title": "Tageslicht", "tint": Color("8adbe6"), "deep": Color("3aa0bd"), "light": Color("fff3d6"), "lamp_light": Color("fff6e2"),
		"veil": 0.03, "wall": 0.62, "rays": 0.13, "shimmer": 0.75, "energy": 0.9},
	{"id": &"evening", "title": "Abendlicht", "tint": Color("f0b48c"), "deep": Color("7a6f96"), "light": Color("ffc98a"), "lamp_light": Color("ffc48a"),
		"veil": 0.09, "wall": 0.64, "rays": 0.14, "shimmer": 0.6, "energy": 1.0},
	{"id": &"moon", "title": "Mondlicht", "tint": Color("5f86c9"), "deep": Color("1d3270"), "light": Color("a9c6ff"), "lamp_light": Color("9fbcff"),
		"veil": 0.22, "wall": 0.82, "rays": 0.12, "shimmer": 0.35, "energy": 0.6},
	{"id": &"lagoon", "title": "Lagunenlicht", "lamp": true, "tint": Color("5fe0c8"), "deep": Color("157f8f"), "light": Color("b8ffe6"), "lamp_light": Color("8ff5dc"),
		"veil": 0.10, "wall": 0.68, "rays": 0.18, "shimmer": 0.9, "energy": 1.2},
	{"id": &"coral", "title": "Korallenlicht", "lamp": true, "tint": Color("e79ad0"), "deep": Color("6a4fb0"), "light": Color("ffc0e6"), "lamp_light": Color("ffb0dc"),
		"veil": 0.10, "wall": 0.68, "rays": 0.18, "shimmer": 0.8, "energy": 1.2},
]
## So voll ist das Becken.
const FILLED := 0.9
## Dicke des Bodengrunds in Zimmermetern.
const GROUND := 0.045
## So breit ist das Becken, fuer das HabitatData.view gemacht ist.
const VIEW_FOR := 1.0

@export var bubbles: Bubbles
@export var water: WaterBody

var tank: TankData
var light: StringName = &"day"

var _gravel := GravelBed.new()
var _lamp := OmniLight3D.new()
var _tech: Dictionary[StringName, Node3D] = {}
var _filter: TechData
var _glow := ShaderMaterial.new()
var _filter_due := 0.0
var _stone_due := 0.0
var _chest_due := 6.0
var _mouth_bubbles: Array[float] = []
var _wipe_quiet := 0.0
var _clock := 0.0


func connect_parts(camera: Camera3D) -> void:
	add_child(_gravel)
	add_child(_lamp)
	_lamp.shadow_enabled = false
	_lamp.light_specular = 0.4
	tank = piece_in_room().data
	_measure()
	super(camera)
	_glow.shader = preload("res://game/aquarium/caustics_glow.gdshader")
	_glow.set_shader_parameter(&"caustics", preload("res://game/aquarium/caustics.png"))
	for mesh in pet.skeleton.find_children("*_body", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).material_overlay = _glow
	feeding_place().splashed.connect(func(at: Vector2) -> void: water.ripple(at))
	pet.life.player.animation_started.connect(func(clip: StringName) -> void:
		if clip == &"bubbles":
			for at: float in [0.55, 0.95, 1.35, 1.75]:
				_mouth_bubbles.append(_clock + at))
	needs.changed.connect(func(need: StringName, _value: float) -> void:
		if need == &"water":
			_show_dirt())
	_use_size()
	show_light(light)


func feeding_place() -> FishFeeding:
	return feeding as FishFeeding


func _make_map() -> RoomMap:
	return WaterMap.new(size, water.depth, animal.walk_radius)


func _measure() -> void:
	size = Vector2(tank.inside.x, tank.inside.z) / scale_in_room
	floor_height = tank.glass_at + GROUND
	water.depth = (tank.inside.y * FILLED - GROUND) / scale_in_room


## Alles auf die Beckengroesse einstellen.
func _use_size() -> void:
	water.fill(size, water.depth, GravelBed.THICK)
	bubbles.surface = water.depth
	furnishing.float_height = water.depth
	furnishing.room_size = size
	feeding_place().use_map(map as WaterMap)
	_lamp.position = Vector3(0, water.depth + 0.5, -tank.lamp_back / scale_in_room)
	# Reichweite gilt in der Welt
	_lamp.omni_range = maxf(tank.inside.x, tank.inside.y) * 1.25
	if _bedding != null:
		_gravel.lay(_bedding as GravelData, size)
	_place_tech()


# --- Becken wechseln -------------------------------------------------------------------------------------------------

func use(item: ItemData) -> void:
	if item is TankData:
		use_tank(item)
	elif item is TechData:
		use_tech(item)
	else:
		super(item)


## Passt dieses Becken ins Zimmer, wenn das jetzige dafuer weicht?
func has_space_for(new_tank: TankData) -> bool:
	return not is_nan(_space_for(new_tank)[0].x)


func _space_for(new_tank: TankData) -> Array:
	var old := piece_in_room()
	for yaw: float in [old.yaw, old.yaw + PI / 2]:
		var spot := stands_in.find_space(new_tank, old.spot, yaw, old)
		if not is_nan(spot.x):
			return [spot, yaw]
	return [Vector2(NAN, NAN), 0.0]


func use_tank(new_tank: TankData) -> void:
	if new_tank == tank:
		return
	var space := _space_for(new_tank)
	if is_nan(space[0].x):
		care.said.emit(animal.habitat.word(&"no_space"))
		care.inventory.equip(tank)
		return
	stands_in.swap(piece_in_room(), new_tank, space[0], space[1])
	tank = new_tank
	_measure()
	map = _make_map()
	world.map = map
	pet.walker.room = map
	_follow_piece()
	_use_size()
	_squeeze_in()
	furnishing.changed.emit()
	pet.place(Vector2(pet.model.position.x, pet.model.position.z), pet.model.rotation.y)
	brain.interrupt()
	view_changed.emit()


## Nach dem Umzug in ein kleineres Becken: Was nicht mehr passt, kommt zurueck ins Lager.
func _squeeze_in() -> void:
	var before := furnishing.placed.duplicate()
	before.sort_custom(func(a: Furnishing.Placed, b: Furnishing.Placed) -> bool: return a.data.footprint.length() > b.data.footprint.length())
	furnishing.placed.clear()
	for piece: Furnishing.Placed in before:
		var spot := furnishing.clamp_to_room(piece.data, piece.spot, piece.yaw)
		if not furnishing.fits(piece.data, spot, piece.yaw):
			spot = furnishing.find_space(piece.data, spot, piece.yaw)
		if is_nan(spot.x):
			piece.node.queue_free()
			continue
		furnishing.placed.append(piece)
		furnishing._put(piece, spot, piece.yaw)


func view() -> CameraView:
	var base := animal.habitat.view
	var k := pow(tank.inside.x / VIEW_FOR, 0.85) if tank != null else 1.0
	var fitted := base.duplicate() as CameraView
	for length: StringName in [&"distance", &"max_distance", &"decorate_distance"]:
		fitted.set(length, base.get(length) * k)
	fitted.look_height = tank.inside.y * 0.42
	fitted.pan_limit = base.pan_limit * k
	return fitted


# --- Bodengrund, Technik, Licht --------------------------------------------------------------------------------------

func use_bedding(item: BeddingData) -> void:
	if item is GravelData and item != _bedding:
		_bedding = item
		_gravel.lay(item, size)
		_show_dirt()


func use_tech(item: TechData) -> void:
	if item.slot == &"aquarium_filter":
		_filter = item
		_reckon_water()
	if _tech.has(item.slot):
		_tech[item.slot].queue_free()
	_tech[item.slot] = PropLook.create(item.model)
	_tech[item.slot].set_meta("box", PropLook.bounds(_tech[item.slot]))
	add_child(_tech[item.slot])
	_place_tech()
	if item.slot == &"aquarium_lamp" and brain.current != null:
		show_light(&"lagoon")


## Der Filter steht hinten links, die Lampe sitzt auf der Leiste ueber dem Wasser.
func _place_tech() -> void:
	furnishing.reserved.clear()
	if _tech.has(&"aquarium_filter"):
		var box: AABB = _tech[&"aquarium_filter"].get_meta("box")
		_tech[&"aquarium_filter"].position = Vector3(-size.x / 2.0 + 0.08, water.depth - 0.22, -size.y / 2.0 + 0.03) - Vector3(box.position.x, box.end.y, box.position.z)
		var foot := Vector2(box.size.x + 0.1, box.size.z)
		furnishing.reserved.append([foot / 2.0 - size / 2.0, foot, 0.0, water.depth])
		if brain.current != null:
			_squeeze_in()
		furnishing.changed.emit()
	if _tech.has(&"aquarium_lamp"):
		var width := tank.inside.x * tank.lamp_width / scale_in_room
		_tech[&"aquarium_lamp"].scale = Vector3(width, 2.4, 2.4)
		_tech[&"aquarium_lamp"].position = Vector3(0, (tank.inside.y + 0.075 - GROUND) / scale_in_room - 0.62, -tank.lamp_back / scale_in_room)


func filter() -> TechData:
	return _filter


func lights() -> Array[Dictionary]:
	return LIGHTS.filter(func(mode: Dictionary) -> bool: return not mode.has("lamp") or _tech.has(&"aquarium_lamp"))


## Schaltet weiter und liefert einen Satz fuers Kind.
func next_light() -> String:
	var modes := lights()
	var now := modes.find_custom(func(mode: Dictionary) -> bool: return mode.id == light)
	show_light(modes[(now + 1) % modes.size()].id)
	pet.react(&"curious", 3.0)
	return "%s im Aquarium" % LIGHTS[LIGHTS.find_custom(func(mode: Dictionary) -> bool: return mode.id == light)].title


func show_light(id: StringName) -> void:
	var found := LIGHTS.find_custom(func(mode: Dictionary) -> bool: return mode.id == id)
	var mode := LIGHTS[maxi(found, 0)]
	light = mode.id
	water.show_light(mode)
	_gravel.show_light(mode.light, mode.shimmer)
	_glow.set_shader_parameter(&"light", mode.light)
	_glow.set_shader_parameter(&"shimmer", mode.shimmer * 0.32)
	_glow.set_shader_parameter(&"zoom", 0.16 / scale_in_room)
	_lamp.light_color = mode.lamp_light
	_lamp.light_energy = mode.energy


# --- Wasser und Sauberkeit -------------------------------------------------------------------------------------------

## Wie schnell sich das Wasser truebt: Filter und jede Pflanze helfen.
func _reckon_water() -> void:
	var plants := furnishing.placed.filter(func(piece: Furnishing.Placed) -> bool: return piece.data.category == ItemData.Category.PLANT).size()
	needs.steady_pace[&"water"] = (_filter.water_pace if _filter != null else 1.0) * maxf(1.0 - 0.06 * plants, 0.6)


func change_water() -> void:
	water.change()
	bubbles.blow(Vector3(size.x * 0.3, 0.3, 0), 14, 0.5)
	pet.react(&"happy", 4.0)


func _show_dirt() -> void:
	var dirt := 1.0 - smoothstep(10.0, 70.0, needs.value(&"cleanliness"))
	var murk := 1.0 - smoothstep(8.0, 65.0, needs.value(&"water"))
	_gravel.show_dirt(dirt)
	water.show_quality(murk, dirt)


## Mit dem Schwamm in der Hand geht es um die Scheibe, mit leerer Hand um den Fisch dahinter.
func care_target(tool: ItemData, from: Vector3, direction: Vector3) -> Dictionary:
	if tool == null:
		return super(tool, from, direction)
	var box := AABB(Vector3(-size.x / 2.0, 0.0, -size.y / 2.0), Vector3(size.x, water.depth + 0.25, size.y))
	var hit: Variant = null if box.has_point(from) else box.intersects_ray(from, direction)
	if hit == null:
		return {}
	var at := hit as Vector3
	var normal := Vector3.ZERO
	if absf(absf(at.x) - size.x / 2.0) < 0.01:
		normal.x = signf(at.x)
	elif absf(absf(at.z) - size.y / 2.0) < 0.01:
		normal.z = signf(at.z)
	else:
		return {}  # von oben ist kein Glas
	return {"position": at, "normal": normal, "zone": &"glass", "distance": from.distance_to(at)}


func comes_close_for_care() -> bool:
	return false


## Tippen ans Glas oder ins Wasser macht den Fisch neugierig.
func tapped(from: Vector3, direction: Vector3) -> bool:
	if not pet.touch(from, direction).is_empty():
		return false
	var box := AABB(Vector3(-size.x / 2.0, 0.0, -size.y / 2.0), Vector3(size.x, water.depth, size.y))
	var hit: Variant = box.intersects_ray(from, direction)
	if hit == null:
		return true
	if (hit as Vector3).y > water.depth - 0.02:
		water.ripple(Vector2(hit.x, hit.z))
	if care.is_asleep():
		care.wake()
	else:
		lure((hit as Vector3) + direction * 0.7)
	return true


## Lockt den Fisch an eine Stelle, die er sich ansehen soll.
func lure(at: Vector3) -> void:
	var look := brain.find(^"Investigate")
	look.ask(at)
	if brain.is_doing(^"Investigate"):
		brain._requested = look
		brain.interrupt()
	brain.request(^"Investigate")


# --- Leben im Becken -------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	super(delta)
	_clock += delta
	if pet.model == null or tank == null:
		return
	(PropLook.material(&"leaf") as ShaderMaterial).set_shader_parameter(&"fish", Vector4(pet.model.global_position.x, pet.model.global_position.y, pet.model.global_position.z, 0.9 * scale_in_room))
	while not _mouth_bubbles.is_empty() and _clock >= _mouth_bubbles[0]:
		_mouth_bubbles.pop_front()
		bubbles.blow(pet.mouth_position() + pet.model.basis.z * 0.08, 2, 0.04, 0.10)
	_filter_due -= delta
	if _filter != null and _filter.bubbles > 0.0 and _filter_due <= 0.0:
		_filter_due = 1.0 / _filter.bubbles
		var out := _tech[&"aquarium_filter"].position
		bubbles.blow(Vector3(out.x, water.depth - 0.75, out.z + 0.42), 1, 0.1, 0.045)
	_stone_due -= delta
	if _stone_due <= 0.0:
		_stone_due = 0.09
		for stone in furnishing.with_role(&"bubbler"):
			bubbles.blow(Vector3(stone.spot.x, 0.25, stone.spot.y), 1, 0.09, 0.10)
	_chest_due -= delta
	if _chest_due <= 0.0:
		_chest_due = randf_range(5.0, 11.0)
		var chest := furnishing.find(&"deco_chest")
		if chest != null:
			bubbles.blow(Vector3(chest.spot.x, 0.7, chest.spot.y), 7, 0.22, 0.09)


func _on_furniture_changed() -> void:
	map.set_obstacles(furnishing.obstacles(), furnishing.gates())
	if brain.current != null:
		if pet.walker.is_busy():
			brain.interrupt()
		var open := (map as WaterMap).nearest_open(pet.model.position)
		if open.distance_to(pet.model.position) > 0.4 and not brain.is_doing(^"Hide"):
			brain.interrupt()
			lure(open)
	_reckon_water()
	furniture_changed.emit()


func to_save() -> Dictionary:
	var saved := super()
	saved["light"] = String(light)
	return saved


func from_save(saved: Dictionary) -> void:
	super(saved)
	show_light(StringName(str(saved.get("light", "day"))))
