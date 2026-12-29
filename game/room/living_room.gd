class_name LivingRoom
extends Node3D
## Setzt das Wohnzimmer zusammen: verbindet Spielstand, Raum, Tiere und Oberflaeche. Die Teile kennen einander nur
## ueber ihre Exporte; Spielregeln stehen hier keine.

## Ein anderes Tier wird besucht.
signal visited(home: PetHome)

## Einrichtung beim ersten Start: id, x, z, Drehung in Grad.
const START_ROOM := [
	# Sitzecke unter dem Fenster
	["sofa", -3.0, -4.72, 0.0], ["lamp", -0.7, -5.05, 0.0], ["plant", -6.95, -4.95, 0.0], ["rug_round", -2.9, -1.75, 0.0], ["armchair", -5.75, -2.75, 62.0],
	# Regal neben der Gartentuer, Kommode an der linken Wand
	["shelf", 0.45, -5.18, 0.0], ["dresser", -6.98, -0.75, 90.0],
	# Fuchsecke an der rechten Wand
	["bed_basic", 6.4, -1.75, -90.0], ["food_mat", 6.95, 0.35, -90.0],
	# Spielflaeche in der Mitte
	["rug_meadow", 1.7, 1.5, 0.0], ["rug_long", 2.75, -3.6, 0.0], ["table", -3.0, -3.05, 0.0], ["plant", 6.95, 4.95, 0.0],
]

@export var state: GameState
## Das Tier, das im Wohnzimmer selbst lebt.
@export var home: PetHome
@export var shell: RoomShell
@export var rig: FollowCamera
@export var hud: Hud
@export var sounds: RoomSounds
@export var see_through: SeeThrough
@export var friends: Meetings
## Abteilungen im Shop.
@export var habitats: Array[HabitatData] = []
## Nach Namen fragen; Pruefungen schalten es ab.
@export var asks_names := true

## Alle Tiere, die da sind; das erste wohnt im Wohnzimmer.
var homes: Array[PetHome] = []
var current: PetHome

# Kurze Wege zu den Teilen des Wohnzimmers
var world: PetWorld:
	get: return home.world
var pet: Pet:
	get: return home.pet
var brain: PetBrain:
	get: return home.brain
var furnishing: Furnishing:
	get: return home.furnishing
var feeding: FeedingPlace:
	get: return home.feeding
var toys: ToyBox:
	get: return home.toys
var care: Care:
	get: return home.care

@onready var _key_light: DirectionalLight3D = $Lights/KeyLight


func _ready() -> void:
	if OS.has_feature("mobile"):
		_ease_for_phones()
	home.size = shell.size
	furnishing.ceiling = shell.HEIGHT - 0.04
	furnishing.on_walls = shell.taken
	home.connect_parts(rig.camera)
	state.homes.append(home)
	state.parts.merge({"furniture": furnishing, "feeding": feeding, "toys": toys, "sounds": sounds, "friends": friends.relationships})
	state.shop.hindrance = _hindrance
	hud.panel.habitats = habitats
	hud.friends.meeting_wanted.connect(_bring_together)
	friends.is_quiet = func() -> bool: return hud.decorator.active
	friends.relationships.changed.connect(state.save_soon.unbind(2))
	friends.relationships.stage_reached.connect(_on_stage_reached)
	sounds.voiced.connect(friends.heard)
	state.upgrade = _upgrade
	state.load_game()
	home.profile = state.book.first_of(home.animal.id, home.animal.nickname)
	if furnishing.placed.is_empty():
		for entry: Array in START_ROOM:
			var data: FurnitureData = Catalog.find(StringName(entry[0]))
			if state.inventory.count(data.id) == 0:
				state.inventory.add(data.id)
			furnishing.place(data, Vector2(entry[1], entry[2]), deg_to_rad(entry[3]), false)
	for surface in [shell.wallpaper, shell.flooring]:
		if not state.inventory.owns(surface.id):
			state.inventory.add(surface.id)
		if state.inventory.equipped(surface.slot) == null:
			state.inventory.equip(surface)
		shell.use(state.inventory.equipped(surface.slot) as SurfaceData)
	state.inventory.equipped_changed.connect(func(_slot: StringName, item: ItemData) -> void: shell.use(item as SurfaceData))
	sounds.mode_changed.connect(state.save_soon.unbind(1))
	feeding.rebuild()
	pet.wear_collar(state.inventory.equipped(&"collar"))
	pet.place(home.map.nearest_free(Vector2(-1.2, -0.6)), deg_to_rad(20.0))
	hud.hand.enclosure_tapped.connect(func(piece: Furnishing.Placed) -> void:
		for other in homes:
			if other is Enclosure and other.piece_in_room() == piece:
				if other == current and other.is_away():
					(other as Aviary).call_home()
				visit(other))
	hud.visit_wanted.connect(visit)
	_move_in(home)
	visit(home)
	rig.snap()
	for item in Catalog.in_category(ItemData.Category.PET, ItemPanel.PETS):
		if not item.for_sale and not state.inventory.owns(item.id):
			state.inventory.add(item.id)
		if state.inventory.owns(item.id):
			_unlock(item as PetItemData)
	state.shop.bought.connect(_on_bought)
	if asks_names:
		for other in homes:
			if not other.profile.named:
				hud.names.ask(other.profile, other.animal)
	if hud.names.visible:
		hud.names.finished.connect(_greet, CONNECT_ONE_SHOT)
	else:
		_greet()


