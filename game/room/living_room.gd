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
var loader := PetLoader.new()
## Damit fuehrt das Kind Spielzeug durchs Zimmer.
var guide := ToyGuide.new()
## Und so spielen die Tiere damit.
var play := PlayTime.new()
## Was dabei herauskommt: Taten, Muenzen, Tagesaufgaben.
var deeds := Deeds.new()
var coins := CoinBook.new()
var tasks := DailyTasks.new()
## Der Garten und der Weg dorthin.
var outdoors := Outdoors.new()

## Im LookEditor ausgesucht, fuer das Tier, das gerade gekauft wird.
var _wanted_look: Dictionary[StringName, StringName] = {}
## Erst wenn alle Gehege stehen, steht auch der Boden fuers Spielzeug fest.
var _is_complete := false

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
	_open_garden()
	state.parts.merge({"garden": outdoors.garden, "furniture": furnishing, "feeding": feeding, "toys": toys, "sounds": sounds, "friends": friends.relationships, "deeds": deeds, "coin_book": coins, "tasks": tasks})
	state.shop.hindrance = _hindrance
	state.shop.homes_for = _homes_for
	add_child(loader)
	guide.name = "ToyGuide"
	guide.toys = toys
	guide.camera = rig.camera
	add_child(guide)
	hud.use_guide(guide)
	play.name = "PlayTime"
	play.guide = guide
	play.toys = toys
	play.meetings = friends
	play.is_quiet = func() -> bool: return hud.decorator.active
	add_child(play)
	hud.use_play(play)
	guide.chosen.connect(func(item: ToyData) -> void:
		# Wer gerade doest, wird fuer sein eigenes Spielzeug wach
		if item != null and guide.toy.nest() != null and guide.toy.nest() == current.host() and current.care.is_asleep():
			current.care.wake())
	_keep_score()
	furnishing.changed.connect(_read_ground)
	toys.changed.connect(state.save_soon)
	hud.panel.fetch = _fetch
	hud.panel.habitats = habitats
	hud.panel.count_placed = _count_placed
	hud.decorator.count_placed = _count_placed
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
	outdoors.garden.furnish(state.inventory)
	hud.hand.enclosure_tapped.connect(func(piece: Furnishing.Placed) -> void:
		for other in homes:
			if other is Enclosure and other.piece_in_room() == piece:
				if current.host() == other.host():
					if current is Aviary and current.is_away():
						(current as Aviary).call_home()
					return
				visit(other)
				return)
	hud.visit_wanted.connect(visit)
	_move_in(home)
	visit(home)
	hud.use_outdoors(outdoors)
	rig.snap()
	var pets := Catalog.in_category(ItemData.Category.PET, ItemPanel.PETS)
	for item in pets:
		if not item.for_sale and not state.inventory.owns(item.id):
			state.inventory.add(item.id)
	# Wer in ein Aquarium mit einzieht, kommt nach dem, dem es gehoert
	for joins: bool in [false, true]:
		for item: PetItemData in pets:
			if state.inventory.owns(item.id) and (item.animal().joins != &"") == joins:
				for number in maxi(state.inventory.count(item.id), 1) if item.several else 1:
					_unlock(item, number)
	state.shop.bought.connect(_on_bought)
	_is_complete = true
	tasks.start()
	_read_ground()
	_read_garden()
	if asks_names:
		for other in homes:
			if not other.profile.named:
				hud.names.ask(other.profile, other.animal)
	if hud.names.visible:
		hud.names.finished.connect(_greet, CONNECT_ONE_SHOT)
	else:
		_greet()


