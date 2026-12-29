class_name Outing
extends Node
## Laesst ein Tier in den Garten und wieder ins Haus, immer durch die Gartentuer. Jedes Tier, das hinaus darf
## (AnimalData.goes_out), bekommt so einen Knoten; ob es im Wohnzimmer selbst oder in einer eigenen Ecke wohnt, ist egal.
##
## Draussen bleibt fuer die Verhalten alles beim Alten: Sie fragen PetWorld nach Karte, Moebeln und Futter, und das sind
## dann eben die des Gartens. Wer eine eigene Ecke mit eigenen Metern hat, nimmt seine Meter mit (Enclosure.roams).

## Es ist jetzt woanders: durch die Tuer oder zurueck in seiner Ecke.
signal moved
## Nicht immer klappt es, etwa wenn etwas vor der Tuer steht.
signal said(text: String)
## Das Kind fuehrt es am Strick durch den Garten, es geht durchs Tor, oder es ist wieder daheim.
signal led_changed

## Dafuer bleibt es, wo es gerade ist.
const HERE_TOO: Array[StringName] = [&"Come", &"Enjoy", &"ChaseToy", &"WatchNeighbour"]
## Wer im Garten wohnt, tut das immer dort.
const AT_ITS_PLACE: Array[StringName] = [&"Eat", &"Drink", &"Beg", &"Sleep"]
## Fuer Kleinigkeiten wechselt es den Ort nicht.
const HOMEWARD := 0.2
const Activities := "res://game/world/activities/"

var home: PetHome
var garden: Garden
var room: Furnishing
var door: SwingDoor
## Groesse seiner Meter in der Welt.
var zoom := 1.0

## Wohnt im Garten (HabitatData.lives_outside) und kommt nur zu Besuch ins Haus.
var lives_outside := false
var is_outside := false
## Hat dort eine eigene Weide (Furnishing.areas) und verlaesst sie nur am Strick (Lead).
var is_fenced := false
var is_led := false:
	set(value):
		if value != is_led:
			is_led = value
			led_changed.emit()
## Hier soll es sein; der Wunsch des Kindes oder sein eigener.
var wants_out := false
## Das Kind schaut gerade in den anderen Bereich; dann muss es nicht den ganzen Weg bis zur Tuer warten.
var is_unseen: Callable = func() -> bool: return false
## Gerade nicht von selbst losgehen, etwa beim Einrichten.
var is_quiet: Callable = func() -> bool: return false
## Alle Tiere, die da sind.
var others: Callable = func() -> Array[PetHome]: return [] as Array[PetHome]

var map: RoomMap
var mirror: MirrorFurnishing
var feeding: GardenFeeding

var _home_feeding: FeedingPlace
var _hurry := false


func _init(new_home: PetHome, new_garden: Garden, living_room: Furnishing, new_door: SwingDoor) -> void:
	name = "Outing"
	home = new_home
	garden = new_garden
	room = living_room
	door = new_door


func _ready() -> void:
	lives_outside = home.animal.habitat.lives_outside
	zoom = (home as Enclosure).scale_in_room if home is Enclosure else 1.0
	is_fenced = garden.furnishing.areas.has(home.animal.habitat.id)
	var area: Rect2 = garden.furnishing.areas.get(home.animal.habitat.id, Rect2(-GardenLayout.SIZE / 2.0, GardenLayout.SIZE))
	map = RoomMap.new(area.size / zoom, home.animal.walk_radius, (Vector2(Garden.CENTER.x, Garden.CENTER.z) + area.get_center()) / zoom, RoomMap.CELL / zoom)
	mirror = MirrorFurnishing.new(garden.furnishing, zoom, home.animal.habitat.id)
	mirror.is_taken = _is_taken
	home.add_child(mirror)
	_home_feeding = home.feeding
	feeding = GardenFeeding.new(_home_feeding, mirror, map)
	feeding.is_fenced = is_fenced
	home.add_child(feeding)
	home.outing = self
	if garden.food.get(String(home.id)) is Dictionary:
		feeding.from_save(garden.food[String(home.id)])
	feeding.changed.connect(func() -> void: garden.food[String(home.id)] = feeding.to_save())
	home.brain.go_there = _right_place
	home.brain.too_far = func(activity: PetActivity) -> float: return HOMEWARD if is_outside and _place_for(activity) != is_outside and wants_out else 0.0
	garden.furnishing.changed.connect(_read)
	_read()
	# Auf der Weide gibt es weder Beete noch eine Tuer ins Haus
	for file: String in ["stroll", "smell_flowers", "lie_in_meadow", "watch_butterflies", "romp"] if not is_fenced else []:
		var activity: PetActivity = load(Activities + file + ".gd").new()
		activity.name = file.to_pascal_case()
		activity.set(&"outing", self)
		home.brain.add_activity(activity)
	if home.brain.get_node_or_null(^"ExploreTunnel") == null and not is_fenced:
		var tunnel: PetActivity = load("res://game/pet/activities/explore_tunnel.gd").new()
		tunnel.name = "ExploreTunnel"
		home.brain.add_activity(tunnel)
	for activity: PetActivity in home.brain.get_children():
		if activity is OutdoorActivity:
			activity.outing = self
	if lives_outside:
		wants_out = true
		_settle(true)
		var bed := mirror.find_role(&"bed")
		home.pet.place(map.nearest_free(map.origin + Vector2(randf_range(-3.0, 3.0), randf_range(0.0, 2.0)) if is_fenced else bed.beside(Vector2(0, 2.2)) if bed != null else Vector2(Garden.CENTER.x + 5.0, Garden.CENTER.z + 3.0) / zoom), 0.2)


