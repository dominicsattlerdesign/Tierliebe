extends SceneTree
## Prueft den Australian Shepherd im Spiel: Kauf mit Farbwahl, sein Platz im Garten, Pflege, Apportieren, Tricks, Parcours,
## Hueten, Besuch im Haus, Freunde, Aufgaben, Speichern.
##   godot --headless --fixed-fps 30 --path . --script res://tests/test_aussie_home.gd [-- 1|2|3|4|5|6]

const ROOM := "res://game/room/living_room.tscn"

var _failed := 0
var _save := "user://test_a%d.json" % OS.get_process_id()


func _initialize() -> void:
	seed(7)
	var parts: Array[Callable] = [_test_arrival, _test_care, _test_fetch, _test_tricks, _test_ways, _test_friends]
	var args := OS.get_cmdline_user_args()
	for i in parts.size():
		if args.is_empty() or str(i + 1) in args:
			await parts[i].call()
			_clean()
	print("ERGEBNIS: %s" % ("OK" if _failed == 0 else "%d Fehler" % _failed))
	quit(mini(_failed, 1))


func _clean() -> void:
	for ending: String in ["", ".bak", ".new"]:
		if FileAccess.file_exists(_save + ending):
			DirAccess.remove_absolute(_save + ending)


func _check(ok: bool, what: String) -> void:
	print("  [%s] %s" % ["ok" if ok else "FEHLER", what])
	_failed += int(not ok)


func _wait(seconds: float) -> void:
	for i in roundi(seconds * 30.0):
		await process_frame


func _until(seconds: float, done: Callable) -> bool:
	for i in roundi(seconds * 30.0):
		if done.call():
			return true
		await process_frame
	return done.call()


func _open_room(others: Array[StringName] = []) -> LivingRoom:
	var room: LivingRoom = load(ROOM).instantiate()
	room.get_node("State").save_path = _save
	room.asks_names = false
	root.add_child(room)
	await _wait(0.1)
	room.friends._next_in = 1e6
	if room.home_of(&"aussie") == null:
		room.state.inventory.earn(9000)
		for other in others:
			room.state.shop.buy(Catalog.find(other))
		room.state.shop.buy(Catalog.find(&"pet_aussie"))
	for home in room.homes:
		home.world.hour = func() -> float: return 12.0
		for need in home.needs.list:
			home.needs.set_value(need.id, 80.0)
	await _wait(0.5)
	return room


func _close(room: LivingRoom) -> void:
	room.queue_free()
	await _wait(0.1)


func _stroke(dog: PetHome) -> void:
	var hit := {"zone": &"spine", "position": dog.pet.model.global_position, "normal": Vector3.UP}
	for i in 60:
		dog.care.stroke(null, 0.03, 1.0 / 30.0, hit)
		await process_frame


func _state(dog: PetHome) -> String:
	return " (%s, %s, draussen %s, bei %s)" % [dog.brain.current.name, dog.pet.life.posture, dog.is_outside(), dog.pet.spot().snappedf(0.1)]


func _in_garden(at: Vector2) -> bool:
	return absf(at.x - Garden.CENTER.x) < GardenLayout.SIZE.x / 2.0 and absf(at.y - Garden.CENTER.z) < GardenLayout.SIZE.y / 2.0


# --- 1: Shop, Farbwahl, Einzug ------------------------------------------------------------------------------------------