## Der Garten hinter der Tuer. Wer dort spielen darf, bekommt in _move_in seinen Ausgang.
func _open_garden() -> void:
	outdoors.rig = rig
	outdoors.shell = shell
	outdoors.door = shell.door
	outdoors.environment = ($WorldEnvironment as WorldEnvironment).environment
	outdoors.homes = homes
	outdoors.visited = home
	outdoors.visit = visit
	outdoors.is_busy = func() -> bool: return hud.decorator.active or guide.is_holding() or hud.panel.visible or hud.names.visible or hud.looks.visible or friends.current != null and current in [friends.current.a, friends.current.b]
	outdoors.setup()
	add_child(outdoors)
	see_through.outdoors = outdoors
	furnishing.keep_clear.append([Garden.HERE, Vector2(1.5, 1.3)])
	toys.garden = ToyGround.new()
	toys.plays_outside = func() -> bool: return outdoors.is_shown
	toys.is_outside = home.is_outside
	toys.changed.connect(func() -> void: toys.lying.map(outdoors.show_toy))
	outdoors.garden.furnishing.changed.connect(_read_garden)
	outdoors.garden.furnishing.changed.connect(state.save_soon)


func _read_garden() -> void:
	toys.garden.read_garden(outdoors.garden.furnishing, Vector2(Garden.CENTER.x, Garden.CENTER.z), Garden.height_at)
	toys.look_again()


## Wer was meldet, und wer dafuer Muenzen gibt.
func _keep_score() -> void:
	coins.inventory = state.inventory
	coins.deeds = deeds
	coins.homes = homes
	coins.can_play = func(one: PetHome) -> bool: return play.player_of(one) != null
	tasks.inventory = state.inventory
	tasks.homes = homes
	tasks.book = coins
	tasks.listen_to(deeds)
	for part: Node in [deeds, coins, tasks]:
		add_child(part)
	play.round_done.connect(func(one: PetHome, toy: ToyData, _caught: bool) -> void: deeds.report(&"round", one, toy.id))
	play.caught.connect(func(one: PetHome, toy: ToyData) -> void: deeds.report(&"caught", one, toy.id))
	play.playing.connect(func(seconds: float) -> void: deeds.report(&"playing", null, &"", seconds))
	play.played_together.connect(func(one: PetHome, other: PetHome) -> void: deeds.report(&"together", one, other.id))
	play.fetched.connect(func(one: PetHome, toy: ToyData) -> void: deeds.report(&"fetched", one, toy.id))
	play.showed.connect(func(one: PetHome, _toy: ToyData, move: PlayMove) -> void:
		if not coins.has_done("showed|%s|%s" % [one.animal.id, move.id]):
			hud.say("Entdeckt: " + move.special % one.pet_name, 4.0)
		deeds.report(&"showed", one, move.id))
	friends.finished.connect(func(meeting: Meeting, good: bool) -> void:
		if good:
			deeds.report(&"met", meeting.a, meeting.b.id))
	friends.relationships.stage_reached.connect(func(a: StringName, b: StringName, stage: Relationships.Stage) -> void: deeds.report(&"befriended", friends.home_of(a), b, stage))
	deeds.done.connect(func(what: StringName, _one: PetHome, _item: StringName, _amount: float) -> void:
		if what != &"playing":
			state.save_soon())
	tasks.changed.connect(state.save_soon)
	coins.paid.connect(func(_coins: int, _reason: String) -> void: sounds.play("coin", 0.4))
	hud.use_rewards(coins, tasks)


## Alte Spielstaende: Das Zimmer war kleiner.
func _upgrade(saved: Dictionary) -> Dictionary:
	var housing := {}
	for habitat in habitats:
		# Bis Version 1 gab es von jeder Sorte nur das erste, etwa als Kaefig nur den des Hamsters
		if habitat.scene_path != "" and not habitat.lives_outside and not housing.has((Catalog.find(habitat.piece) as FurnitureData).role):
			housing[(Catalog.find(habitat.piece) as FurnitureData).role] = [habitat.piece_near, habitat.piece_turn]
	return SaveMigration.upgrade(saved, shell.size, START_ROOM, housing)


func _process(_delta: float) -> void:
	# Schatten reichen immer so weit, wie die Kamera gerade blickt
	var reach := maxf(rig.view.shadow_distance, snappedf(rig.camera.position.z * 1.3 + 2.0, 1.0)) if rig.view in [rig.room_view, Garden.HABITAT.view, Garden.PADDOCK.view] else rig.view.shadow_distance
	if not is_equal_approx(_key_light.directional_shadow_max_distance, reach):
		_key_light.directional_shadow_max_distance = reach