## Liegt dieser Ort der Welt dort, wo es sich draussen frei bewegt?
func covers(at: Vector3) -> bool:
	return Rect2(map.origin - map.size / 2.0, map.size).has_point(Vector2(at.x, at.z) / zoom)


func _is_taken(bed: Furnishing.Placed) -> bool:
	for other: PetHome in others.call():
		if other == home or not other.is_outside():
			continue
		var walker := other.pet.walker
		if (walker.goal() if walker.is_busy() else other.pet.spot()).distance_to(bed.spot * zoom / other.outing.zoom) * other.outing.zoom < 0.7:
			return true
	return false


## Der Garten wurde umgeraeumt.
func _read() -> void:
	mirror.read(Garden.CENTER)
	map.set_obstacles(mirror.obstacles(), mirror.gates())
	feeding.rebuild()
	if not is_outside or home.brain.current == null or is_led:
		return
	var walker := home.pet.walker
	if not walker.is_perched() and not map.is_free(home.pet.spot()) and map.door_of(home.pet.spot()) == Vector2.INF:
		home.pet.place(map.nearest_free(home.pet.spot()), home.pet.model.rotation.y)
		home.brain.interrupt()
	elif walker.is_busy():
		home.brain.interrupt()


## Schickt es hinaus oder ruft es herein.
func send(out: bool) -> void:
	if is_fenced:
		return
	wants_out = out
	_hurry = true
	(home.brain.find(^"Stroll")).stay_put()
	var next := ^"VisitPlayer"
	home.brain.find(next).ask()
	if home.brain.is_doing(next):
		home.brain._requested = home.brain.find(next)
		home.brain.interrupt()
	else:
		home.brain.request(next)


## Ist es schon auf dem Weg dorthin, wo es hinsoll?
func is_on_its_way() -> bool:
	return wants_out != is_outside


## Bodenhoehe draussen: Wiese, Huegel, Bett und Huette.
func _ground(at: Vector3) -> float:
	return Garden.height_at(Vector2(at.x, at.z) * zoom) / zoom + home.world.ground_height(at)


## Unterwegs im Zimmer: Seine Ecke ist ein kleines Podest.
func _room_ground(at: Vector3) -> float:
	var piece := (home as Enclosure).piece_in_room()
	return (home as Enclosure).floor_height / zoom if RoomMap._distance_to_box(Vector2(at.x, at.z) * zoom, piece.spot, piece.data.footprint, piece.yaw) <= 0.0 else 0.0


# --- wo gehoert ein Verhalten hin ------------------------------------------------------------------------------------

func _place_for(activity: PetActivity) -> bool:
	if is_fenced:
		return true
	if activity is Meet:
		return activity.meeting.outdoors if activity.meeting != null else is_outside
	if lives_outside and (activity.name in AT_ITS_PLACE or activity is OutdoorActivity):
		return true
	if activity.name in HERE_TOO and not (activity.name == &"WatchNeighbour" and is_on_its_way()):
		return is_outside
	if not wants_out:
		return false
	if activity.name in [&"Eat", &"Beg"]:
		return feeding.has_bowl()
	return true