## Alte Spielstaende: Das Zimmer war kleiner.
func _upgrade(saved: Dictionary) -> Dictionary:
	var housing := {}
	for habitat in habitats:
		if habitat.scene_path != "":
			housing[(Catalog.find(habitat.piece) as FurnitureData).role] = [habitat.piece_near, habitat.piece_turn]
	return SaveMigration.upgrade(saved, shell.size, START_ROOM, housing)


func _process(_delta: float) -> void:
	# Schatten reichen immer so weit, wie die Kamera gerade blickt
	var reach := maxf(rig.view.shadow_distance, snappedf(rig.camera.position.z * 1.3 + 2.0, 1.0)) if rig.view == rig.room_view else rig.view.shadow_distance
	if not is_equal_approx(_key_light.directional_shadow_max_distance, reach):
		_key_light.directional_shadow_max_distance = reach


## Zeigt ein anderes Tier: Kamera, Hand, Einrichten, Toene und Oberflaeche wenden sich ihm zu.
func visit(wanted: PetHome) -> void:
	if wanted == current:
		return
	current = wanted
	state.visited = current
	sounds.visited = current
	hud.use_home(current)
	hud.hand.use_home(current)
	hud.decorator.use_home(current)
	see_through.pet = current.pet
	see_through.enclosure = current as Enclosure
	if current.is_enclosure():
		rig.enter(current)
	else:
		rig.target = current.pet.model
		rig.leave()
	if current.animal.nocturnal and not current.world.is_dusk_or_night():
		hud.say("Tagsüber döst %s gern. Am Abend geht es richtig los!" % current.pet_name, 5.0)
	visited.emit(current)


## Das Zuhause eines Tieres, null, wenn es noch nicht da ist.
func home_of(animal: StringName) -> PetHome:
	for other in homes:
		if other.animal.id == animal:
			return other
	return null


## Ab hier gehoert ein Tier dazu.
func _move_in(new_home: PetHome) -> void:
	homes.append(new_home)
	hud.panel.furnishings[new_home.animal.habitat.id] = new_home.furnishing
	new_home.furniture_changed.connect(state.save_soon)
	new_home.bond.grew.connect(state.save_soon.unbind(1))
	hud.add_home(new_home)
	sounds.listen_to(new_home)
	friends.add_home(new_home)
	new_home.brain.start()


## Baut das Gehege eines gekauften Tieres auf und holt seinen Spielstand.
func _unlock(item: PetItemData) -> PetHome:
	var animal := item.animal()
	if home_of(animal.id) != null:
		return home_of(animal.id)
	var habitat := animal.habitat
	_place_enclosure(habitat)
	var enclosure: Enclosure = (load(habitat.scene_path) as PackedScene).instantiate()
	enclosure.prepare(animal, state)
	enclosure.stands_in = furnishing
	add_child(enclosure)
	enclosure.connect_parts(rig.camera)
	if not state.adopt(enclosure):
		for id in habitat.start_items:
			if not state.inventory.owns(id):
				state.inventory.add(id, habitat.start_items[id])
		for id in habitat.start_equipped:
			state.inventory.equip(Catalog.find(id))
	for id in habitat.start_equipped:
		if state.inventory.equipped(Catalog.find(id).slot) != null:
			enclosure.use(state.inventory.equipped(Catalog.find(id).slot))
	if enclosure.furnishing.placed.is_empty():
		enclosure.furnish()
	state.inventory.equipped_changed.connect(func(_slot: StringName, equipped: ItemData) -> void:
		if equipped != null and equipped.fits_habitat(habitat.id):
			enclosure.use(equipped))
	enclosure.view_changed.connect(func() -> void:
		if current == enclosure:
			rig.enter(enclosure))
	if enclosure is Aviary:
		(enclosure as Aviary).stays_in = func() -> bool: return hud.decorator.active and current == enclosure
	enclosure.pet.place(enclosure.map.nearest_free(Vector2(0, 0.3)), 0.2)
	_move_in(enclosure)
	return enclosure


