extends SceneTree
## Prueft das dritte Haustier im Spiel: Kauf, Aquarium, Schwimmen, Fuettern, Wasser, Licht, Einrichten, Spielstand.
##   godot --headless --fixed-fps 30 --path . --script res://tests/test_goldfish_home.gd [-- 1|2]
## 1 und 2 sind zwei Haelften, die gleichzeitig laufen koennen.

const ROOM := "res://game/room/living_room.tscn"
const FISH := &"goldfish"
const CATEGORY := ItemData.Category

var _failed := 0
var _save := "user://test_f%d.json" % Time.get_ticks_usec()


func _initialize() -> void:
	seed(4)
	var part := OS.get_cmdline_user_args()
	if not "2" in part:
		_test_shop_goods()
		await _test_old_save()
		await _test_buying()
		await _test_no_space()
		await _test_camera()
		await _test_tanks()
		await _test_furnishing()
	if not "1" in part:
		await _test_hand()
		await _test_care()
		await _test_feeding()
		await _test_activities()
		await _test_see_through()
		await _test_swimming()
		await _test_three_pets()
		await _test_reload()
	_clean()
	print("ERGEBNIS: %s" % ("OK" if _failed == 0 else "%d Fehler" % _failed))
	quit(mini(_failed, 1))


func _clean() -> void:
	for ending: String in ["", ".bak", ".new"]:
		if FileAccess.file_exists(_save + ending):
			DirAccess.remove_absolute(_save + ending)


func _check(ok: bool, what: String) -> void:
	print("  [%s] %s" % ["ok" if ok else "FEHLER", what])
	if not ok:
		_failed += 1


func _open_room() -> LivingRoom:
	var room: LivingRoom = load(ROOM).instantiate()
	room.get_node("State").save_path = _save
	room.asks_names = false
	root.add_child(room)
	await process_frame
	await process_frame
	return room


func _close_room(room: LivingRoom) -> void:
	room.state.save_now()
	room.queue_free()
	await process_frame


func _until(limit: float, done: Callable) -> bool:
	var frames := int(limit * 30.0)
	while frames > 0 and not done.call():
		await process_frame
		frames -= 1
	return done.call()


func _wait(seconds: float) -> void:
	for i in int(seconds * 30.0):
		await process_frame