func _right_place(activity: PetActivity) -> bool:
	var roams := _is_between()
	if activity.name == &"Enjoy" and not roams:
		return true
	var out := _place_for(activity)
	if out == is_outside and not roams:
		return true
	if lives_outside and out:
		# Nach Hause, und da bleibt es dann
		wants_out = true
	var ok := await _go_out() if out else await _go_in()
	_hurry = false
	return ok and not activity.cancelled


## Aus seiner Ecke heraus, aber noch nicht im Garten?
func _is_between() -> bool:
	return home is Enclosure and (home as Enclosure).roams and not is_outside


## Wer mitten im Lauf gerufen wird, haelt manchmal daneben an; dann geht es das letzte Stueck noch einmal los.
func _walk(to: Vector2, facing := NAN, exact := false, straight := false) -> bool:
	for i in 3:
		await _walk_once(to, facing, exact, straight)
		if home.brain.current.cancelled:
			return false
		if home.pet.spot().distance_to(to) < 0.6:
			return true
	return false


func _walk_once(to: Vector2, facing: float, exact: bool, straight: bool) -> void:
	var walker := home.pet.walker
	walker.go(to, facing, exact, _hurry, straight)
	while walker.is_busy():
		await home.brain.ticked
		if is_unseen.call() and walker.is_busy() and not (walker is PetClimber and (walker as PetClimber).is_leaping()):
			walker.stop()
			# Erst zum Stehen kommen, sonst laeuft der Bremsweg am neuen Ort weiter
			var patience := 2.0
			while patience > 0.0 and home.pet.life.player.current_animation != &"idle":
				patience -= await home.brain.ticked
			home.pet.place(to, facing if not is_nan(facing) else home.pet.model.rotation.y)


func _go_out() -> bool:
	if home is Enclosure and not _is_between() and not await _step_off():
		return false
	var indoors := home.pet.walker.room
	if not indoors.connects(home.pet.spot(), Garden.HERE / zoom):
		wants_out = false
		said.emit("Vor der Gartentür steht etwas. %s kommt nicht hinaus." % home.pet_name)
		return false
	if not await _walk(Garden.HERE / zoom, PI, true):
		return false
	await _pass(indoors, true)
	_settle(true)
	door.release(self)
	moved.emit()
	return true


func _go_in() -> bool:
	if is_outside:
		if not await _walk(Garden.THERE / zoom, 0.0, true):
			return false
		var indoors := home.map if not home is Enclosure else _room_map()
		await _pass(indoors, false)
		_settle(false)
		door.release(self)
		moved.emit()
	if _is_between():
		return await _step_on()
	return true


## Durch die Tuer. Das bringt es immer zu Ende; mitten darin bleibt niemand stehen.
func _pass(indoors: RoomMap, out: bool) -> void:
	door.hold(self)
	while not door.is_open():
		await home.brain.ticked
	var walker := home.pet.walker
	walker.room = WorldMap.new([indoors, map] as Array[RoomMap], [Doorway.new(0, 1, Garden.HERE / zoom, Garden.THERE / zoom)] as Array[Doorway])
	var goal := (Garden.THERE if out else Garden.HERE) / zoom
	for i in 4:
		walker.go(goal, NAN, false, true, true)
		await walker.finished
		if home.pet.spot().distance_to(goal) < 0.6 / zoom:
			return
		await home.brain.ticked
	home.pet.place(goal, home.pet.model.rotation.y)


## Karte, Moebel und Futter des Ortes, an dem es jetzt ist.
func _settle(out: bool) -> void:
	is_outside = out
	var world := home.world
	var climber := home.pet.walker as PetClimber
	if out:
		world.map = map
		world.furnishing = mirror
		world.feeding = feeding
		world.in_view = _in_view
		home.pet.walker.ground = _ground
		if climber != null:
			climber.pieces = func() -> Array[Furnishing.Placed]: return mirror.placed
	else:
		world.furnishing = home.furnishing
		world.feeding = _home_feeding
		world.in_view = Callable()
		world.map = _room_map() if home is Enclosure else home.map
		home.pet.walker.ground = _room_ground if home is Enclosure else world.ground_height
		if climber != null:
			climber.pieces = func() -> Array[Furnishing.Placed]: return [] as Array[Furnishing.Placed]
	home.pet.walker.room = world.map