## Stellt das Gehege ins Wohnzimmer, falls es dort noch nicht steht.
func _place_enclosure(habitat: HabitatData) -> void:
	if habitat.find_piece(furnishing) != null:
		return
	var piece: FurnitureData = Catalog.find(habitat.piece)
	if not state.inventory.owns(piece.id):
		state.inventory.add(piece.id)
	var space := _space_for(habitat)
	if space.is_empty():
		# Nur bei einem beschaedigten Spielstand: lieber eng als gar nicht
		space = [furnishing.clamp_to_room(piece, habitat.piece_near, deg_to_rad(habitat.piece_turn)), deg_to_rad(habitat.piece_turn)]
	furnishing.place(piece, space[0], space[1], false)


## Freier Platz fuers Gehege als [Ort, Drehung], sonst leer.
func _space_for(habitat: HabitatData) -> Array:
	var piece: FurnitureData = Catalog.find(habitat.piece)
	var turn := deg_to_rad(habitat.piece_turn)
	for yaw: float in [turn, turn + PI / 2]:
		var spot := furnishing.find_space(piece, habitat.piece_near, yaw)
		if not is_nan(spot.x):
			return [spot, yaw]
	return []


## Was einem Kauf im Weg steht, als Satz fuer das Kind.
func _hindrance(item: ItemData) -> String:
	if item is PetItemData:
		var habitat: HabitatData = item.animal().habitat
		if habitat.find_piece(furnishing) == null and _space_for(habitat).is_empty():
			return habitat.word(&"no_space")
	elif not homes.any(func(other: PetHome) -> bool: return item.fits_habitat(other.animal.habitat.id)):
		return "Dafür brauchst du erst das passende Tier aus dem Tier-Shop."
	elif item.made_for != &"" and not homes.any(func(other: PetHome) -> bool: return other.animal.habitat.id == item.made_for):
		return "Dafür brauchst du erst das passende Tier aus dem Tier-Shop."
	elif item is HousingData:
		for other in homes:
			if other is Enclosure and item.fits_habitat(other.animal.habitat.id) and not other.has_space_for(item):
				return other.animal.habitat.word(&"no_space")
	return ""


func _on_bought(item: ItemData) -> void:
	if item is PetItemData:
		var new_home := _unlock(item)
		visit(new_home)
		new_home.pet.react(&"curious", 5.0)
		new_home.effects.sparkle(&"heart", new_home.pet.head_position() + Vector3.UP * 0.3, 6)
		state.save_now()
		var welcome := func() -> void: hud.say("Das ist %s. Willkommen im neuen Zuhause!" % new_home.pet_name, 6.0)
		if asks_names and not new_home.profile.named:
			hud.names.ask(new_home.profile, new_home.animal)
			hud.names.finished.connect(func() -> void:
				state.save_now()
				welcome.call(), CONNECT_ONE_SHOT)
		else:
			welcome.call()


## Das Kind moechte, dass zwei Tiere sich besuchen; die Kamera zeigt beide.
func _bring_together(a: StringName, b: StringName) -> void:
	var hindered := friends.bring_together(a, b)
	if hindered != "":
		hud.say(hindered, 4.0)
		return
	var meeting := friends.current
	visit(home)
	var ends := [meeting.a, meeting.b].map(func(one: PetHome) -> Vector3:
		return one.pet.model.global_position if one.is_enclosure() else one.to_global(one.meeting_point(meeting.partner(one))))
	rig.show_both(ends[0], ends[1])
	hud.say(meeting.text(), 6.0)
	await meeting.ended
	if current == home and rig.free:
		rig.reset_view()


func _on_stage_reached(a: StringName, b: StringName, stage: Relationships.Stage) -> void:
	var one := friends.home_of(a)
	var two := friends.home_of(b)
	for each: PetHome in [one, two]:
		each.effects.sparkle(&"heart", each.pet.head_position() + Vector3.UP * 0.3, 5)
	hud.say(["", "%s und %s sind neugierig aufeinander.", "%s und %s kennen sich jetzt.", "%s und %s vertrauen einander.", "%s und %s sind gute Freunde geworden!"][stage] % [one.pet_name, two.pet_name], 5.0)


## Auf Handys: hoechstens 1080 Punkte auf der kurzen Seite rechnen und ein Licht weniger.
func _ease_for_phones() -> void:
	var view := get_viewport()
	var short := minf(get_window().size.x, get_window().size.y)
	view.scaling_3d_scale = clampf(1080.0 / maxf(short, 1.0), 0.5, 1.0)
	$Lights/FillLight.visible = false
	_key_light.light_angular_distance = 0.0
	($WorldEnvironment as WorldEnvironment).environment.ambient_light_energy *= 1.12
	hud.show_frame_rate = true


func _greet() -> void:
	if state.is_new_game:
		hud.say("Das ist %s. Streichle das weiche Fell!" % care.pet_name, 6.0)
	else:
		care.call_to_player()
		if state.absence > 3600.0:
			hud.say("%s hat dich vermisst!" % care.pet_name, 5.0)


func decorator() -> Decorator:
	return hud.decorator


func hand() -> RoomHand:
	return hud.hand