func _test_arrival() -> void:
	print("Einzug")
	var yard: HabitatData = load("res://game/data/habitats/dog_yard.tres")
	var stuff := Catalog.all().filter(func(item: ItemData) -> bool: return item.made_for == &"dog_yard" or item.habitat == &"dog_yard")
	_check(stuff.size() == 15 and stuff.all(func(item: ItemData) -> bool: return item.icon != null and item.model != null and item.price > 0 and item.description != ""), "%d Sachen fuer den Hund, alle mit Bild, Modell und Preis" % stuff.size())
	_check(yard.categories.all(func(category: int) -> bool: return not Catalog.in_category(category, yard.id).is_empty()), "keine Abteilung seines Shops ist leer")
	var room := await _open_room()
	var dog := room.home_of(&"aussie")
	_check(dog != null and dog is GardenHome and room.homes.size() == 2, "der Hund ist eingezogen, der Fuchs ist noch da")
	var garden := room.outdoors.garden.furnishing
	var stands := yard.start_layout.map(func(line: Array) -> StringName: return StringName(line[0]))
	_check(stands.all(func(id: StringName) -> bool: return garden.count(id) == 1), "seine Sachen stehen im Garten")
	_check(garden.placed.all(func(piece: Furnishing.Placed) -> bool: return absf(piece.spot.x) < 11.5 and absf(piece.spot.y) < 8.5), "alles innerhalb des Zauns")
	_check(dog.is_outside() and _in_garden(dog.pet.spot()) and dog.outing.map.is_free(dog.pet.spot()), "er steht im Garten auf freier Wiese" + _state(dog))
	# Aussehen
	var animal := dog.animal
	var ids := animal.looks.map(func(part: LookPart) -> StringName: return part.id)
	_check(ids == [&"coat", &"spots", &"eye_left", &"eye_right", &"back", &"head", &"face", &"chest", &"legs", &"paws"], "Fell, Muster, sechs Bereiche und jedes Auge fuer sich")
	_check(animal.looks[0].choices.size() == 13 and animal.looks[2].choices.size() == 6, "13 Fellfarben und 6 Augenfarben")
	var editor := room.hud.find_children("*", "LookEditor", true, false)[0] as LookEditor if not room.hud.find_children("*", "LookEditor", true, false).is_empty() else null
	_check(editor != null, "das Fenster zum Aussuchen ist da")
	if editor != null:
		var got: Array = []
		var choose := func() -> void: got.append(await editor.choose(Catalog.find(&"pet_aussie"), 560))
		choose.call()
		await _wait(0.2)
		editor.pick(&"coat", &"red_merle")
		editor.pick(&"eye_left", &"blue")
		editor.pick(&"eye_right", &"amber")
		var plain := 0
		var twins := 0
		for i in 60:
			editor._surprise()
			plain += int(editor._look[&"back"] == animal.looks[4].choices[0].id)
			twins += int(editor._look[&"eye_left"] == editor._look[&"eye_right"])
		_check(plain > 35 and twins > 30 and twins < 60, "Ueberrasch mich bleibt meist bei schoenen Fellen (%d von 60 ohne Rueckenfarbe, %d mit gleichen Augen)" % [plain, twins])
		editor.pick(&"coat", &"red_merle")
		editor.pick(&"eye_left", &"blue")
		editor.pick(&"eye_right", &"amber")
		editor._close(editor._look)
		await _wait(0.2)
		var look: Dictionary[StringName, StringName] = got[0]
		_check(look[&"coat"] == &"red_merle" and look[&"eye_left"] == &"blue" and look[&"eye_right"] == &"amber", "die Wahl kommt an, die Augen verschieden")
		var entry: PetBook.Entry = room.state.book.find(dog.id)
		entry.look = look
		_check(animal.portrait_of(entry) != null, "und es gibt ein Bild dazu")
	await _close(room)


# --- 2: Pflege im Garten ------------------------------------------------------------------------------------------------

func _test_care() -> void:
	print("Fuettern, Trinken, Schlafen, Streicheln")
	var room := await _open_room()
	var dog := room.home_of(&"aussie")
	room.visit(dog)
	room.outdoors.go(true)
	await _wait(0.5)
	dog.needs.set_value(&"hunger", 30.0)
	dog.care.feed(Catalog.find(&"dog_food_dry"))
	_check(await _until(60.0, func() -> bool: return dog.needs.value(&"hunger") > 50.0), "er frisst aus seinem Napf" + _state(dog))
	dog.needs.set_value(&"thirst", 30.0)
	dog.care.give_water()
	_check(await _until(40.0, func() -> bool: return dog.needs.value(&"thirst") > 45.0), "er trinkt aus seiner Traenke" + _state(dog))
	room.home.outing.send(true)
	await _until(60.0, func() -> bool: return room.home.is_outside())
	_check(room.home.outing.mirror.find_role(&"food_bowl") == null, "sein Napf ist nicht der des Fuchses")
	dog.needs.set_value(&"energy", 12.0)
	dog.brain.request(^"Sleep")
	_check(await _until(60.0, func() -> bool: return dog.pet.life.posture == &"sleep"), "er schlaeft" + _state(dog))
	var beds := dog.outing.mirror.usable(&"bed")
	_check(beds.any(func(bed: Furnishing.Placed) -> bool: return bed.spot.distance_to(dog.pet.spot()) < 0.5), "in seinem Bett oder in der Huette")
	dog.needs.set_value(&"energy", 90.0)
	dog.brain.interrupt()
	await _until(20.0, func() -> bool: return dog.pet.life.posture != &"sleep")
	# In jedes Bett und in die Huette kommt er hinein und wieder heraus
	for bed in beds:
		var went := false
		dog.brain.interrupt()
		await _wait(0.2)
		dog.brain.process_mode = Node.PROCESS_MODE_DISABLED
		dog.pet.walker.go(bed.spot, bed.yaw, true)
		went = await _until(25.0, func() -> bool: return dog.pet.spot().distance_to(bed.spot) < 0.3)
		_check(went, "erreicht: %s" % bed.data.title + ("" if went else _state(dog)))
	dog.brain.process_mode = Node.PROCESS_MODE_INHERIT
	var before := dog.needs.value(&"affection")
	await _stroke(dog)
	_check(dog.needs.value(&"affection") > before, "Streicheln tut gut")
	await _close(room)