## Zeigt ein anderes Tier: Kamera, Hand, Einrichten, Toene und Oberflaeche wenden sich ihm zu.
func visit(wanted: PetHome) -> void:
	if wanted == current:
		return
	if current != null:
		current.is_visited = false
	current = wanted
	current.is_visited = true
	state.visited = current
	sounds.visited = current
	toys.visited = current.host() as Enclosure
	hud.use_home(current)
	hud.hand.use_home(current)
	hud.decorator.use_home(current)
	see_through.pet = current.pet
	see_through.enclosure = current as Enclosure if current is Enclosure else current.host() as Enclosure
	outdoors.look_for(current)
	if current.animal.nocturnal and not current.world.is_dusk_or_night():
		hud.say("Tagsüber döst %s gern. Am Abend geht es richtig los!" % current.pet_name, 5.0)
	visited.emit(current)


## Das Zuhause eines Tieres, null, wenn es noch nicht da ist.
func home_of(animal: StringName) -> PetHome:
	for other in homes:
		if other.animal.id == animal:
			return other
	return null


## Die Einrichtung hat sich geaendert: Wo darf Spielzeug jetzt liegen und rollen?
func _read_ground() -> void:
	if not _is_complete:
		return
	var enclosures: Array[Enclosure] = []
	for other in homes:
		if other is Enclosure and other.has_own_furnishing():
			enclosures.append(other)
	toys.ground.read(furnishing, enclosures)
	for enclosure in enclosures:
		if not enclosure.open_above:
			toys.read_home(enclosure)
	toys.look_again()


## Ab hier gehoert ein Tier dazu.
func _move_in(new_home: PetHome) -> void:
	homes.append(new_home)
	new_home.furniture_changed.connect(state.save_soon)
	new_home.bond.grew.connect(state.save_soon.unbind(1))
	outdoors.add(new_home, furnishing)
	hud.add_home(new_home)
	sounds.listen_to(new_home)
	friends.add_home(new_home)
	play.add_home(new_home)
	new_home.rewards.cared.connect(func(need: StringName) -> void: deeds.report(&"cared", new_home, need))
	new_home.bond.level_up.connect(func(level: int) -> void: deeds.report(&"heart_level", new_home, &"", level))
	if new_home is Aviary:
		(new_home as Aviary).view_changed.connect(func() -> void:
			if (new_home as Aviary).is_out:
				deeds.report(&"flew", new_home))
	var offer := new_home.brain.get_node_or_null(^"OfferToy") as OfferToy
	if offer != null:
		offer.in_basket = func() -> Array[ToyData]: return _toys_in_basket(new_home)
		offer.take_out = func(toy: ToyData, at: Vector3) -> LooseToy: return toys.bring(toy, toys.to_local(at), toys.garden)
	var agility := new_home.brain.get_node_or_null(^"Agility") as RunCourse
	if agility != null:
		agility.finished.connect(func(count: int) -> void: deeds.report(&"agility", new_home, &"", count))
	var walk := new_home.brain.get_node_or_null(^"Lead") as Lead
	if walk != null:
		walk.came_back.connect(func(whole: bool) -> void:
			if whole:
				deeds.report(&"lead", new_home))
	var tricks := new_home.brain.get_node_or_null(^"Tricks") as PracticeTricks
	if tricks != null:
		tricks.tried.connect(func(trick: TrickData, worked: bool) -> void:
			if worked:
				deeds.report(&"trained", new_home, trick.id))
		tricks.learned.connect(func(trick: TrickData) -> void:
			new_home.bond.grow(Deeds.TRICK_BOND)
			new_home.effects.sparkle(&"star", new_home.pet.head_position() + Vector3.UP * 0.3, 10)
			deeds.report(&"learned", new_home, trick.id))
	new_home.brain.start()


## Was ein Tier dem Kind von selbst bringen kann: Spielzeug fuer die Wiese, das gerade nirgends liegt.
func _toys_in_basket(one: PetHome) -> Array[ToyData]:
	var found: Array[ToyData] = []
	if play.offered() != null or not outdoors.is_shown:
		return found
	for item in state.inventory.owned(ItemData.Category.TOY, Garden.HABITAT.id):
		if item is ToyData and item.kind != ToyData.Kind.LURE and item.styles.has(one.animal.id) and toys.find(item) == null:
			found.append(item)
	return found


