extends SceneTree
## Prueft das Pony im Spiel: Kauf mit Farbwahl, seine Weide, Pflege, was es dort von selbst tut, Spielen, Fuehren am
## Strick, Freunde ueber den Zaun, Speichern.
##   godot --headless --fixed-fps 30 --path . --script res://tests/test_pony_home.gd [-- 1|2|3|4|5|6]

const ROOM := "res://game/room/living_room.tscn"

var _failed := 0
var _save := "user://test_po%d.json" % OS.get_process_id()


func _initialize() -> void:
	seed(7)
	var parts: Array[Callable] = [_test_arrival, _test_care, _test_paddock, _test_lead, _test_play, _test_friends]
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
	if room.home_of(&"pony") == null:
		room.state.inventory.earn(9000)
		for other in others:
			room.state.shop.buy(Catalog.find(other))
		room.state.shop.buy(Catalog.find(&"pet_pony"))
	for home in room.homes:
		home.world.hour = func() -> float: return 12.0
		for need in home.needs.list:
			home.needs.set_value(need.id, 80.0)
	await _wait(0.5)
	return room


func _close(room: LivingRoom) -> void:
	room.queue_free()
	await _wait(0.1)


func _stroke(pony: PetHome) -> void:
	var hit := {"zone": &"spine", "position": pony.pet.model.global_position, "normal": Vector3.UP}
	for i in 60:
		pony.care.stroke(null, 0.03, 1.0 / 30.0, hit)
		await process_frame


func _state(pony: PetHome) -> String:
	return " (%s, %s, draussen %s, bei %s)" % [pony.brain.current.name, pony.pet.life.posture, pony.is_outside(), pony.pet.spot().snappedf(0.1)]


func _on_paddock(at: Vector2) -> bool:
	return GardenLayout.PADDOCK.has_point(at - Vector2(Garden.CENTER.x, Garden.CENTER.z))


# --- 1: Shop, Farbwahl, Einzug ------------------------------------------------------------------------------------------