func _finger(at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = root.get_final_transform() * at
	event.pressed = pressed
	Input.parse_input_event(event)


func _drag(from: Vector2, to: Vector2) -> void:
	_finger(from, true)
	await _wait(0.1)
	for i in 11:
		var drag := InputEventScreenDrag.new()
		drag.position = root.get_final_transform() * from.lerp(to, i / 10.0)
		drag.relative = (to - from) / 10.0
		Input.parse_input_event(drag)
		await process_frame
	_finger(to, false)
	await _wait(0.1)


## Zimmer mit gekauftem Goldfisch, abends.
func _open_with_fish() -> LivingRoom:
	_clean()
	var room := await _open_room()
	room.state.inventory.earn(8000)
	room.state.shop.buy(Catalog.find(&"pet_goldfish"))
	room.home_of(FISH).world.hour = func() -> float: return 16.0
	return room


## Der Fisch tut nichts von sich aus, damit eine Pruefung nicht dazwischen geraet.
func _calm(home: PetHome) -> void:
	home.brain.process_mode = Node.PROCESS_MODE_DISABLED


## Wie weit Nase, Schwanz und Flossen durch Glas, Boden oder Oberflaeche ragen (0 = gar nicht).
func _sticks_out(home: Aquarium) -> float:
	var map := home.map as WaterMap
	var worst := 0.0
	for bone: StringName in [&"head", &"fin_03", &"pec_02_L", &"pec_02_R", &"dorsal", &"pelvic_02_L"]:
		var id := home.pet.skeleton.find_bone(bone)
		if id < 0:
			continue
		var at := home.to_local(home.pet.skeleton.to_global(home.pet.skeleton.get_bone_global_pose(id).origin))
		worst = maxf(worst, maxf(absf(at.x) - map.size.x / 2.0, maxf(absf(at.z) - map.size.y / 2.0, maxf(-at.y, at.y - map.depth))))
	return worst


func _test_shop_goods() -> void:
	print("Aquaristik-Shop")
	for wanted: Array in [[CATEGORY.DECOR, 6], [CATEGORY.PLANT, 4], [CATEGORY.AQUARIUM, 4], [CATEGORY.TECH, 4], [CATEGORY.GRAVEL, 4], [CATEGORY.FOOD, 4]]:
		var sold := Catalog.in_category(wanted[0], &"aquarium").filter(func(item: ItemData) -> bool: return item.for_sale and item.price > 0)
		_check(sold.size() == wanted[1], "%s: %d Artikel" % [ItemData.CATEGORY_NAMES[wanted[0]], sold.size()])
		_check(sold.all(func(item: ItemData) -> bool: return item.model != null and item.icon != null and item.title != "" and item.description != ""), "  alle mit Modell, Bild, Name und Beschreibung")
	_check(not Catalog.find(&"brush").fits_habitat(&"aquarium") and Catalog.find(&"brush").fits_habitat(&"hamster_cage"), "die Fellbuerste gibt es im Aquarium nicht, beim Hamster schon")
	_check(Catalog.in_category(CATEGORY.FURNITURE).all(func(item: ItemData) -> bool: return item.habitat == &"living_room"), "Wohnzimmer und Aquarium bleiben getrennt")


func _test_old_save() -> void:
	print("Alter Spielstand mit Fuchs und Hamster")
	_clean()
	var room := await _open_room()
	room.state.inventory.earn(1000)
	room.state.shop.buy(Catalog.find(&"pet_hamster"))
	var litter := (room.home_of(&"hamster") as Enclosure).bedding()
	var pieces := room.home_of(&"hamster").furnishing.placed.size()
	await _close_room(room)
	room = await _open_room()
	_check(room.homes.size() == 2 and room.home_of(FISH) == null, "Fuchs und Hamster sind da, ein Goldfisch noch nicht")
	room.state.inventory.earn(1000)
	_check(room.state.shop.buy(Catalog.find(&"pet_goldfish")) == Shop.Result.OK and room.homes.size() == 3, "der Goldfisch zieht dazu")
	var hamster := room.home_of(&"hamster") as Enclosure
	_check(hamster.bedding() == litter and hamster.furnishing.placed.size() == pieces, "beim Hamster bleibt alles, wie es war")
	await _close_room(room)


func _test_buying() -> void:
	print("Goldfisch kaufen")
	_clean()
	var room := await _open_room()
	var shop := room.state.shop
	var inventory := room.state.inventory
	inventory.coins = 200
	_check(shop.buy(Catalog.find(&"deco_castle")) == Shop.Result.NOT_NOW and inventory.coins == 200, "ohne Goldfisch gibt es kein Schloss, und es kostet nichts")
	_check(shop.buy(Catalog.find(&"pet_goldfish")) == Shop.Result.TOO_EXPENSIVE and room.homes.size() == 1, "zu wenig Muenzen: kein Goldfisch")
	inventory.earn(1000)
	_check(shop.buy(Catalog.find(&"pet_goldfish")) == Shop.Result.OK, "Kauf klappt")
	var home := room.home_of(FISH) as Aquarium
	_check(home != null and inventory.coins == 850 and room.current == home, "bezahlt, und man ist gleich am Aquarium")
	var piece := room.furnishing.find_role(&"tank")
	_check(piece != null and piece.data.id == &"tank_small" and room.furnishing.fits(piece.data, piece.spot, piece.yaw, piece), "das kleine Aquarium steht frei im Zimmer")
	_check(not room.furnishing.can_remove(piece), "es laesst sich nicht wegraeumen")
	for id: StringName in [&"deco_cave", &"deco_stones", &"plant_large", &"plant_small"]:
		var part := home.furnishing.find(id)
		_check(part != null and home.furnishing.fits(part.data, part.spot, part.yaw, part), "Grundausstattung steht: %s" % id)
	_check(home.bedding() == Catalog.find(&"gravel_white") and home.filter() == Catalog.find(&"filter_simple"), "Kies und Filter sind drin")
	_check(home.needs.data(&"water") != null and home.needs.data(&"thirst") == null, "Wasserqualitaet statt Durst")
	_check(home.needs != room.home.needs and home.bond != room.home.bond, "eigene Beduerfnisse, eigene Freundschaft")
	_check(shop.buy(Catalog.find(&"pet_goldfish")) != Shop.Result.OK, "kein zweites Mal kaufen")
	await _close_room(room)


func _test_no_space() -> void:
	print("Kein Platz")
	_clean()
	var room := await _open_room()
	room.state.inventory.earn(5000)
	var plant: FurnitureData = Catalog.find(&"plant")
	for x in range(-7, 8):
		for z in range(-5, 6):
			room.furnishing.place(plant, Vector2(x, z), 0.0, false)
	var coins := room.state.inventory.coins
	_check(room.state.shop.buy(Catalog.find(&"pet_goldfish")) == Shop.Result.NOT_NOW and room.state.inventory.coins == coins, "volles Zimmer: kein Kauf, keine Muenzen weg")
	await _close_room(room)


func _test_camera() -> void:
	print("Kamera")
	var room := await _open_with_fish()
	var home := room.home_of(FISH) as Aquarium
	var rig := room.rig
	room.visit(room.home)
	await _wait(3.0)
	rig.set_view(40.0, 30.0, 8.0)
	await _wait(2.0)
	var before := [rig.rotation.y, rig.rotation.x, rig.camera.position.z]
	var at := rig.camera.unproject_position(room.furnishing.find_role(&"tank").node.global_transform * Vector3(0.0, 0.3, 0.0))
	_finger(at, true)
	await _wait(0.1)
	_finger(at, false)
	await _wait(0.1)
	_check(room.current == home, "Antippen des Aquariums oeffnet es")
	var smooth := true
	var last := rig.camera.global_position
	for i in 75:
		await process_frame
		smooth = smooth and rig.camera.global_position.distance_to(last) < 0.6
		last = rig.camera.global_position
	_check(smooth and not rig.is_gliding(), "die Kamera gleitet hin, ohne zu springen")
	var middle := rig.camera.unproject_position(home.to_global(Vector3(0, 1.3, 0)))
	_check(middle.distance_to(root.get_visible_rect().size / 2.0) < 110.0, "das Aquarium ist in der Mitte des Bildes")
	rig.set_view(200.0, 60.0, 0.1)
	await _wait(2.0)
	_check(absf(rig.camera.position.z - rig.view.min_distance) < 0.05, "rundherum drehen und zoomen, mit Grenze")
	_calm(home)
	home.pet.walker.stop()
	home.pet.model.position = Vector3(1.0, 2.0, 0.2)
	await _wait(2.0)
	var fish := rig.camera.unproject_position(home.pet.model.global_position)
	_check(fish.distance_to(root.get_visible_rect().size / 2.0) < 160.0, "von nahem folgt sie dem Fisch auch nach oben (%s)" % fish.round())
	room.visit(room.home)
	await _wait(3.0)
	_check(absf(angle_difference(rig.rotation.y, before[0])) < 0.03 and absf(rig.rotation.x - before[1]) < 0.03 and absf(rig.camera.position.z - before[2]) < 0.1, "zurueck zur Ansicht von vorher")
	await _close_room(room)


func _test_tanks() -> void:
	print("Aquariengroessen")
	var room := await _open_with_fish()
	var home := room.home_of(FISH) as Aquarium
	var shop := room.state.shop
	var volume := 0.0
	for id: StringName in [&"tank_medium", &"tank_large", &"tank_premium"]:
		var old := home.size.x * home.size.y * (home.map as WaterMap).depth
		_check(shop.buy(Catalog.find(id)) == Shop.Result.OK, "%s gekauft" % id)
		await _wait(0.3)
		var piece := room.furnishing.find_role(&"tank")
		volume = home.size.x * home.size.y * (home.map as WaterMap).depth
		_check(piece.data.id == id and home.tank.id == id and volume > old * 1.3, "  es steht im Zimmer und hat mehr Wasser")
		_check(room.furnishing.fits(piece.data, piece.spot, piece.yaw, piece) and room.furnishing.placed.filter(func(p: Furnishing.Placed) -> bool: return p.data.role == &"tank").size() == 1, "  frei, und nur eines")
		_check(Vector2(home.global_position.x, home.global_position.z).distance_to(piece.spot) < 0.01, "  der Fisch zieht mit um")
		_check(home.furnishing.placed.size() == 4, "  die Einrichtung ist noch da")
	await _wait(2.0)
	_check(home.view().distance > home.animal.habitat.view.distance * 1.5, "die Kamera haelt mehr Abstand")
	var castle: FurnitureData = Catalog.find(&"deco_castle")
	shop.buy(castle)
	_check(home.furnishing.place(castle, home.furnishing.find_space(castle, Vector2(3, 0))) != null, "das Schloss passt hinein")
	home.pet.model.position = Vector3(4.2, 2.0, 1.5)
	room.state.inventory.equip(Catalog.find(&"tank_small"))
	await _wait(0.3)
	_check(home.tank.id == &"tank_small", "zurueck ins kleine Becken")
	_check(home.furnishing.placed.all(func(p: Furnishing.Placed) -> bool: return home.furnishing.fits(p.data, p.spot, p.yaw, p)), "alles darin steht richtig (%d Teile), der Rest ist im Lager" % home.furnishing.placed.size())
	_check(_sticks_out(home) <= 0.0, "der Fisch ist im Wasser")
	# Kein Platz fuer ein groesseres
	var plant: FurnitureData = Catalog.find(&"plant")
	for x in range(-9, 10):
		for z in range(-7, 8):
			room.furnishing.place(plant, Vector2(x, z) * 0.75, 0.0, false)
	room.state.inventory.equip(Catalog.find(&"tank_premium"))
	await _wait(0.2)
	_check(home.tank.id == &"tank_small" and room.state.inventory.equipped(&"tank").id == &"tank_small", "zu eng im Zimmer: Das kleine bleibt stehen")
	await _close_room(room)


func _test_furnishing() -> void:
	print("Aquarium einrichten")
	var room := await _open_with_fish()
	var home := room.home_of(FISH) as Aquarium
	var inside := home.furnishing
	var shop := room.state.shop
	room.hud._toggle_decorating()
	_check(room.decorator().active and room.decorator().furnishing == inside, "Einrichtungsmodus gilt dem Aquarium")
	var cave := inside.find(&"deco_cave")
	var lily: FurnitureData = Catalog.find(&"plant_floating")
	shop.buy(lily)
	var pad := inside.place(lily, cave.spot)
	_check(pad != null and absf(pad.node.position.y - (home.map as WaterMap).depth) < 0.01, "Schwimmpflanzen liegen auf dem Wasser, auch ueber der Hoehle")
	var stones := inside.find(&"deco_stones")
	_check(not inside.move(stones, cave.spot, 0.0), "Steine passen nicht in die Hoehle")
	_check(not inside.fits(stones.data, Vector2(-home.size.x / 2.0 + 0.8, -home.size.y / 2.0 + 0.6), 0.0, stones), "wo der Filter haengt, ist besetzt")
	_check(inside.move(stones, stones.spot + Vector2(-0.15, 0.7), PI / 2), "Steine verschieben und drehen")
	_check(inside.remove(inside.find(&"plant_small")) and room.state.inventory.count(&"plant_small") == 1, "Pflanze wegraeumen, sie liegt im Inventar")
	for i in 2:
		shop.buy(Catalog.find(&"plant_elodea"))
		inside.place(Catalog.find(&"plant_elodea"), inside.find_space(Catalog.find(&"plant_elodea"), Vector2(0, 1)))
	_check(inside.count(&"plant_elodea") == 2, "von Pflanzen darf man mehrere haben")
	for gravel: StringName in [&"gravel_color", &"gravel_dark", &"gravel_sand"]:
		shop.buy(Catalog.find(gravel))
		_check(home.bedding().id == gravel, "neuer Boden: %s" % gravel)
	shop.buy(Catalog.find(&"filter_premium"))
	_check(home.filter().id == &"filter_premium" and home.needs.steady_pace[&"water"] < 0.4, "Premium-Filter haelt das Wasser laenger klar")
	_check(home.lights().size() == 3, "drei Lichtstimmungen")
	shop.buy(Catalog.find(&"light_color"))
	_check(home.lights().size() == 5 and home.light == &"lagoon", "mit der Beleuchtung fuenf, und das Lagunenlicht ist an")
	var bubbler: FurnitureData = Catalog.find(&"bubbler")
	shop.buy(bubbler)
	var stone := inside.place(bubbler, inside.find_space(bubbler, Vector2(0, 1)))
	_check(stone != null, "Luftsprudler steht")
	await _wait(2.0)
	_check(home.bubbles.count() > 10, "und sprudelt (%d Blasen)" % home.bubbles.count())
	_check(room.furnishing.placed.all(func(p: Furnishing.Placed) -> bool: return p.data.habitat == &"living_room" or p.data.role == &"tank"), "im Wohnzimmer steht nichts davon")
	room.hud._toggle_decorating()
	var tank := room.furnishing.find_role(&"tank")
	var spot := room.furnishing.find_space(tank.data, Vector2(-2.0, 0.5), PI / 2)
	_check(room.furnishing.move(tank, spot, PI / 2), "das ganze Aquarium umstellen")
	await _wait(0.1)
	_check(Vector2(home.global_position.x, home.global_position.z).distance_to(spot) < 0.01 and absf(angle_difference(home.global_rotation.y, PI / 2)) < 0.01, "der Fisch zieht mit um")
	await _close_room(room)


func _test_hand() -> void:
	print("Hand am Aquarium")
	var room := await _open_with_fish()
	var home := room.home_of(FISH) as Aquarium
	await _wait(3.0)
	_calm(home)
	home.pet.walker.stop()
	home.pet.model.position = Vector3(-0.3, 1.5, 0.3)
	home.needs.set_value(&"affection", 40.0)
	home.needs.set_value(&"cleanliness", 30.0)
	await _wait(0.3)
	var fish := func() -> Vector2: return room.rig.camera.unproject_position(home.pet.model.global_position)
	for round in 4:
		await _drag(fish.call() + Vector2(-30, 0), fish.call() + Vector2(30, 0))
	_check(home.needs.value(&"affection") > 40.5, "Streicheln durch die Scheibe wirkt (%.1f)" % home.needs.value(&"affection"))
	room.hand().hold(Catalog.find(&"sponge"))
	await _wait(0.5)
	var glass := room.rig.camera.unproject_position(home.to_global(Vector3(1.2, 1.0, home.size.y / 2.0)))
	for round in 8:
		await _drag(glass + Vector2(-90, 0), glass + Vector2(90, 20))
	_check(home.needs.value(&"cleanliness") > 45.0, "der Schwamm macht die Scheibe sauber (%.0f)" % home.needs.value(&"cleanliness"))
	room.hand().hold(null)
	home.brain.process_mode = Node.PROCESS_MODE_INHERIT
	_finger(glass, true)
	await _wait(0.1)
	_finger(glass, false)
	_check(await _until(6.0, func() -> bool: return home.brain.is_doing(^"Investigate")), "Tippen ans Glas macht ihn neugierig")
	home.needs.set_value(&"hunger", 40.0)
	room.hud._care_pressed(&"feed")
	await _wait(0.2)
	var start: Vector2 = (room.hud.tray._row.get_child(0) as Control).get_global_rect().get_center()
	var had := room.state.inventory.count(&"fish_food_simple")
	await _drag(start, room.rig.camera.unproject_position(home.to_global(Vector3(-1.0, 1.5, 0.0))))
	_check(home.feeding.has_food() and room.state.inventory.count(&"fish_food_simple") == had - 1, "Futter aus der Leiste ins Wasser gezogen")
	room.hud._toggle_decorating()
	room.rig.snap()
	await process_frame
	var stones := home.furnishing.find(&"deco_stones")
	var old := stones.spot
	await _drag(room.rig.camera.unproject_position(home.to_global(Vector3(old.x, 0.3, old.y))), room.rig.camera.unproject_position(home.to_global(Vector3(-0.6, 0.0, 0.7))))
	_check(stones.spot.distance_to(old) > 0.8 and home.furnishing.fits(stones.data, stones.spot, stones.yaw, stones), "Steine mit dem Finger verschoben (%s)" % stones.spot.snappedf(0.1))
	await _close_room(room)


func _test_care() -> void:
	print("Wasserpflege und Licht")
	var room := await _open_with_fish()
	var home := room.home_of(FISH) as Aquarium
	var needs := home.needs
	var said: Array[String] = []
	home.care.said.connect(func(text: String) -> void: said.append(text))
	needs.set_value(&"water", 20.0)
	await _wait(0.2)
	_check(not home.pet.walker.may_run and home.pet.walker.pace < 1.0, "in truebem Wasser schwimmt er langsamer")
	needs.set_value(&"hunger", 80.0)
	_check(await _until(40.0, func() -> bool: return home.brain.is_doing(^"Beg")), "er bittet freundlich um frisches Wasser")
	room.hud._care_pressed(&"water")
	_check(needs.value(&"water") > 60.0 and not said.is_empty(), "Wasserwechsel hilft (%.0f)" % needs.value(&"water"))
	needs.set_value(&"water", 100.0)
	room.hud._care_pressed(&"water")
	_check(needs.value(&"water") >= 99.0, "klares Wasser muss man nicht wechseln")
	var seen: Array[StringName] = []
	for i in 3:
		room.hud._care_pressed(&"light")
		seen.append(home.light)
	_check(seen == [&"evening", &"moon", &"day"], "Licht wechselt Abend, Mond, Tag")
	needs.set_value(&"affection", 50.0)
	needs.set_value(&"energy", 80.0)
	room.hud._care_pressed(&"watch")
	_check(await _until(30.0, func() -> bool: return needs.value(&"affection") > 53.0), "Zuschauen macht ihn froh (%.1f)" % needs.value(&"affection"))
	needs.set_value(&"water", 100.0)
	var with_filter: float = needs.steady_pace[&"water"]
	needs.pass_time(600.0)
	_check(with_filter < 0.7 and needs.value(&"water") > 100.0 - 10.0, "Filter und Pflanzen halten das Wasser klar (%.0f nach 10 Minuten)" % needs.value(&"water"))
	for need in needs.list:
		needs.set_value(need.id, 0.0)
	await _wait(5.0)
	_check(home.pet.model.visible and home.needs.value(&"hunger") >= 0.0, "auch wenn alles leer ist, bleibt er da")
	await _close_room(room)


func _test_feeding() -> void:
	print("Fressen")
	for food: StringName in [&"fish_food_simple", &"fish_food_flakes"]:
		var room := await _open_with_fish()
		var home := room.home_of(FISH) as Aquarium
		room.state.shop.buy(Catalog.find(food))
		for need in home.needs.list:
			home.needs.set_value(need.id, 60.0)
		home.needs.set_value(&"hunger", 25.0)
		_check(home.care.feed(Catalog.find(food)), "%s faellt ins Wasser" % food)
		_check(home.feeding_place().bits.size() == FishFeeding.BITS, "  sechs Stueck")
		await _until(3.0, func() -> bool: return home.feeding_place().bits.all(func(bit: FishFeeding.Bit) -> bool: return bit.wet))
		_check(home.feeding_place().bits.all(func(bit: FishFeeding.Bit) -> bool: return bit.wet), "  alles schwimmt")
		var worst := 0.0
		var time := 0.0
		while home.feeding.has_food() and time < 50.0:
			await process_frame
			time += 1.0 / 30.0
			worst = maxf(worst, _sticks_out(home))
		_check(not home.feeding.has_food() and home.needs.value(&"hunger") > 25.0 + float(Catalog.find(food).effects[&"hunger"]) * 0.9, "  er holt jedes Stueck (%.0f s, Hunger %.0f)" % [time, home.needs.value(&"hunger")])
		_check(worst < 0.1, "  und bleibt dabei im Wasser (%.2f)" % worst)
		await _close_room(room)


func _test_activities() -> void:
	print("Was er alles tut")
	var room := await _open_with_fish()
	var home := room.home_of(FISH) as Aquarium
	room.state.shop.buy(Catalog.find(&"tank_large"))
	var castle: FurnitureData = Catalog.find(&"deco_castle")
	room.state.shop.buy(castle)
	home.furnishing.remove(home.furnishing.find(&"plant_small"))
	_check(home.furnishing.place(castle, home.furnishing.find_space(castle, Vector2(-1.3, 0.3))) != null, "Schloss im grossen Aquarium")
	var hide := home.brain.find(^"Hide")
	var visited: Array[StringName] = []
	hide.visited.connect(func(piece: Furnishing.Placed) -> void: visited.append(piece.data.role))
	_check(hide._places().size() == 2, "Hoehle und Schloss sind erreichbar (%d)" % hide._places().size())
	for i in 10:
		if visited.has(&"hide") and visited.has(&"arch"):
			break
		home.brain.request(^"Hide")
		await _until(5.0, func() -> bool: return home.brain.is_doing(^"Hide"))
		await _until(35.0, func() -> bool: return not home.brain.is_doing(^"Hide"))
	_check(visited.has(&"hide"), "er schaut aus der Hoehle")
	_check(visited.has(&"arch"), "er schwimmt durch das Schloss")
	for activity: NodePath in [^"BlowBubbles", ^"LookAround", ^"Investigate"]:
		home.brain.request(activity)
		_check(await _until(10.0, func() -> bool: return home.brain.is_doing(activity)), "%s" % activity)
		await _until(25.0, func() -> bool: return not home.brain.is_doing(activity))
	home.needs.set_value(&"energy", 20.0)
	home.care.send_to_bed()
	_check(await _until(30.0, func() -> bool: return home.care.is_asleep()), "er schlaeft ein")
	await _wait(8.0)
	_check(home.pet.model.position.y < 1.6 and home.needs.value(&"energy") > 20.0, "er ruht dicht ueber dem Boden (%.2f) und erholt sich" % home.pet.model.position.y)
	home.needs.set_value(&"energy", 90.0)
	home.care.wake()
	_check(await _until(15.0, func() -> bool: return not home.care.is_asleep()), "und wacht wieder auf")
	await _close_room(room)


## Verdeckt das Schloss den Fisch, bleibt es halb sichtbar; durch den Torbogen hindurch bleibt es ganz da.
func _test_see_through() -> void:
	print("Durchscheinende Deko")
	var room := await _open_with_fish()
	var home := room.home_of(FISH) as Aquarium
	room.state.shop.buy(Catalog.find(&"tank_large"))
	var data: FurnitureData = Catalog.find(&"deco_castle")
	room.state.shop.buy(data)
	home.furnishing.remove(home.furnishing.find(&"plant_small"))
	var castle := home.furnishing.place(data, home.furnishing.find_space(data, Vector2(-1.3, 0.3)))
	await _wait(3.0)
	_calm(home)
	home.pet.walker.stop()
	home.pet.walker.process_mode = Node.PROCESS_MODE_DISABLED
	room.rig.set_view(0.0, 3.0, 2.5)
	var middle := Vector3(castle.spot.x, 0.0, castle.spot.y)
	home.pet.model.position = middle + Vector3(-0.85, 0.9, -1.0)
	await _wait(2.5)
	_check(room.see_through.is_faded(castle) and absf(float(room.see_through._fading[castle][0]) - 0.5) < 0.01, "Fisch hinter dem Turm: das Schloss ist halb durchscheinend, nicht weg")
	home.pet.model.position = middle + Vector3(-0.85, 0.9, 1.1)
	await _wait(0.4)
	_check(room.see_through.is_faded(castle), "  es bleibt noch kurz so und flackert nicht")
	await _wait(2.5)
	_check(not room.see_through.is_faded(castle), "Fisch davor: wieder ganz da")
	home.pet.model.position = middle + Vector3(0.0, 3.0, -0.8)
	await _wait(2.5)
	_check(not room.see_through.is_faded(castle), "Fisch ueber der Mauer: bleibt ganz da")
	await _close_room(room)


## Zwei Minuten Alltag in zwei Becken: nie durch die Scheibe, nie durch Deko, und es wird wirklich in drei Richtungen geschwommen.
func _test_swimming() -> void:
	print("Freies Schwimmen")
	for tank: StringName in [&"tank_small", &"tank_premium"]:
		var room := await _open_with_fish()
		var home := room.home_of(FISH) as Aquarium
		if tank != home.tank.id:
			room.state.shop.buy(Catalog.find(tank))
		await _wait(1.0)
		var body := home.pet.model
		var low := Vector3.INF
		var high := -Vector3.INF
		var worst := 0.0
		var jump := 0.0
		var in_rock := 0
		var way := 0.0
		var last := body.position
		var turned := body.rotation.y
		var spin := 0.0
		var stones := home.furnishing.find(&"deco_stones")
		for i in 3600:
			await process_frame
			if i % 900 == 0:
				for need in home.needs.list:
					home.needs.set_value(need.id, 75.0)
			var at := body.position
			low = low.min(at)
			high = high.max(at)
			worst = maxf(worst, _sticks_out(home))
			jump = maxf(jump, at.distance_to(last))
			way += at.distance_to(last)
			spin = maxf(spin, absf(angle_difference(turned, body.rotation.y)))
			turned = body.rotation.y
			last = at
			var beside := (Vector2(at.x, at.z) - stones.spot).rotated(stones.yaw)
			if absf(beside.x) < 0.6 and absf(beside.y) < 0.4 and at.y < stones.bounds.end.y:
				in_rock += 1
		var span := high - low
		_check(worst < 0.1, "%s: kein Teil ragt durchs Glas (%.2f)" % [tank, worst])
		_check(in_rock == 0, "  nie durch die Steine (%d Bilder)" % in_rock)
		_check(jump < 0.12 and spin < 0.35, "  ohne Spruenge (%.3f, Drehung %.2f)" % [jump, spin])
		_check(way > 12.0 and span.x > 1.5 and span.y > 0.7 and span.z > 0.6, "  kreuz und quer, %.0f m weit, Raum %s" % [way, span.snappedf(0.1)])
		await _close_room(room)


func _test_three_pets() -> void:
	print("Drei Tiere")
	var room := await _open_with_fish()
	var fish := room.home_of(FISH) as Aquarium
	room.state.inventory.earn(1000)
	_check(room.state.shop.buy(Catalog.find(&"pet_hamster")) == Shop.Result.OK and room.homes.size() == 3, "Hamster zieht neben dem Aquarium ein")
	var hamster := room.home_of(&"hamster") as Enclosure
	var litter := hamster.bedding()
	room.state.shop.buy(Catalog.find(&"gravel_dark"))
	_check(fish.bedding().id == &"gravel_dark" and hamster.bedding() == litter, "neuer Kies laesst die Einstreu in Ruhe")
	room.state.shop.buy(Catalog.in_category(CATEGORY.BEDDING, &"hamster_cage").filter(func(item: ItemData) -> bool: return item != litter)[0])
	_check(fish.bedding().id == &"gravel_dark" and hamster.bedding() != litter, "und umgekehrt")
	for i in 9:
		room.visit(room.homes[i % 3])
		await _wait(0.3)
	for home in room.homes:
		room.visit(home)
		await _wait(2.5)
		_check(room.current == home and not room.rig.is_gliding() and room.hand().pet == home.pet, "Wechsel zu %s" % home.pet_name)
	var buttons := room.hud._buttons
	room.visit(fish)
	await process_frame
	_check(buttons[&"water"].visible and buttons[&"light"].visible and not buttons[&"brush"].visible, "am Aquarium gibt es Wasser und Licht statt Buerste")
	room.visit(room.home)
	await process_frame
	_check(not buttons[&"water"].visible and not buttons[&"light"].visible and buttons[&"brush"].visible, "beim Fuchs wieder die Buerste")
	await _close_room(room)


func _test_reload() -> void:
	print("Spielstand")
	var room := await _open_with_fish()
	var home := room.home_of(FISH) as Aquarium
	for id: StringName in [&"tank_medium", &"gravel_sand", &"filter_premium", &"light_color", &"plant_floating"]:
		room.state.shop.buy(Catalog.find(id))
	var lily: FurnitureData = Catalog.find(&"plant_floating")
	home.furnishing.place(lily, home.furnishing.find_space(lily, Vector2(1, 0.5)))
	home.show_light(&"coral")
	home.needs.set_value(&"water", 44.0)
	home.needs.set_value(&"hunger", 33.0)
	_calm(home)
	home.feeding.fill_food(Catalog.find(&"fish_food_simple"))
	var stood := home.furnishing.placed.map(func(p: Furnishing.Placed) -> Array: return [p.data.id, p.spot.snappedf(0.01)])
	await _close_room(room)
	room = await _open_room()
	home = room.home_of(FISH) as Aquarium
	_check(home != null and room.homes.size() == 2, "der Goldfisch ist wieder da")
	_check(home.tank.id == &"tank_medium" and room.furnishing.find_role(&"tank").data.id == &"tank_medium", "im mittleren Aquarium")
	_check(home.bedding().id == &"gravel_sand" and home.filter().id == &"filter_premium", "Sand und Premium-Filter")
	_check(home.light == &"coral", "Licht: %s" % home.light)
	_check(absf(home.needs.value(&"water") - 44.0) < 1.0 and absf(home.needs.value(&"hunger") - 33.0) < 1.0, "Wasserqualitaet und Hunger")
	_check(home.furnishing.placed.map(func(p: Furnishing.Placed) -> Array: return [p.data.id, p.spot.snappedf(0.01)]) == stood, "jede Deko an ihrem Platz")
	_check(home.feeding.has_food(), "das Futter schwimmt noch im Wasser")
	_check(_sticks_out(home) <= 0.05, "Blubb ist im Wasser")
	await _close_room(room)