## Wie viele Stueck davon irgendwo stehen, im Zimmer und in allen Gehegen.
func _count_placed(item: ItemData) -> int:
	return homes.reduce(func(sum: int, other: PetHome) -> int: return sum + (other.furnishing.count(item.id) if other.has_own_furnishing() else 0), outdoors.garden.furnishing.count(item.id))


## Der Eintrag eines Tiers im Buch: das wievielte seiner Art (ab 0). Neue bekommen einen Namen, den noch keins hat.
func _entry(animal: AnimalData, number: int) -> PetBook.Entry:
	var known := state.book.of_species(animal.id)
	return known[number] if number < known.size() else state.book.add(animal.id, animal.nickname if number == 0 else state.book.unused(animal.name_ideas))


## Laesst einen Fisch ins Becken eines anderen einziehen.
func _join(animal: AnimalData, number: int) -> PetHome:
	var aquarium := home_of(animal.joins) as Aquarium
	if aquarium == null:
		return null
	var mate: TankMate = load("res://game/aquarium/tank_mate.tscn").instantiate()
	mate.move_into(aquarium)
	mate.prepare(animal, state, _entry(animal, number))
	aquarium.add_child(mate)
	mate.connect_parts(rig.camera)
	state.adopt(mate)
	mate.settle()
	aquarium.take_in(mate)
	mate.pet.place(mate.map.random_point(), randf() * TAU)
	_move_in(mate)
	return mate


## Baut das Gehege eines gekauften Tieres auf und holt seinen Spielstand. number = das wievielte seiner Art (ab 0).
func _unlock(item: PetItemData, number := 0) -> PetHome:
	var animal := item.animal()
	var known := homes.filter(func(other: PetHome) -> bool: return other.animal.id == animal.id)
	if number < known.size():
		return known[number]
	if animal.joins != &"":
		return _join(animal, number)
	var habitat := animal.habitat
	if habitat.lives_outside:
		return _settle_outside(animal, number)
	var entry := _entry(animal, number)
	var other := _free_place(habitat, entry.id)
	if other != null:
		return _move_in_with(other, animal, entry)
	_place_enclosure(habitat, entry.id)
	var enclosure: Enclosure = (load(habitat.scene_path) as PackedScene).instantiate()
	enclosure.prepare(animal, state, entry)
	enclosure.stands_in = furnishing
	add_child(enclosure)
	enclosure.connect_parts(rig.camera)
	if not state.adopt(enclosure):
		_hand_out(habitat)
	for id in habitat.start_equipped:
		if state.inventory.equipped(Catalog.find(id).slot) != null:
			enclosure.use(state.inventory.equipped(Catalog.find(id).slot))
	if enclosure.furnishing.placed.is_empty():
		enclosure.furnish()
	state.inventory.equipped_changed.connect(func(_slot: StringName, equipped: ItemData) -> void:
		if equipped != null and equipped.fits_habitat(habitat.id):
			enclosure.use(equipped))
	enclosure.view_changed.connect(func() -> void:
		if current == enclosure or current is TankMate and current.host() == enclosure:
			rig.enter(current))
	enclosure.fellow_tapped.connect(visit)
	if enclosure is Aquarium:
		(enclosure as Aquarium).fish_tapped.connect(visit)
	if enclosure is Aviary:
		(enclosure as Aviary).stays_in = func() -> bool: return hud.decorator.active and current.host() == enclosure
	enclosure.pet.place(enclosure.map.nearest_free(Vector2(0, 0.3)), 0.2)
	_move_in(enclosure)
	enclosure.furnishing.changed.connect(_read_ground)
	_read_ground()
	return enclosure