func _test_arrival() -> void:
	print("Einzug")
	var paddock: HabitatData = load("res://game/data/habitats/pony_paddock.tres")
	var stuff := Catalog.all().filter(func(item: ItemData) -> bool: return item.made_for == &"pony_paddock" or item.habitat == &"pony_paddock")
	_check(stuff.size() == 20 and stuff.all(func(item: ItemData) -> bool: return item.icon != null and item.model != null and item.price > 0 and item.description != ""), "%d Sachen fuer das Pony, alle mit Bild, Modell und Preis" % stuff.size())
	_check(paddock.categories.all(func(category: int) -> bool: return not Catalog.in_category(category, paddock.id).is_empty()), "keine Abteilung seines Shops ist leer")
	var room := await _open_room()
	var pony := room.home_of(&"pony")
	_check(pony != null and pony is GardenHome and room.homes.size() == 2, "das Pony ist eingezogen, der Fuchs ist noch da")
	var garden := room.outdoors.garden.furnishing
	var stands := paddock.start_layout.map(func(line: Array) -> StringName: return StringName(line[0]))
	_check(stands.all(func(id: StringName) -> bool: return garden.count(id) == 1), "seine Sachen stehen auf der Weide")
	var own := garden.placed.filter(func(piece: Furnishing.Placed) -> bool: return piece.data.made_for == &"pony_paddock")
	_check(own.all(func(piece: Furnishing.Placed) -> bool: return GardenLayout.PADDOCK.has_point(piece.spot)) and garden.placed.all(func(piece: Furnishing.Placed) -> bool: return piece in own or absf(piece.spot.y) < 9.0), "alles hinter dem Zaun, und die Gartenmoebel davor")
	_check(pony.is_outside() and _on_paddock(pony.pet.spot()) and pony.outing.map.is_free(pony.pet.spot()), "es steht auf freier Weide" + _state(pony))
	for piece: Furnishing.Placed in pony.outing.mirror.placed:
		var points := piece.data.use_points()
		_check(points.is_empty() or points.all(func(off: Vector2) -> bool: return pony.outing.map.connects(pony.pet.spot(), piece.beside(off))), "%s ist zu erreichen" % piece.data.title)
	# Einrichten: Ponysachen bleiben auf der Weide, Gartensachen davor
	var jump := garden.find(&"pony_jump")
	_check(not garden.fits(jump.data, Vector2(0, 0), 0.0, jump), "ein Ponyhindernis passt nicht auf die Wiese")
	_check(not garden.fits(Catalog.find(&"garden_bench") as FurnitureData, Vector2(0, -13), 0.0), "und eine Gartenbank nicht auf die Weide")
	var bail := Catalog.find(&"pony_bales") as FurnitureData
	_check(GardenLayout.PADDOCK.has_point(garden.find_space(bail, Vector2(0, 0), 0.0)), "ein neues Stueck sucht sich von selbst einen Platz auf der Weide")
	_check(room.outdoors.is_shown and room.outdoors._part == room.outdoors.garden.paddock and room.rig.view == Garden.PADDOCK.view, "die Kamera zeigt die Weide")
	var animal := pony.animal
	_check(animal.looks.map(func(part: LookPart) -> StringName: return part.id) == [&"coat", &"mane", &"tail", &"face", &"socks", &"eyes"] and animal.looks[0].choices.size() == 10, "zehn Fellfarben, dazu Maehne, Schweif, Abzeichen, Struempfe, Augen")
	# Ein zweites sieht anders aus und wohnt mit auf der Weide
	room._wanted_look = {&"coat": &"black", &"mane": &"white"}
	room.state.shop.buy(Catalog.find(&"pet_pony"))
	await _wait(0.5)
	var ponies := room.homes.filter(func(one: PetHome) -> bool: return one.animal.id == &"pony")
	_check(ponies.size() == 2 and ponies[0].id != ponies[1].id and ponies[1].profile.look.get(&"coat") == &"black" and ponies[0].pet_name != ponies[1].pet_name, "ein zweites Pony mit eigenem Namen und eigenem Aussehen")
	_check(garden.count(&"pony_stable") == 1, "der Stall steht nur einmal da")
	room.state.save_now()
	await _close(room)
	room = await _open_room()
	ponies = room.homes.filter(func(one: PetHome) -> bool: return one.animal.id == &"pony")
	_check(ponies.size() == 2 and ponies[1].profile.look.get(&"coat") == &"black" and ponies[1].profile.look.get(&"mane") == &"white", "nach dem Neustart sind beide noch da, jedes in seinen Farben")
	_check(room.outdoors.garden.furnishing.count(&"pony_stable") == 1 and ponies.all(func(one: PetHome) -> bool: return _on_paddock(one.pet.spot())), "und die Weide steht wie vorher")
	await _close(room)


# --- 2: Pflege ----------------------------------------------------------------------------------------------------------

func _test_care() -> void:
	print("Fuettern, Trinken, Buersten, Schlafen")
	var room := await _open_room()
	var pony := room.home_of(&"pony")
	room.visit(pony)
	await _wait(0.5)
	pony.needs.set_value(&"hunger", 30.0)
	pony.care.feed(Catalog.find(&"pony_food_carrots"))
	_check(await _until(60.0, func() -> bool: return pony.pet.life.current_act() == &"eat_bite"), "es frisst aus seinem Trog" + _state(pony))
	var mouth := _mouth(pony)
	var trough := room.outdoors.garden.furnishing.find(&"pony_trough")
	_check(Vector2(mouth.x, mouth.z).distance_to(trough.spot + Vector2(Garden.CENTER.x, Garden.CENTER.z)) < 0.3 and absf(mouth.y - 0.33) < 0.12, "das Maul ist im Trog (%.2f m hoch)" % mouth.y)
	_check(await _until(40.0, func() -> bool: return pony.needs.value(&"hunger") > 50.0), "und wird satt")
	await _until(20.0, func() -> bool: return not pony.brain.is_doing(^"Eat"))
	pony.needs.set_value(&"thirst", 30.0)
	pony.care.give_water()
	_check(await _until(60.0, func() -> bool: return pony.needs.value(&"thirst") > 45.0), "es trinkt aus der Traenke" + _state(pony))
	await _until(20.0, func() -> bool: return not pony.brain.is_doing(^"Drink"))
	pony.needs.set_value(&"cleanliness", 40.0)
	var hit := {"zone": &"spine", "position": pony.pet.model.global_position, "normal": Vector3.UP}
	for i in 90:
		pony.care.stroke(Catalog.find(&"pony_brush"), 0.05, 1.0 / 30.0, hit)
		await process_frame
	_check(pony.needs.value(&"cleanliness") > 60.0, "buersten macht sauber (%.0f)" % pony.needs.value(&"cleanliness"))
	pony.needs.set_value(&"energy", 20.0)
	pony.care.send_to_bed()
	_check(await _until(60.0, func() -> bool: return pony.pet.life.posture == &"sleep"), "es schlaeft" + _state(pony))
	var bed := room.outdoors.garden.furnishing.find(&"pony_stable")
	_check(pony.pet.spot().distance_to(bed.spot + Vector2(Garden.CENTER.x, Garden.CENTER.z)) < 0.5, "in seinem Stall")
	await _close(room)