## Draussen steht die Kamera weiter weg: ein Platz auf der Wiese im unteren Drittel des Bildes, nicht vor dem Haus.
func _in_view() -> Vector2:
	var camera := home.world.camera
	var down := clampf(-camera.global_rotation.x + deg_to_rad(camera.fov * 0.5 - 8.0), 0.12, 1.4)
	var way := -camera.global_basis.z
	var at := camera.global_position + Vector3(way.x, 0, way.z).normalized() * maxf(3.4, camera.global_position.y / tan(down))
	if is_fenced:
		# Dort steht die Kamera meist im Garten und schaut ueber den Zaun
		return map.keep_inside(Vector2(at.x, minf(at.z, map.origin.y + map.size.y * 0.5 - 2.2)))
	return Vector2(clampf(at.x, -8.0, 8.0), clampf(at.z, Garden.CENTER.z - 6.0, Garden.CENTER.z + 3.6)) / zoom


# --- aus der eigenen Ecke und zurueck --------------------------------------------------------------------------------

func _room_map() -> RoomMap:
	var out := RoomMap.new(room.room_size / zoom, home.animal.walk_radius, Vector2.ZERO, RoomMap.CELL / zoom)
	out.set_obstacles(room.obstacles().map(func(box: Array) -> Array:
		return [box[0] / zoom, box[1] / zoom, box[2]] + box.slice(3).map(func(high: float) -> float: return high / zoom)))
	return out


## Wo es seine Ecke verlaesst: [Stelle am Rand, in ihren Metern; Stelle davor, in seinen Metern draussen]; leer = zugestellt.
func _edge(indoors: RoomMap) -> Array:
	var piece := (home as Enclosure).piece_in_room()
	var half := piece.data.footprint / 2.0
	var best := []
	var least := INF
	for way: Vector2 in [Vector2(0, 1), Vector2(1, 0), Vector2(-1, 0), Vector2(0, -1)]:
		for shift: float in [0.0, 0.5, -0.5]:
			var along := Vector2(way.y, way.x) * shift
			var outer := piece.beside((way + along) * half + way * 0.3) / zoom
			var inner_world := piece.beside((way + along) * half - way * 0.3)
			var inner := (home as Enclosure).corner_frame().affine_inverse() * Vector3(inner_world.x, (home as Enclosure).floor_height, inner_world.y)
			var spot := Vector2(inner.x, inner.z)
			var far := outer.distance_to(Garden.HERE / zoom) + spot.distance_to(Vector2.ZERO) * 0.2
			# Steht am Rand etwas, geht es gleich daneben los
			spot = home.map.nearest_free(spot)
			if far < least and spot.distance_to(Vector2(inner.x, inner.z)) < 1.4 and indoors.connects(outer, Garden.HERE / zoom):
				least = far
				best = [spot, outer]
	return best


func _step_off() -> bool:
	var indoors := _room_map()
	var edge := _edge(indoors)
	if edge.is_empty():
		wants_out = false
		said.emit("Rund um die Ecke ist kein Platz. %s kommt nicht heraus." % home.pet_name)
		return false
	if not await _walk(edge[0]):
		return false
	(home as Enclosure).set_roaming(true)
	_settle(false)
	return await _walk(edge[1], NAN, false, true)


func _step_on() -> bool:
	var indoors := _room_map()
	home.pet.walker.room = indoors
	home.world.map = indoors
	var edge := _edge(indoors)
	if edge.is_empty():
		# Ganz zugestellt: Es schluepft trotzdem in seine Ecke
		_be_home(home.map.nearest_free(Vector2.ZERO))
		return true
	if not await _walk(edge[1]):
		return false
	var corner := (home as Enclosure).corner_frame()
	var inner := corner * Vector3(edge[0].x, 0.0, edge[0].y) / zoom
	if not await _walk(Vector2(inner.x, inner.z), NAN, false, true):
		return false
	_be_home(Vector2.INF)
	return true


func _be_home(at: Vector2) -> void:
	var corner := home as Enclosure
	corner.set_roaming(false)
	home.world.map = home.map
	home.pet.walker.room = home.map
	home.pet.walker.ground = home.world.ground_height
	var climber := home.pet.walker as PetClimber
	if climber != null:
		climber.pieces = func() -> Array[Furnishing.Placed]: return home.furnishing.placed
	if at == Vector2.INF:
		at = home.pet.spot()
	if not home.map.is_free(at):
		home.pet.place(home.map.nearest_free(at), home.pet.model.rotation.y)
	moved.emit()
