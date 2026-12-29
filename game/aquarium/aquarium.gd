class_name Aquarium
extends Enclosure
## Das Aquarium als Zuhause: Becken in vier Groessen, Wasser, Bodengrund, Technik und Licht. Welche Fischart darin
## lebt, steht wie bei jedem Tier in AnimalData. Weitere Fische ziehen als TankMate dazu, wenn sie zueinander passen.

## Ein Fisch im Becken wurde angetippt, den man gerade nicht besucht.
signal fish_tapped(home: PetHome)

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

@export var bubbles: Bubbles
@export var water: WaterBody

var tank: TankData:
	get: return housing as TankData
var light: StringName = &"day"

var _gravel := GravelBed.new()
var _lamp := OmniLight3D.new()
var _tech: Dictionary[StringName, Node3D] = {}
var _filter: TechData
var _glow := ShaderMaterial.new()
var _filter_due := 0.0
var _stone_due := 0.0
var _chest_due := 6.0
var _wand_due := 0.0
## Blasen aus dem Maul, die noch kommen: [Zeitpunkt, Fisch].
var _mouth_bubbles: Array[Array] = []
## Fische, die beim Besitzer des Beckens eingezogen sind.
var _mates: Array[TankMate] = []
## In diesem Becken weichen die Pflanzen gerade einem Fisch aus (sie teilen sich ein Material).
static var _stirs_leaves: Aquarium
var _wipe_quiet := 0.0
var _clock := 0.0


func connect_parts(camera: Camera3D) -> void:
	add_child(_gravel)
	add_child(_lamp)
	_lamp.shadow_enabled = false
	_lamp.light_specular = 0.4
	super(camera)
	_glow.shader = preload("res://game/aquarium/caustics_glow.gdshader")
	_glow.set_shader_parameter(&"caustics", preload("res://game/aquarium/caustics.png"))
	_dress(pet)
	feeding_place().splashed.connect(func(at: Vector2) -> void: water.ripple(at))
	needs.changed.connect(func(need: StringName, _value: float) -> void:
		if need == &"water":
			_show_dirt())
	show_light(light)


func feeding_place() -> FishFeeding:
	return feeding as FishFeeding


func _make_map() -> RoomMap:
	return map_for(animal)


## Das Becken mit den Augen dieser Fischart.
func map_for(kind: AnimalData) -> WaterMap:
	var own := WaterMap.new(size, water.depth, kind.walk_radius).suit(kind)
	own.set_obstacles(furnishing.obstacles(), furnishing.gates())
	return own


# --- Mitbewohner -----------------------------------------------------------------------------------------------------

func inmates() -> Array[PetHome]:
	var all: Array[PetHome] = [self]
	all.append_array(_mates)
	return all


## Belegter Platz (siehe TankData.room_for).
func space_used() -> int:
	return inmates().reduce(func(sum: int, fish: PetHome) -> int: return sum + fish.animal.tank_space, 0)


## Was gegen einen neuen Fisch in diesem Becken spricht, als Satz fuer das Kind; leer = er darf einziehen.
func objection(newcomer: AnimalData) -> String:
	if newcomer.lives_alone:
		return "Ein %s braucht ein Aquarium ganz für sich." % newcomer.title
	for fish in inmates():
		if fish.animal.lives_alone:
			return "%s lebt lieber allein. Andere Fische passen nicht dazu." % fish.pet_name
	if space_used() + newcomer.tank_space > tank.room_for:
		return "Im Aquarium ist es schon voll. Ein größeres Aquarium hat mehr Platz."
	return ""


## Haben in dieser Groesse alle Platz?
func holds_all(other: TankData) -> bool:
	return space_used() <= other.room_for


## Ein Fisch zieht ein.
func take_in(mate: TankMate) -> void:
	_mates.append(mate)
	_dress(mate.pet)
	feeding_place().eaters = inmates().size()
	_reckon_schools()


## Schwarmfische sind unter ihresgleichen zufriedener.
func _reckon_schools() -> void:
	for fish in inmates():
		if fish.animal.school_from > 0:
			var fellows := inmates().filter(func(other: PetHome) -> bool: return other.animal == fish.animal).size()
			fish.needs.steady_pace[&"joy"] = 0.6 if fellows >= fish.animal.school_from else 1.0


## Lichtspiel auf dem Ruecken und Blasen aus dem Maul.
func _dress(fish: Pet) -> void:
	for mesh in fish.skeleton.find_children("*_body", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).material_overlay = _glow
	fish.life.player.animation_started.connect(func(clip: StringName) -> void:
		if clip == &"bubbles":
			for at: float in [0.55, 0.95, 1.35, 1.75]:
				_mouth_bubbles.append([_clock + at, fish]))


## Fische weichen einander sanft aus, statt ineinander zu schwimmen.
func _keep_apart(delta: float) -> void:
	var fish := inmates()
	for i in fish.size():
		for k in i:
			var one := fish[i].pet.model
			var two := fish[k].pet.model
			var way := one.position - two.position
			var room := (fish[i].animal.walk_radius + fish[k].animal.walk_radius) * 0.95
			# Uebereinander reicht weniger Abstand
			var gap := Vector3(way.x, way.y * 1.5, way.z).length()
			if gap >= room:
				continue
			var push := way / maxf(way.length(), 0.01) if way.length() > 0.02 else Vector3.RIGHT
			push.y *= 0.4
			var step := push * (1.0 - gap / room) * delta * 2.0
			var share := float(fish[i].animal.tank_space) / (fish[i].animal.tank_space + fish[k].animal.tank_space)
			one.position += step * (1.0 - share)
			two.position -= step * share