## Wo noch Platz fuer ein zweites Tier ist; null = es braucht ein eigenes Gehege. Wer schon eins hat, behaelt es.
func _free_place(habitat: HabitatData, pet: StringName) -> Enclosure:
	if habitat.each_own and pet != &"" and habitat.find_piece(furnishing, pet) != null:
		return null
	for other in homes:
		if other is Enclosure and other.animal.habitat.id == habitat.id and other.has_place():
			return other
	return null


## Ein Tier zieht bei einem anderen seiner Art ein.
func _move_in_with(other: Enclosure, animal: AnimalData, entry: PetBook.Entry) -> PetHome:
	var habitat := animal.habitat
	var mate: Enclosure = (load(habitat.scene_path) as PackedScene).instantiate()
	mate.move_in_with(other)
	mate.prepare(animal, state, entry)
	mate.stands_in = furnishing
	add_child(mate)
	mate.connect_parts(rig.camera)
	var is_new := not state.adopt(mate)
	mate.settle()
	if is_new:
		for id in habitat.start_items:
			if Catalog.find(id).is_consumable():
				state.inventory.add(id, habitat.start_items[id])
		if habitat.mate_brings != &"":
			var gift := Catalog.find(habitat.mate_brings) as FurnitureData
			state.inventory.add(gift.id)
			other.make_room_for(gift)
	mate.view_changed.connect(func() -> void:
		if current == mate:
			rig.enter(current))
	if mate is Aviary:
		(mate as Aviary).stays_in = (other as Aviary).stays_in
	var at := mate.map.nearest_free(Vector2(0, 0.3))
	for i in 40:
		if not mate.world.is_spot_taken(at, 1.4):
			break
		at = mate.map.random_point()
	mate.pet.place(at, 0.2)
	_move_in(mate)
	return mate


## Womit ein neues Zuhause anfaengt.
func _hand_out(habitat: HabitatData) -> void:
	for id in habitat.start_items:
		# Einrichtung bringt jedes Gehege selbst mit, alles andere gibt es nur einmal
		# Was im Garten steht, teilen sich dort alle
		if not state.inventory.owns(id) or Catalog.find(id).category in Shop.MANY and not habitat.lives_outside or Catalog.find(id) is FurnitureData and habitat.each_own:
			state.inventory.add(id, habitat.start_items[id])
	for id in habitat.start_equipped:
		if state.inventory.equipped(Catalog.find(id).slot) == null:
			state.inventory.equip(Catalog.find(id))


## Ein Tier, das im Garten wohnt: Seine Sachen kommen auf die Wiese, dorthin, wo Platz ist.
func _settle_outside(animal: AnimalData, number: int) -> PetHome:
	var yard: GardenHome = (load(animal.habitat.scene_path) as PackedScene).instantiate()
	yard.living_room = furnishing
	yard.prepare(animal, state, _entry(animal, number))
	add_child(yard)
	yard.connect_parts(rig.camera)
	if not state.adopt(yard):
		_hand_out(animal.habitat)
		var meadow := outdoors.garden.furnishing
		for entry: Array in animal.habitat.start_layout:
			var data := Catalog.find(StringName(str(entry[0]))) as FurnitureData
			var spot := meadow.find_space(data, Vector2(entry[1], entry[2]), deg_to_rad(entry[3]))
			if meadow.count(data.id) == 0 and not is_nan(spot.x):
				meadow.place(data, spot, deg_to_rad(entry[3]), false)
	_move_in(yard)
	return yard


## Stellt das Gehege ins Wohnzimmer, falls es dort noch nicht steht.
func _place_enclosure(habitat: HabitatData, owner: StringName) -> void:
	if habitat.find_piece(furnishing, owner) != null:
		return
	var piece: FurnitureData = Catalog.find(habitat.piece)
	if state.inventory.count(piece.id) <= (furnishing.count(piece.id) if habitat.each_own else 0):
		state.inventory.add(piece.id)
	var space := _space_for(habitat)
	if space.is_empty():
		# Nur bei einem beschaedigten Spielstand: lieber eng als gar nicht
		space = [furnishing.clamp_to_room(piece, habitat.piece_near, deg_to_rad(habitat.piece_turn)), deg_to_rad(habitat.piece_turn)]
	var placed := furnishing.place(piece, space[0], space[1], false)
	placed.owner = owner if habitat.each_own else &""