# --- 3: Apportieren ----------------------------------------------------------------------------------------------------

func _test_fetch() -> void:
	print("Apportieren")
	var room := await _open_room()
	var dog := room.home_of(&"aussie")
	room.home.needs.set_value(&"energy", 20.0)
	room.visit(dog)
	room.outdoors.go(true)
	await _wait(1.0)
	for toy_id: StringName in [&"dog_ball", &"dog_frisbee"]:
		var toy: ToyData = Catalog.find(toy_id)
		if not room.state.inventory.owns(toy_id):
			room.state.inventory.add(toy_id)
		dog.needs.set_value(&"energy", 90.0)
		var brought: Array[ToyData] = []
		var note := func(_home: PetHome, what: ToyData) -> void: brought.append(what)
		room.play.fetched.connect(note)
		var seen := {"high": 0.0, "carried": false}
		for turn in 3:
			if not brought.is_empty():
				break
			room.hand().hold(toy)
			await _wait(1.0)
			_check(room.guide.is_holding(), "%s in der Hand" % toy.title) if turn == 0 else null
			room.guide._speed = Vector2(-2.6, -1.6)
			var thrown := room.guide.toy
			room.guide.let_go()
			await _until(35.0, func() -> bool:
				if is_instance_valid(thrown):
					seen.high = maxf(seen.high, thrown.position.y)
					seen.carried = seen.carried or thrown.held_by == dog and thrown.global_position.y > 0.2 and thrown.global_position.distance_to(dog.pet.model.global_position) < 1.2
				return not brought.is_empty())
		_check(not brought.is_empty(), "er bringt %s zurueck" % toy.title + ("" if not brought.is_empty() else _state(dog)))
		_check(seen.carried, "und traegt es im Maul (%.1f m hoch geflogen)" % seen.high)
		if is_instance_valid(room.play.offered()):
			var at := room.play.offered().global_position
			_check(_in_garden(Vector2(at.x, at.z)), "es liegt auf der Wiese")
		room.play.fetched.disconnect(note)
		room.guide.finish()
		await _wait(0.5)
	# Von selbst eins aus dem Korb
	for lying: LooseToy in room.toys.lying.duplicate():
		room.toys.put_away(lying)
	dog.needs.set_value(&"energy", 90.0)
	var offer := dog.brain.find(^"OfferToy") as OfferToy
	var offered := [false]
	offer.offered.connect(func(_toy: LooseToy) -> void: offered[0] = true)
	dog.brain.request(^"OfferToy")
	_check(await _until(50.0, func() -> bool: return offered[0]), "er holt sich ein Spielzeug aus dem Korb und bringt es" + _state(dog))
	await _close(room)


# --- 4: Tricks und Parcours --------------------------------------------------------------------------------------------