func _mouth(pony: PetHome) -> Vector3:
	var skeleton := pony.pet.skeleton
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("lip_lower")).origin


# --- 3: was es auf der Weide tut ----------------------------------------------------------------------------------------

func _test_paddock() -> void:
	print("Auf der Weide")
	var room := await _open_room()
	var pony := room.home_of(&"pony")
	room.visit(pony)
	await _wait(0.5)
	for entry: Array in [[^"Graze", &"graze", "grast"], [^"NibbleHay", &"hay", "zupft Heu"], [^"Gallop", &"gallop", "galoppiert"], [^"Agility", &"jump_up", "springt ueber das Hindernis"], [^"Rub", &"cuddle", "scheuert sich am Pfosten"], [^"Attend", &"peek", "schaut dem Kind zu"], [^"Whinny", &"whinny", "wiehert"]]:
		var worst := [0.0]
		pony.needs.set_value(&"energy", 90.0)
		# Mitten im Umdrehen faengt nichts Neues an
		# und was es gerade von selbst getan hat, tut es nicht gleich noch einmal
		await _until(60.0, func() -> bool: return not pony.pet.life.is_acting() and not pony.pet.walker.is_busy() and not pony.brain.is_doing(entry[0]))
		pony.brain.request(entry[0])
		var seen := await _until(45.0, func() -> bool:
			worst[0] = maxf(worst[0], 0.0 if _on_paddock(pony.pet.spot()) else 1.0)
			return pony.pet.life.player.current_animation == entry[1])
		_check(seen and worst[0] == 0.0, "es %s" % entry[2] + _state(pony))
		if entry[0] == ^"Gallop":
			var before := pony.pet.spot()
			var way := 0.0
			for i in 60:
				await process_frame
				way += pony.pet.spot().distance_to(before)
				before = pony.pet.spot()
			_check(way > 3.0, "und zwar wirklich schnell (%.1f m in 2 s)" % way)
		_check(await _until(70.0, func() -> bool: return not pony.brain.is_doing(entry[0])), "und hoert von selbst wieder auf")
	# Lange zuschauen: Es bleibt immer auf seiner Weide
	var kinds := {}
	var out := 0
	var inside := 0
	var longest := 0
	var where := ""
	var used := pony.pet.spot()
	for i in 30 * 240:
		await process_frame
		if i % 1800 == 0:
			for need in pony.needs.list:
				pony.needs.set_value(need.id, 80.0)
		kinds[pony.brain.current.name if pony.brain.current != null else &""] = true
		out += int(not _on_paddock(pony.pet.spot()))
		# Am Trog, an der Raufe und im Stall steht es dicht am Moebel und darf dort auch noch schnauben oder sich umdrehen
		if pony.brain.current.name in [&"Agility", &"Drink", &"Eat", &"NibbleHay", &"Rub", &"Sleep", &"Lounge"]:
			used = pony.pet.spot()
		# Ganz vorn am Zaun endet nur das Raster der Karte, da steht kein Moebel
		var map := pony.outing.map
		var half := map.size / 2.0 - Vector2.ONE * 0.6
		var stuck: bool = not map.is_free(pony.pet.spot().clamp(map.origin - half, map.origin + half)) and pony.outing.map.door_of(pony.pet.spot()) == Vector2.INF and pony.pet.spot().distance_to(used) > 0.4
		inside = inside + 1 if stuck else 0
		if inside > longest:
			longest = inside
			where = "%s %s" % [pony.brain.current.name, pony.pet.spot()]
	_check(longest < 30 * 6, "es steht nie in Moebeln herum (laengstens %.1f s, %s)" % [longest / 30.0, where])
	_check(out == 0, "vier Minuten lang nie jenseits des Zauns")
	_check(kinds.size() >= 6, "und es ist abwechslungsreich: " + str(kinds.keys()))
	await _close(room)