## So viele Zuhause gibt es, die sich etwas nicht teilen (HabitatData.each_own).
func _homes_for(item: ItemData) -> int:
	return maxi(homes.filter(func(other: PetHome) -> bool: return (other.animal.habitat.each_own or other.animal.habitat.places > 1) and item is FurnitureData and item.fits_habitat(other.animal.habitat.id)).size(), 1)


## Freier Platz fuers Gehege als [Ort, Drehung], sonst leer.
func _space_for(habitat: HabitatData) -> Array:
	var piece: FurnitureData = Catalog.find(habitat.piece)
	var turn := deg_to_rad(habitat.piece_turn)
	var near := habitat.piece_near
	if habitat.each_own:
		# Das zweite kommt neben das erste, nicht davor: Sonst verdeckt eins das andere
		for one in furnishing.placed.filter(func(other: Furnishing.Placed) -> bool: return other.data == piece):
			near = one.spot + Vector2((piece.footprint.x + 0.4) * -signf(one.spot.x), 0.0)
	for yaw: float in [turn, turn + PI / 2]:
		var spot := furnishing.find_space(piece, near, yaw)
		if not is_nan(spot.x):
			return [spot, yaw]
	return []


## Meist ist der vorgesehene Platz frei; nur sonst lohnt die gruendliche Suche.
func _has_space(habitat: HabitatData) -> bool:
	var piece: FurnitureData = Catalog.find(habitat.piece)
	var turn := deg_to_rad(habitat.piece_turn)
	return not habitat.each_own and furnishing.fits(piece, furnishing.clamp_to_room(piece, habitat.piece_near, turn), turn) or not _space_for(habitat).is_empty()


## Was einem Kauf im Weg steht, als Satz fuer das Kind.
func _hindrance(item: ItemData) -> String:
	if item is PetItemData:
		var animal: AnimalData = item.animal()
		var habitat := animal.habitat
		if animal.at_most > 0 and state.inventory.count(item.id) >= animal.at_most:
			return ("Mehr als %d davon werden im Garten zu viel." if habitat.lives_outside else "Mehr als %d davon werden im Zimmer zu viel.") % animal.at_most
		if animal.joins != &"":
			var aquarium := home_of(animal.joins) as Aquarium
			return aquarium.objection(animal) if aquarium != null else "Zuerst braucht es ein Aquarium. Das bringt der Goldfisch mit."
		if habitat.scene_path != "" and not habitat.lives_outside and _free_place(habitat, &"") != null:
			return ""
		if habitat.places > 1 and not habitat.each_own and state.inventory.owns(item.id):
			return habitat.word(&"full")
		if not habitat.lives_outside and (habitat.each_own or habitat.find_piece(furnishing) == null) and not _has_space(habitat):
			return habitat.word(&"no_space")
	elif item.made_for != &"" and not homes.any(func(other: PetHome) -> bool: return other.animal.habitat.id == item.made_for):
		return "Dafür brauchst du erst das passende Tier aus dem Tier-Shop."
	elif item.habitat == Garden.HABITAT.id:
		return ""
	elif not homes.any(func(other: PetHome) -> bool: return item.fits_habitat(other.animal.habitat.id)):
		return "Dafür brauchst du erst das passende Tier aus dem Tier-Shop."
	elif item is HousingData:
		var fitting := homes.filter(func(other: PetHome) -> bool:
			return other is Enclosure and item.fits_habitat(other.animal.habitat.id) and other.housing != null and other.housing.slot == item.slot)
		if fitting.is_empty():
			return "Dafür brauchst du erst das passende Tier aus dem Tier-Shop."
		for other: Enclosure in fitting:
			if other is Aquarium and not other.holds_all(item):
				return "Darin hätten nicht alle Fische Platz."
			if not other.has_space_for(item):
				return other.animal.habitat.word(&"no_space")
	return ""