func _test_tricks() -> void:
	print("Tricks und Parcours")
	var room := await _open_room()
	var dog := room.home_of(&"aussie")
	room.visit(dog)
	room.outdoors.go(true)
	await _wait(1.0)
	var practice := dog.brain.find(^"Tricks") as PracticeTricks
	var tricks := dog.animal.tricks
	_check(tricks.size() == 6 and practice.is_open(tricks[0]) and not practice.is_open(tricks[3]), "sechs Tricks, die schweren kommen spaeter")
	var tries := [0, 0]
	practice.tried.connect(func(_trick: TrickData, worked: bool) -> void: tries[int(worked)] += 1)
	var learned: Array[TrickData] = []
	practice.learned.connect(func(trick: TrickData) -> void: learned.append(trick))
	for i in 14:
		if learned.size() == 2:
			break
		dog.needs.set_value(&"energy", 90.0)
		var sum: int = tries[0] + tries[1]
		dog.care.show_trick(tricks[mini(learned.size(), 1)])
		await _until(25.0, func() -> bool: return tries[0] + tries[1] > sum)
	_check(learned.size() == 2 and tries[0] <= tries[1] + 1, "mit Uebung sitzen Sitz und Pfote (%d geklappt, %d nicht)" % [tries[1], tries[0]])
	_check(practice.is_open(tricks[3]), "danach geht auch Maennchen")
	room.hud._care_pressed(&"tricks")
	await _wait(0.2)
	_check(room.hud.tricks.visible and room.hud.tricks._row.get_child_count() == 6, "die Leiste zeigt alle sechs")
	room.hud._close_tray()
	# Parcours mit allen Stationen
	var garden := room.outdoors.garden.furnishing
	for line: Array in [[&"dog_tunnel", -5.4, 2.4], [&"dog_hoop", 0.6, 1.6], [&"dog_podium", -2.6, 5.0]]:
		room.state.inventory.add(line[0])
		_check(garden.place(Catalog.find(line[0]) as FurnitureData, Vector2(line[1], line[2]), 0.0) != null, "%s aufgestellt" % Catalog.find(line[0]).title)
	await _wait(0.3)
	dog.needs.set_value(&"energy", 90.0)
	var course := dog.brain.find(^"Agility") as RunCourse
	var done := [0]
	course.finished.connect(func(count: int) -> void: done[0] = count)
	dog.care.run_course()
	var seen := {"odd": 0, "high": 0.0}
	await _until(150.0, func() -> bool:
		seen.odd += int(not _in_garden(dog.pet.spot()))
		seen.high = maxf(seen.high, dog.pet.walker.hop)
		return done[0] > 0)
	_check(done[0] == 5, "alle fuenf Stationen geschafft (%d)" % done[0] + _state(dog))
	_check(seen.high > 0.3 and seen.odd == 0, "mit echten Spruengen (%.2f m), nie ueber den Zaun" % seen.high)
	await _close(room)


# --- 5: Besuch im Haus, Speichern ----------------------------------------------------------------------------------------

func _test_ways() -> void:
	print("Ins Haus und zurueck, Speichern")
	var room := await _open_room()
	var dog := room.home_of(&"aussie")
	room.visit(dog)
	room.outdoors.go(true)
	await _wait(0.5)
	room.outdoors.go(false)
	_check(await _until(60.0, func() -> bool: return not dog.is_outside()), "er kommt mit ins Haus" + _state(dog))
	await _wait(3.0)
	_check(dog.map.keep_inside(dog.pet.spot()).distance_to(dog.pet.spot()) < 0.3 and dog.world.furnishing == dog.furnishing, "und ist im Wohnzimmer unterwegs")
	_check(room.hud.habitat().id == &"living_room", "drinnen richtet man das Wohnzimmer ein")
	room.hud._care_pressed(&"feed")
	_check(await _until(60.0, func() -> bool: return dog.is_outside()), "zum Fressen geht er wieder hinaus" + _state(dog))
	_check(await _until(5.0, func() -> bool: return room.hud.tray.visible), "und dort oeffnet sich die Futterleiste")
	room.hud._close_tray()
	# Noch zwei Hunde: Sie teilen sich den Garten, aber nicht das Bett
	var things := room.outdoors.garden.furnishing.placed.size()
	for i in 2:
		_check(room.state.shop.buy(Catalog.find(&"pet_aussie")) == Shop.Result.OK, "Hund Nummer %d zieht dazu" % (i + 2))
		await _wait(0.3)
	var dogs := room.homes.filter(func(home: PetHome) -> bool: return home.animal.id == &"aussie")
	_check(dogs.size() == 3 and dogs.all(func(home: PetHome) -> bool: return home.is_outside()) and room.outdoors.garden.furnishing.placed.size() == things, "drei Hunde, und nichts steht doppelt")
	_check(room.state.shop.check(Catalog.find(&"pet_aussie")) == Shop.Result.NOT_NOW, "mehr als drei werden es nicht")
	_check(dogs[0].pet_name != dogs[1].pet_name and dogs[1].pet_name != dogs[2].pet_name, "jeder heisst anders")
	for one: PetHome in dogs:
		one.needs.set_value(&"energy", 12.0)
		one.brain.request(^"Sleep")
	_check(await _until(80.0, func() -> bool: return dogs.all(func(one: PetHome) -> bool: return one.pet.life.posture == &"sleep")), "alle drei schlafen")
	var apart := minf(dogs[0].pet.spot().distance_to(dogs[1].pet.spot()), minf(dogs[1].pet.spot().distance_to(dogs[2].pet.spot()), dogs[0].pet.spot().distance_to(dogs[2].pet.spot())))
	_check(apart > 0.8, "jeder an seinem eigenen Platz (%.1f m)" % apart)
	# Speichern und laden
	var practice := dog.brain.find(^"Tricks") as PracticeTricks
	practice.progress[&"trick_sit"] = 2
	practice.progress[&"trick_paw"] = 1
	var entry: PetBook.Entry = room.state.book.find(dog.id)
	entry.look = {&"coat": &"red_tri", &"spots": &"large", &"back": &"same", &"eye_left": &"blue", &"eye_right": &"green"} as Dictionary[StringName, StringName]
	entry.name = "Sky"
	var garden := room.outdoors.garden.furnishing
	var houses := garden.count(&"dog_house")
	var spots := garden.placed.size()
	var id := dog.id
	room.state.save_now()
	await _close(room)
	room = await _open_room()
	dog = room.home_of(id)
	_check(room.homes.size() == 4 and dog != null, "nach dem Laden sind alle drei Hunde und der Fuchs da")
	entry = room.state.book.find(id)
	_check(entry.name == "Sky" and entry.look[&"coat"] == &"red_tri" and entry.look[&"eye_left"] == &"blue" and entry.look[&"eye_right"] == &"green", "Name, Fell und beide Augen sind geblieben")
	_check(room.state.book.of_species(&"aussie")[1].look.get(&"coat", &"") != &"red_tri", "die anderen sehen anders aus")
	practice = dog.brain.find(^"Tricks") as PracticeTricks
	_check(practice.progress.get(&"trick_sit", 0) == 2 and practice.progress.get(&"trick_paw", 0) == 1, "was er gelernt hat, kann er noch")
	garden = room.outdoors.garden.furnishing
	_check(garden.count(&"dog_house") == houses and garden.placed.size() == spots, "im Garten steht noch genau dasselbe (%d Sachen)" % garden.placed.size())
	_check(dog.is_outside(), "er ist draussen zu Hause")
	await _close(room)