# --- 4: am Strick -------------------------------------------------------------------------------------------------------

func _test_lead() -> void:
	print("Am Fuehrstrick durch den Garten")
	var room := await _open_room([&"pet_aussie"])
	var pony := room.home_of(&"pony")
	var walk := pony.brain.get_node(^"Lead") as Lead
	room.visit(pony)
	await _wait(0.5)
	room.hud._care_pressed(&"lead")
	_check(await _until(50.0, walk.is_on_the_way), "es geht durchs Tor hinaus" + _state(pony))
	_check(not _on_paddock(pony.pet.spot()) and room.hud._lead_bar.visible and not room.hud._care_bar.visible and room.hud.hand.leading == walk, "das Kind hat den Strick in der Hand")
	_check(room.outdoors._part == room.outdoors.garden and room.rig.target == pony.pet.model, "die Kamera geht mit in den Garten")
	await _wait(3.0)
	var still := pony.pet.spot()
	_check(walk.along < 1.0 and still.distance_to(walk.path.at(walk.along)) < 0.6, "ohne Ziehen wartet es")
	_check(room.friends.bring_together(pony.id, room.homes[0].id) != "", "und niemand lenkt es ab")
	# Der Finger geht dem Weg voraus
	var worst := 0.0
	var stations := [0]
	walk.reached.connect(func(_station: int) -> void: stations[0] += 1)
	var ran := false
	var far_at := Vector2.ZERO
	var done := false
	var back := []
	walk.came_back.connect(func(whole: bool) -> void: back.append(whole))
	var seconds := 0.0
	while not done and seconds < 200.0:
		var at := walk.path.at(walk.along + 2.6)
		if walk.is_on_the_way():
			walk.pull_to(Vector3(at.x, 0, at.y))
			var off := pony.pet.spot().distance_to(walk.path.at(walk.path.nearest(pony.pet.spot(), walk.along, 2.0, 2.0)))
			if off > worst:
				worst = off
				far_at = pony.pet.spot() - Vector2(Garden.CENTER.x, Garden.CENTER.z)
		else:
			done = true
		ran = ran or pony.pet.life.posture == &"run"
		seconds += 1.0 / 30.0
		await process_frame
	_check(done and stations[0] == 3, "einmal ganz herum in %.0f s, drei Stationen" % seconds)
	_check(worst < 0.9 and ran, "immer nah am Weg (hoechstens %.2f m daneben, bei %s), und es trabt" % [worst, far_at])
	_check(await _until(40.0, func() -> bool: return not walk.is_on()), "zum Schluss geht es allein heim" + _state(pony))
	_check(back == [true] and _on_paddock(pony.pet.spot()) and pony.outing.garden.gate != null and room.deeds.count(&"lead") == 1.0, "die Runde zaehlt, das Pony ist auf der Weide")
	_check(await _until(5.0, pony.outing.garden.gate.is_shut), "das Tor ist wieder zu")
	_check(room.hud._care_bar.visible and room.hud.hand.leading == null and room.outdoors._part == room.outdoors.garden.paddock, "und alles ist wie vorher")
	# Abbrechen, mitten auf dem Weg weggehen
	await _wait(6.0)
	pony.care.lead()
	await _until(50.0, walk.is_on_the_way)
	for i in 240:
		var at := walk.path.at(walk.along + 2.6)
		walk.pull_to(Vector3(at.x, 0, at.y))
		await process_frame
	_check(walk.along > 4.0, "unterwegs (%.1f m)" % walk.along)
	room.visit(room.homes[0])
	_check(await _until(60.0, func() -> bool: return not walk.is_on()) and _on_paddock(pony.pet.spot()) and back == [true, false], "geht das Kind weg, bringt sich das Pony selbst nach Hause" + _state(pony))
	# Ein zugestellter Weg
	pony.needs.set_value(&"energy", 5.0)
	var said := []
	pony.care.said.connect(func(text: String) -> void: said.append(text))
	pony.care.lead()
	await _wait(0.3)
	_check(said.size() == 1 and not walk.is_on(), "muede geht es nicht spazieren: " + str(said))
	await _close(room)