## Ein neues Tier laedt im Hintergrund, solange die Anzeige zu sehen ist. Gibt es etwas auszusuchen, kommt danach der
## LookEditor. false = es ist schon eins unterwegs, oder das Kind will doch nicht.
func _fetch(item: PetItemData) -> bool:
	if hud.moving_in.visible or hud.looks.visible:
		return false
	var is_first := home_of(item.animal().id) == null
	if is_first:
		hud.moving_in.open(item)
		await loader.fetch(item)
	if item.animal().has_choice():
		hud.moving_in.close()
		_wanted_look = await hud.looks.choose(item, state.shop.price_of(item))
		if _wanted_look.is_empty():
			loader.release()
			return false
		if is_first:
			hud.moving_in.open(item)
	return true


func _on_bought(item: ItemData) -> void:
	if item is PetItemData:
		var number := state.inventory.count(item.id) - 1 if item.several else 0
		if not _wanted_look.is_empty():
			_entry(item.animal(), number).look = _wanted_look
			_wanted_look = {}
		var new_home := _unlock(item, number)
		loader.release()
		visit(new_home)
		new_home.pet.react(&"curious", 5.0)
		new_home.effects.sparkle(&"heart", new_home.pet.head_position() + Vector3.UP * 0.3, 6)
		state.save_now()
		if hud.moving_in.visible:
			# Erst aufdecken, wenn das Gehege fluessig zu sehen ist
			rig.snap()
			await loader.settle()
			hud.moving_in.close()
		var welcome := func() -> void:
			hud.say("Das ist %s. Willkommen im neuen Zuhause!" % new_home.pet_name, 6.0)
			_advise(new_home)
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
	if meeting.a.host() == meeting.b.host():
		# Beide leben im selben Aquarium: dort zuschauen
		visit(meeting.a)
		hud.say(meeting.text(), 6.0)
		return
	if meeting.outdoors:
		# Am Zaun der Weide schaut man vom Pony aus zu
		var fenced := [meeting.a, meeting.b].filter(func(one: PetHome) -> bool: return one.outing.is_fenced)
		if not current in ([meeting.a, meeting.b] if fenced.is_empty() else fenced):
			visit(meeting.a if fenced.is_empty() else fenced[0])
		outdoors.show(true)
		# Stehen sie sich ueber den Zaun gegenueber, schaut man von der Seite zu
		rig.show_both(meeting.spot_of(meeting.a), meeting.spot_of(meeting.b), NAN if meeting.axis == Vector3.RIGHT else -46.0 * signf(meeting.middle.x))
		hud.say(meeting.text(), 6.0)
		await meeting.ended
		if rig.free:
			outdoors.look_for(current)
			rig.reset_view()
		return
	visit(home)
	var ends := [meeting.a, meeting.b].map(func(one: PetHome) -> Vector3:
		return one.pet.model.global_position if one.is_enclosure() else one.to_global(one.meeting_point(meeting.partner(one))))
	rig.show_both(ends[0], ends[1])
	hud.say(meeting.text(), 6.0)
	await meeting.ended
	if current == home and rig.free:
		rig.reset_view()


## Schwarmfische brauchen Gesellschaft; das sagt das Spiel einmal beim Einzug.
func _advise(newcomer: PetHome) -> void:
	var gift := Catalog.find(newcomer.animal.habitat.mate_brings) as FurnitureData if newcomer.animal.habitat.mate_brings != &"" else null
	if gift != null and not newcomer.has_own_furnishing() and newcomer.furnishing.count(gift.id) < state.inventory.count(gift.id):
		hud.say("Das ist %s. Ein zweiter Schlafplatz (%s) liegt bei „Meine Sachen“." % [newcomer.pet_name, gift.title], 7.0)
		return
	var wanted := newcomer.animal.school_from
	var fellows := newcomer.inmates().filter(func(other: PetHome) -> bool: return other.animal == newcomer.animal).size()
	if wanted > 0 and fellows < wanted:
		hud.say("Das ist %s. %s mag Gesellschaft: Ab %d %sen ziehen sie im Schwarm." % [newcomer.pet_name, newcomer.pet_name, wanted, newcomer.animal.title], 7.0)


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
	# Die Bildrate ist nur fuer die Test-App
	hud.show_frame_rate = OS.has_feature(GameState.TEST_MONEY)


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