# --- 6: mit anderen Tieren --------------------------------------------------------------------------------------------

func _test_friends() -> void:
	print("Mit Fuchs und Katze")
	var room := await _open_room([&"pet_cat"] as Array[StringName])
	var dog := room.home_of(&"aussie")
	var cat := room.home_of(&"cat")
	room.visit(dog)
	room.outdoors.go(true)
	room.home.outing.send(true)
	cat.outing.send(true)
	_check(await _until(70.0, func() -> bool: return room.home.is_outside() and cat.is_outside()), "Fuchs, Katze und Hund sind auf der Wiese")
	for other: PetHome in [room.home, cat]:
		var own := MeetingData.for_pair(&"aussie", other.animal.id, 60.0, true)
		_check(own.size() >= 3 and own.all(func(data: MeetingData) -> bool: return data.suits(&"aussie", other.animal.id) >= 3), "%d eigene Begegnungen mit %s" % [own.size(), other.animal.title])
	for id: StringName in [&"guinea_pig", &"hamster", &"parrot"]:
		_check(MeetingData.for_pair(&"aussie", id, 20.0).all(func(data: MeetingData) -> bool: return data.suits(&"aussie", id) >= 3), "eine eigene mit %s" % id)
	var near := {"least": INF, "out": false}
	var herd := dog.brain.find(^"Herd")
	for other: PetHome in [room.home, cat]:
		other.pet.walker.stop()
		other.brain.process_mode = Node.PROCESS_MODE_DISABLED
	dog.brain.request(^"Herd")
	var herded := await _until(8.0, func() -> bool: return dog.brain.is_doing(^"Herd"))
	await _until(45.0, func() -> bool:
		var far := dog.pet.spot().distance_to(herd._spot_of(herd.friend))
		near.out = near.out or far > 1.8
		if near.out:
			near.least = minf(near.least, far)
		return not dog.brain.is_doing(^"Herd"))
	_check(herded and near.least > 0.5, "er umkreist sie mit Abstand (nie naeher als %.1f m)" % near.least)
	for other: PetHome in [room.home, cat]:
		other.brain.process_mode = Node.PROCESS_MODE_INHERIT
	dog.brain.request(^"Patrol")
	_check(await _until(8.0, func() -> bool: return dog.brain.is_doing(^"Patrol")), "er dreht eine Runde am Zaun")
	var outside := 0
	for i in 40 * 30:
		await process_frame
		outside += int(not _in_garden(dog.pet.spot()) and dog.is_outside())
	_check(outside == 0, "und bleibt immer im Garten" + _state(dog))
	await _close(room)