# --- 5: Spielen ---------------------------------------------------------------------------------------------------------

func _test_play() -> void:
	print("Ponyfussball")
	var room := await _open_room([&"pet_aussie"])
	var pony := room.home_of(&"pony")
	room.visit(pony)
	await _wait(0.5)
	await _wait(3.0)
	var ball := Catalog.find(&"pony_ball") as ToyData
	_check(ball.styles.has(&"pony"), "das Pony mag seinen Ball")
	room.hud.hand.hold(ball)
	await _wait(0.2)
	_check(room.guide.toy != null and pony.outing.covers(room.guide.toy.global_position), "der Ball liegt auf der Weide")
	await _until(20.0, func() -> bool: return pony.brain.is_doing(^"ChaseToy"))
	if room.guide.toy != null:
		room.guide.lay_down()
	_check(await _until(60.0, func() -> bool: return pony.brain.is_doing(^"ChaseToy")), "es spielt damit" + _state(pony))
	var toy := room.toys.find(ball)
	var start := toy.global_position
	_check(await _until(60.0, func() -> bool: return toy.global_position.distance_to(start) > 0.5), "und stupst ihn herum")
	var inside := true
	for i in 1200:
		await process_frame
		inside = inside and pony.outing.covers(toy.global_position) and _on_paddock(pony.pet.spot())
	_check(inside, "Ball und Pony bleiben hinter dem Zaun")
	await _close(room)


# --- 6: Freunde ---------------------------------------------------------------------------------------------------------

func _test_friends() -> void:
	print("Freunde ueber den Zaun")
	var room := await _open_room([&"pet_aussie", &"pet_hamster"])
	var pony := room.home_of(&"pony")
	var dog := room.home_of(&"aussie")
	var fox := room.homes[0]
	room.visit(dog)
	await _wait(0.5)
	for other: PetHome in [dog, fox]:
		var done := []
		room.friends.finished.connect(func(meeting: Meeting, good: bool) -> void: done.append(good), CONNECT_ONE_SHOT)
		room._bring_together(other.id, pony.id)
		var now := room.friends.current
		_check(now != null and now.outdoors and room.current == pony, "%s und %s besuchen sich, die Kamera steht an der Weide" % [other.pet_name, pony.pet_name])
		if now == null:
			continue
		now.ended.connect(func(_good: bool) -> void: print("    zu Ende nach %.0f s" % now.seconds, _state(other), _state(pony)))
		_check(await _until(70.0, now.are_both_here), "beide kommen an den Zaun" + _state(other) + _state(pony))
		var gap := Vector2(other.pet.model.global_position.x, other.pet.model.global_position.z).distance_to(pony.pet.spot())
		_check(_on_paddock(pony.pet.spot()) and not _on_paddock(other.pet.spot()) and gap < 2.6, "jedes auf seiner Seite (%.1f m)" % gap)
		_check(await _until(60.0, func() -> bool: return not done.is_empty()) and done[0], "und es wird ein gutes Treffen")
		await _wait(1.0)
	var hamster := room.home_of(&"hamster")
	_check("Garten" in room.friends.bring_together(hamster.id, pony.id) and room.friends.current == null, "der Hamster bleibt in seinem Kaefig")
	room.friends._clock += 100.0
	var watching := pony.brain.get_node(^"WatchNeighbour")
	_check(watching.homes.has(dog) and pony.brain.find(^"WatchNeighbour").wish() >= 0.0, "es achtet auf den Hund")
	watching._quiet_until = 0.0
	pony.brain.request(^"WatchNeighbour")
	_check(await _until(40.0, func() -> bool: return pony.pet.life.current_act() == &"peek") and _on_paddock(pony.pet.spot()), "und schaut ihm vom Zaun aus zu" + _state(pony))
	await _close(room)