func _measure() -> void:
	super()
	floor_height += GROUND
	water.depth = (tank.inside.y * FILLED - GROUND) / scale_in_room


## Alles auf die Beckengroesse einstellen.
func _use_size() -> void:
	super()
	water.fill(size, water.depth, GravelBed.THICK)
	bubbles.surface = water.depth
	furnishing.float_height = water.depth
	feeding_place().use_map(map as WaterMap)
	_lamp.position = Vector3(0, water.depth + 0.5, -tank.lamp_back / scale_in_room)
	# Reichweite gilt in der Welt
	_lamp.omni_range = maxf(tank.inside.x, tank.inside.y) * 1.25
	if _bedding != null:
		_gravel.lay(_bedding as GravelData, size)
	_place_tech()
	for mate in _mates:
		mate.fit()


func use_housing(new_housing: HousingData) -> void:
	if new_housing != housing and not holds_all(new_housing as TankData):
		care.said.emit("Darin hätten nicht alle Fische Platz.")
		care.inventory.equip(housing)
		return
	super(new_housing)


func use(item: ItemData) -> void:
	if item is TechData:
		use_tech(item)
	else:
		super(item)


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
	for fish in inmates():
		fish.pet.react(&"happy", 4.0)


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
	return tapped_by(self, from, direction)


## visited = der Fisch, den man gerade besucht.
func tapped_by(visited: PetHome, from: Vector3, direction: Vector3) -> bool:
	var nearest: PetHome = null
	var distance := INF
	for fish in inmates():
		var touched := fish.pet.touch(from, direction)
		if not touched.is_empty() and touched.distance < distance:
			nearest = fish
			distance = touched.distance
	if nearest == visited:
		return false
	if nearest != null:
		fish_tapped.emit(nearest)
		return true
	var box := AABB(Vector3(-size.x / 2.0, 0.0, -size.y / 2.0), Vector3(size.x, water.depth, size.y))
	var hit: Variant = box.intersects_ray(from, direction)
	if hit == null:
		return true
	if (hit as Vector3).y > water.depth - 0.02:
		water.ripple(Vector2(hit.x, hit.z))
	if visited.care.is_asleep():
		visited.care.wake()
	else:
		lure((hit as Vector3) + direction * 0.7, visited)
	return true


## Lockt einen Fisch an eine Stelle, die er sich ansehen soll.
static func lure(at: Vector3, fish: PetHome) -> void:
	var look := fish.brain.find(^"Investigate")
	look.ask(at)
	if fish.brain.is_doing(^"Investigate"):
		fish.brain._requested = look
		fish.brain.interrupt()
	fish.brain.request(^"Investigate")


## Aus dem Blasenstab des Kindes steigen grosse, langsame Blasen auf, die Fische zerplatzen lassen.
func blow_from(at: Vector3, per_second: float, delta: float) -> void:
	_wand_due -= delta * per_second
	if _wand_due <= 0.0:
		_wand_due = randf_range(0.7, 1.3)
		bubbles.blow(at, 1, 0.14, 0.33, randf_range(0.34, 0.48))


# --- Leben im Becken -------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	super(delta)
	_clock += delta
	if pet.model == null or tank == null:
		return
	var seen := inmates().filter(func(fish: PetHome) -> bool: return fish.is_visited)
	if not seen.is_empty() or not is_instance_valid(_stirs_leaves):
		_stirs_leaves = self
	if _stirs_leaves == self:
		var at: Vector3 = (seen[0] if not seen.is_empty() else self).pet.model.global_position
		(PropLook.material(&"leaf") as ShaderMaterial).set_shader_parameter(&"fish", Vector4(at.x, at.y, at.z, 0.9 * scale_in_room))
	if not _mates.is_empty():
		_keep_apart(delta)
	for puff: Array in _mouth_bubbles.filter(func(entry: Array) -> bool: return _clock >= entry[0]):
		_mouth_bubbles.erase(puff)
		bubbles.blow(puff[1].mouth_position() + puff[1].model.basis.z * 0.08, 2, 0.04, 0.10)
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
	make_way(self)
	_reckon_water()
	furniture_changed.emit()


## Es wurde umgeraeumt: Ein Fisch, der jetzt mitten in etwas steckt, schwimmt heraus.
static func make_way(fish: PetHome) -> void:
	fish.map.set_obstacles(fish.furnishing.obstacles(), fish.furnishing.gates())
	if fish.brain.current == null:
		return
	if fish.pet.walker.is_busy():
		fish.brain.interrupt()
	var here := fish.pet.model.position
	var open := (fish.map as WaterMap).nearest_open(here)
	if open.distance_to(here) > 0.4 and not fish.brain.is_doing(^"Hide"):
		fish.brain.interrupt()
		lure(open, fish)


func to_save() -> Dictionary:
	var saved := super()
	saved["light"] = String(light)
	return saved


func from_save(saved: Dictionary) -> void:
	super(saved)
	show_light(StringName(str(saved.get("light", "day"))))
