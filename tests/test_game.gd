extends SceneTree
## Prueft die Spielregeln ohne Fenster: Beduerfnisse, Abwesenheit, Shop, Inventar, Spielstand, Einrichtung, Verhalten.
##   godot --headless --fixed-fps 30 --path . --script res://tests/test_game.gd

const ROOM := "res://game/room/living_room.tscn"

var _failed := 0
var _save := "user://test_%d.json" % OS.get_process_id()


func _initialize() -> void:
	_test_catalog()
	_test_needs()
	_test_shop()
	_test_bond()
	_test_save_file()
	_test_map()
	await _test_room()
	await _test_care()
	await _test_hand()
	await _test_restart()
	await _test_low_needs()
	for ending: String in ["", ".bak", ".new"]:
		if FileAccess.file_exists(_save + ending):
			DirAccess.remove_absolute(_save + ending)
	print("ERGEBNIS: %s" % ("OK" if _failed == 0 else "%d Fehler" % _failed))
	quit(mini(_failed, 1))


func _check(ok: bool, what: String) -> void:
	print("  [%s] %s" % ["ok" if ok else "FEHLER", what])
	if not ok:
		_failed += 1


func _test_catalog() -> void:
	print("Gegenstaende")
	var all := Catalog.all()
	var broken := all.filter(func(item: ItemData) -> bool:
		return item.id == &"" or item.title == "" or item.description == "" or (item.model == null and not item is SurfaceData and not item is PetItemData) or item.icon == null or item.price < 0)
	_check(all.size() >= 30 and broken.is_empty(), "%d Gegenstaende, alle mit Name, Text, Preis, Modell und Bild" % all.size())
	for wanted: Array in [[ItemData.Category.BOWL, 5], [ItemData.Category.FOOD, 5], [ItemData.Category.ACCESSORY, 6], [ItemData.Category.TOY, 5], [ItemData.Category.CARE, 3], [ItemData.Category.SURFACE, 11]]:
		var sold := Catalog.in_category(wanted[0]).filter(func(item: ItemData) -> bool: return item.for_sale)
		_check(sold.size() == wanted[1], "%s: %d im Shop" % [ItemData.CATEGORY_NAMES[wanted[0]], sold.size()])
	_check(Catalog.in_category(ItemData.Category.FOOD).all(func(item: ItemData) -> bool: return item.fill_model != null and item.portions > 0),
			"Futter hat Portionen und eine Fuellung fuer den Napf")


func _make_needs() -> PetNeeds:
	var needs := PetNeeds.new()
	for id: String in ["hunger", "thirst", "energy", "joy", "cleanliness", "affection"]:
		needs.list.append(load("res://game/data/needs/%s.tres" % id))
	needs.reset()
	return needs


func _test_needs() -> void:
	print("Beduerfnisse")
	var needs := _make_needs()
	needs.add(&"hunger", 500.0)
	_check(needs.value(&"hunger") == 100.0, "nie ueber 100")
	needs.add(&"hunger", -500.0)
	_check(needs.value(&"hunger") == 0.0, "nie unter 0")
	needs.set_value(&"hunger", NAN)
	_check(needs.value(&"hunger") == 0.0, "ungueltige Zahl wird ignoriert")
	needs.reset()
	var before := needs.value(&"hunger")
	needs.pass_time(60.0)
	var loss := before - needs.value(&"hunger")
	_check(loss > 0.0 and loss < 2.5, "eine Minute Spielzeit kostet nur %.1f Punkte" % loss)
	for days: float in [0.1, 1.0, 30.0, 4000.0]:
		needs.reset()
		needs.pass_absence(days * 86400.0)
		var worst := 100.0
		for need in needs.list:
			worst = minf(worst, needs.value(need.id))
		_check(worst >= PetNeeds.ABSENCE_FLOOR, "%s Tage weg: kein Wert unter %.0f" % [days, worst])
	_check(needs.value(&"energy") == 100.0, "nach der Pause ausgeschlafen")
	needs.set_value(&"joy", 20.0)
	needs.pass_absence(1e6)
	_check(needs.value(&"joy") == 20.0, "ein schon niedriger Wert faellt in der Abwesenheit nicht weiter")
	needs.pass_absence(-500.0)
	_check(needs.value(&"joy") == 20.0, "zurueckgestellte Uhr schadet nicht")
	needs.free()


func _test_shop() -> void:
	print("Shop und Inventar")
	var inventory := Inventory.new()
	var shop := Shop.new()
	shop.inventory = inventory
	var ball := Catalog.find(&"toy_ball")
	var food := Catalog.find(&"food_dry")
	inventory.add(food.id, 1)
	_check(shop.buy(ball) == Shop.Result.TOO_EXPENSIVE and not inventory.owns(ball.id), "ohne Muenzen kein Kauf")
	inventory.earn(ball.price + food.price)
	_check(shop.buy(ball) == Shop.Result.OK and inventory.owns(ball.id) and inventory.coins == food.price, "Kauf zieht genau den Preis ab")
	_check(shop.buy(ball) == Shop.Result.ALREADY_OWNED and inventory.coins == food.price, "Dauerhaftes nur einmal, nichts wird abgezogen")
	shop.buy(food)
	_check(inventory.count(food.id) == 1 + food.portions and inventory.coins == 0, "Futter kommt in Portionen")
	_check(shop.buy(Catalog.find(&"bed_basic")) == Shop.Result.NOT_FOR_SALE, "Unverkaeufliches bleibt unverkaeuflich")
	inventory.take(food.id, inventory.count(food.id))
	_check(not inventory.take(food.id), "mehr als da ist geht nicht")
	_check(shop.price_of(food) == 0 and shop.buy(food) == Shop.Result.OK, "ohne Futter und Geld gibt es Trockenfutter geschenkt")
	_check(shop.price_of(food) == food.price, "danach kostet es wieder")
	inventory.add(&"collar_red")
	inventory.equip(Catalog.find(&"collar_red"))
	inventory.equip(Catalog.find(&"collar_gold"))
	_check(inventory.equipped(&"collar").id == &"collar_red", "nur Eigenes laesst sich anlegen")
	var copy := Inventory.new()
	var saved := inventory.to_save()
	saved.items["aus_der_zukunft"] = 3
	copy.from_save(JSON.parse_string(JSON.stringify(saved)))
	_check(copy.count(food.id) == food.portions and copy.owns(ball.id) and copy.is_equipped(Catalog.find(&"collar_red")), "Inventar uebersteht Speichern und Laden")
	_check(copy.to_save().items.get("aus_der_zukunft") == 3, "unbekannte Gegenstaende gehen nicht verloren")
	for node: Node in [inventory, shop, copy]:
		node.free()


func _test_bond() -> void:
	print("Freundschaft")
	var bond := Bond.new()
	_check(bond.level() == 1, "beginnt mit Stufe 1")
	var seen := 1
	for i in 400:
		var before := bond.level()
		bond.grow(10.0)
		seen = maxi(seen, bond.level())
		if bond.level() < before or bond.progress() < 0.0 or bond.progress() > 1.0:
			_check(false, "Stufe %d, Fortschritt %.2f" % [bond.level(), bond.progress()])
	_check(seen == Bond.HIGHEST_LEVEL, "erreicht Stufe %d" % seen)
	bond.grow(-50.0)
	_check(bond.level() == Bond.HIGHEST_LEVEL, "wird nie kleiner")
	bond.free()


func _test_save_file() -> void:
	print("Spielstand-Datei")
	_check(SaveFile.read(_save).is_empty(), "ohne Datei leer")
	_check(SaveFile.write(_save, {"a": 1}) and SaveFile.write(_save, {"a": 2}) and SaveFile.read(_save).a == 2, "schreiben und lesen")
	var file := FileAccess.open(_save, FileAccess.WRITE)
	file.store_string('{"a": 3, "kap')
	file.close()
	_check(SaveFile.read(_save).get("a") == 1, "beschaedigte Datei: die Sicherung springt ein")
	SaveFile.write(_save, {"a": 4})
	_check(FileAccess.get_file_as_string(_save + ".bak").contains("1"), "Beschaedigtes ersetzt nie die Sicherung")
	for ending: String in ["", ".bak"]:
		DirAccess.remove_absolute(_save + ending)


func _test_map() -> void:
	print("Wege")
	var map := RoomMap.new(Vector2(8.8, 7.0), 0.42)
	map.set_obstacles([[Vector2(0, 0), Vector2(1.0, 5.0), 0.0]])
	var path := map.find_path(Vector2(-2, 0), Vector2(2, 0))
	var at := Vector2(-2, 0)
	var clear := true
	for point in path:
		for i in 21:
			var p := at.lerp(point, i / 20.0)
			clear = clear and not (absf(p.x) < 0.6 and absf(p.y) < 2.6)
		at = point
	_check(clear and at == Vector2(2, 0) and path.size() >= 3, "geht um ein Hindernis herum (%d Ecken)" % path.size())
	_check(map.is_free(map.nearest_free(Vector2.ZERO)), "findet neben einem Hindernis freien Boden")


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


## Wartet Spielzeit, hoechstens limit Sekunden; true, sobald done stimmt.
func _until(limit: float, done: Callable) -> bool:
	for i in roundi(limit * 30.0):
		if done.call():
			return true
		await process_frame
	return done.call()


func _test_room() -> void:
	print("Wohnzimmer")
	seed(3)
	var room := await _open_room()
	_check(room.state.is_new_game and room.state.inventory.coins == 1000, "neuer Spielstand mit Startmuenzen")
	_check(room.furnishing.placed.size() == LivingRoom.START_ROOM.size(), "Einrichtung steht")
	for piece in room.furnishing.placed:
		_check(room.furnishing.fits(piece.data, piece.spot, piece.yaw, piece), "%s passt an seinen Platz" % piece.data.title)
	var map := room.world.map
	for goal: Vector2 in [room.feeding.food_spot(0.47).spot, room.feeding.water_spot(0.47).spot, room.world.bed().spot]:
		var path := map.find_path(room.pet.spot(), goal)
		_check(path[-1] == goal and path[-1].distance_to(path[-2] if path.size() > 1 else room.pet.spot()) < 8.0, "Weg zu %s" % goal.snappedf(0.1))

	var furnishing := room.furnishing
	var table: FurnitureData = Catalog.find(&"table")
	furnishing.remove(furnishing.find(&"table"))
	_check(furnishing.place(table, Vector2(-3.0, -4.7)) == null, "nichts laesst sich ins Sofa stellen")
	_check(furnishing.place(table, Vector2(7.2, 0)) == null, "nichts ragt durch die Wand")
	var piece := furnishing.place(table, Vector2(0.6, 1.9), deg_to_rad(45))
	_check(piece != null and not map.is_free(Vector2(0.6, 1.9)), "Tisch steht, das Tier geht darum herum")
	_check(furnishing.move(piece, Vector2(1.2, 1.9), 0.0) and map.is_free(Vector2(-0.3, 1.9)), "Verschieben gibt den alten Platz frei")
	_check(not furnishing.remove(furnishing.find_role(&"bed")), "das Koerbchen laesst sich nicht wegraeumen")
	_check(furnishing.remove(piece) and map.is_free(Vector2(1.2, 1.9)), "Wegraeumen")
	room.decorator().active = true
	_check(room.decorator().bring(table, Vector2(0, 1)) and room.decorator().in_storage(table) == 0, "Moebel aus dem Lager aufstellen")
	for i in 8:
		room.decorator().rotate_selected()
	var turned: Furnishing.Placed = room.decorator().selected
	_check(turned != null and furnishing.fits(turned.data, turned.spot, turned.yaw, turned), "achtmal drehen, steht immer noch frei")
	room.decorator().store_selected()
	_check(room.decorator().in_storage(table) == 1, "wieder im Lager")
	room.decorator().active = false
	await _close_room(room)


func _test_care() -> void:
	print("Pflege")
	seed(4)
	var room := await _open_room()
	var needs := room.state.needs
	var care := room.care
	needs.set_value(&"hunger", 30.0)
	needs.set_value(&"thirst", 30.0)
	var coins := room.state.inventory.coins
	_check(care.feed(Catalog.find(&"food_dry")) and room.feeding.has_food() and room.state.inventory.count(&"food_dry") == 4, "Futter kommt in den Napf")
	_check(not care.feed(Catalog.find(&"food_dry")) and room.state.inventory.count(&"food_dry") == 4, "voller Napf verschwendet nichts")
	_check(await _until(30, func() -> bool: return room.pet.life.is_eating()), "geht hin und frisst")
	var mouth := room.pet.skeleton.global_transform * room.pet.skeleton.get_bone_global_pose(room.pet.skeleton.find_bone("nose")).origin
	_check(Vector2(mouth.x, mouth.z).distance_to(Vector2(room.feeding.food_position().x, room.feeding.food_position().z)) < 0.16, "die Schnauze ist ueber dem Napf")
	_check(await _until(20, func() -> bool: return not room.feeding.has_food()), "Napf leer")
	_check(absf(needs.value(&"hunger") - 65.0) < 2.0, "Hunger gestillt (%.0f)" % needs.value(&"hunger"))
	_check(room.state.inventory.coins > coins, "gute Pflege bringt Muenzen")
	room.feeding.water_level = 0.0
	care.give_water()
	_check(await _until(40, func() -> bool: return needs.value(&"thirst") > 75.0), "trinkt, wenn man Wasser gibt (%.0f)" % needs.value(&"thirst"))
	_check(room.feeding.water_level < 0.7, "das Wasser wird weniger")
	needs.set_value(&"energy", 60.0)
	care.send_to_bed()
	_check(await _until(40, func() -> bool: return care.is_asleep() and room.pet.life.posture == &"sleep"), "geht schlafen")
	_check(room.pet.spot().distance_to(room.world.bed().spot) < 0.1 and room.pet.model.position.y > 0.05, "liegt im Koerbchen")
	_check(await _until(90, func() -> bool: return needs.value(&"energy") > 98.0), "schlaeft sich aus")
	_check(await _until(15, func() -> bool: return room.pet.life.posture == &"stand"), "wacht auf")
	var joy := needs.value(&"joy")
	needs.set_value(&"joy", 50.0)
	care.play_with(Catalog.find(&"toy_ball"), Vector3(0.5, 0.9, 1.0))
	_check(await _until(60, func() -> bool: return needs.value(&"joy") > 68.0), "spielt mit dem Ball (%.0f, vorher %.0f)" % [needs.value(&"joy"), joy])
	_check(room.world.map.keep_inside(room.toys.spot()) == room.toys.spot(), "der Ball bleibt im Zimmer")
	room.state.inventory.earn(1000)
	room.state.shop.buy(Catalog.find(&"collar_bow"))
	_check(room.pet.skeleton.get_node("Collar").get_child_count() == 1, "neues Halsband wird gleich getragen")
	_check(room.shell.wallpaper.id == &"wall_stripes" and room.shell.flooring.id == &"floor_oak" and room.state.inventory.owns(&"floor_oak"), "Tapete und Boden vom Anfang gehoeren dazu")
	room.hud.panel.open(true, ItemData.Category.SURFACE)
	for id: StringName in [&"wall_stars", &"floor_tiles"]:
		room.state.inventory.earn(Catalog.find(id).price)
		room.hud.panel._buy(Catalog.find(id))
	await process_frame
	_check(room.shell.wallpaper.id == &"wall_stars" and room.shell.flooring.id == &"floor_tiles" and not room.hud.panel.visible, "neue Tapete und neuer Boden sind gleich im Zimmer")
	for item in Catalog.in_category(ItemData.Category.SURFACE):
		room.shell.use(item as SurfaceData)
	room.shell.use(Catalog.find(&"wall_stars") as SurfaceData)
	room.shell.use(Catalog.find(&"floor_tiles") as SurfaceData)
	await process_frame
	_check(room.shell._papers.size() == 4 and room.shell.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D).size() == 1, "beim Wechseln bleibt nichts Altes liegen")
	room.state.shop.buy(Catalog.find(&"fountain"))
	_check(room.feeding.water_bowl_item().id == &"fountain" and room.feeding.has_water(), "Trinkbrunnen steht und laeuft")
	room.state.inventory.add(&"shelf")
	await _close_room(room)


## Echte Mauseingaben: streicheln, buersten, antippen.
func _test_hand() -> void:
	print("Hand im Raum")
	seed(6)
	var room := await _open_room()
	await _until(10, func() -> bool: return not room.pet.walker.is_busy() and not room.pet.life.is_moving())
	room.rig.set_view(0, 15, 3)
	room.rig.snap()
	await process_frame
	var needs := room.state.needs
	needs.set_value(&"affection", 40.0)
	needs.set_value(&"cleanliness", 20.0)
	await _swipe(room, 40)
	_check(needs.value(&"affection") > 45.0, "Streicheln staerkt die Zuneigung (%.0f)" % needs.value(&"affection"))
	_check(needs.value(&"cleanliness") < 21.0, "die Hand allein macht nicht sauber")
	room.hand().hold(Catalog.find(&"brush"))
	await _swipe(room, 40)
	var brushed := needs.value(&"cleanliness")
	_check(brushed > 24.0, "Buersten macht sauber (%.0f)" % brushed)
	room.state.inventory.add(&"shampoo", 2)
	room.hand().hold(Catalog.find(&"shampoo"))
	await _swipe(room, 40)
	_check(needs.value(&"cleanliness") > brushed + 8.0 and room.state.inventory.count(&"shampoo") < 2, "Shampoo waescht und wird verbraucht")
	room.hand().hold(null)
	needs.set_value(&"cleanliness", 90.0)
	var before := needs.value(&"affection")
	_mouse(Vector2(20, 400), true)
	for i in 10:
		_move(Vector2(20 + i * 5, 400), Vector2(5, 0))
		await process_frame
	_mouse(Vector2(65, 400), false)
	_check(needs.value(&"affection") <= before + 0.01, "neben dem Tier dreht sich nur die Kamera")
	# Mit dem Finger: Futter aus der Leiste in den Napf ziehen
	needs.set_value(&"hunger", 40.0)
	room.feeding.clear_food()
	room.rig.reset_view()
	room.rig.snap()
	room.hud._care_pressed(&"feed")
	for i in 3:
		await process_frame
	var tile: Control = room.hud.tray._row.get_child(0)
	var start := tile.get_global_rect().get_center()
	var bowl := room.rig.camera.unproject_position(room.feeding.food_position())
	var had := room.state.inventory.count(&"food_dry")
	_finger(start, true)
	await process_frame
	await process_frame
	_check(room.hand().tool == Catalog.find(&"food_dry"), "Beruehren nimmt das Futter in die Hand")
	for i in 11:
		var at := start.lerp(bowl, i / 10.0)
		var drag := InputEventScreenDrag.new()
		drag.position = root.get_final_transform() * at
		drag.relative = (bowl - start) / 10.0
		Input.parse_input_event(drag)
		await process_frame
	_finger(bowl, false)
	await process_frame
	await process_frame
	_check(room.feeding.has_food() and room.state.inventory.count(&"food_dry") == had - 1 and room.hand().tool == null, "in den Napf gezogen, genau eine Portion verbraucht")
	await _close_room(room)


func _finger(at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = root.get_final_transform() * at
	event.pressed = pressed
	Input.parse_input_event(event)


func _swipe(room: LivingRoom, steps: int) -> void:
	for i in steps:
		var at := room.rig.camera.unproject_position(room.pet.skeleton.global_transform * room.pet.skeleton.get_bone_global_pose(room.pet.skeleton.find_bone("chest")).origin)
		at += Vector2(sin(i * 0.6) * 35.0, 0)
		if i == 0:
			_mouse(at, true)
		_move(at, Vector2(8, 0))
		await process_frame
		if i == steps - 1:
			_mouse(at, false)
	await process_frame


func _mouse(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	event.global_position = at
	root.push_input(event, true)


func _move(at: Vector2, relative: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	event.relative = relative
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event, true)


func _test_restart() -> void:
	print("Neustart")
	var saved := SaveFile.read(_save)
	var room := await _open_room()
	var inventory := room.state.inventory
	_check(not room.state.is_new_game and inventory.coins == int(saved.inventory.coins), "Muenzen sind noch da")
	_check(inventory.owns(&"collar_bow") and inventory.owns(&"fountain") and inventory.owns(&"shelf") and inventory.equipped(&"collar").id == &"collar_bow", "Gekauftes ist noch da und angelegt")
	_check(room.shell.wallpaper.id == &"wall_stars" and room.shell.flooring.id == &"floor_tiles", "Tapete und Boden wie zuvor")
	_check(absf(room.state.needs.value(&"affection") - float(saved.needs.affection)) < 1.0, "Beduerfnisse wie zuvor")
	_check(room.furnishing.placed.size() == saved.furniture.placed.size() and room.furnishing.placed.size() > 10 and room.toys.has_toy(), "Einrichtung und Spielzeug wie zuvor")
	_check(room.state.bond.points > 0.0, "die Freundschaft bleibt")
	await _close_room(room)


func _test_low_needs() -> void:
	print("Niedrige Werte")
	seed(8)
	var room := await _open_room()
	var needs := room.state.needs
	for need in needs.list:
		needs.set_value(need.id, 90.0)
	room.feeding.clear_food()
	needs.set_value(&"hunger", 20.0)
	_check(await _until(60, func() -> bool: return room.brain.is_doing(^"Beg")), "hungrig vor leerem Napf: bittet um Futter")
	_check(await _until(40, func() -> bool: return room.pet.behaviour_mood == &"sad"), "schaut traurig")
	needs.set_value(&"hunger", 90.0)
	needs.set_value(&"energy", 15.0)
	await process_frame
	_check(not room.pet.walker.may_run and room.pet.walker.pace < 1.0, "muede: rennt nicht und geht langsamer")
	_check(await _until(90, func() -> bool: return room.pet.life.posture == &"sleep"), "geht von selbst schlafen")
	needs.set_value(&"cleanliness", 0.0)
	var fur: FurShells = room.pet.model.get_node("BodyFur")
	_check(fur.comb_strength < 0.2, "ungepflegt: Fell zerzaust")
	needs.set_value(&"cleanliness", 100.0)
	_check(is_equal_approx(fur.comb_strength, 0.9), "gepflegt: Fell glatt wie im Original")
	# Durchscheinende Moebel: Sessel zwischen Kamera und Tier
	room.brain.interrupt()
	room.brain.process_mode = Node.PROCESS_MODE_DISABLED
	var chair := room.furnishing.placed.filter(func(piece: Furnishing.Placed) -> bool: return piece.data.id == &"armchair")[0] as Furnishing.Placed
	var see: SeeThrough = room.get_node("SeeThrough")
	room.pet.place(chair.spot + Vector2(-1.4, 0), 0.0)
	room.rig.set_view(90, 8, 5)
	room.rig.snap()
	_check(await _until(2, func() -> bool: return see.is_faded(chair)), "Sessel vor dem Tier wird durchscheinend")
	room.rig.set_view(-90, 20, 5)
	room.rig.snap()
	_check(await _until(2, func() -> bool: return not see.is_faded(chair)) and PropLook.meshes(chair.node)[0].get_surface_override_material(0) == PropLook.material(PropLook.meshes(chair.node)[0].mesh.surface_get_material(0).resource_name), "und danach wieder wie vorher")
	room.pet.life.go_to(&"sleep")
	_check(await _until(20, func() -> bool: return room.sounds._sleep_music.playing and not room.sounds._music.playing), "schlaeft: Schlafmusik statt Spielmusik")
	room.pet.life.go_to(&"stand")
	_check(await _until(20, func() -> bool: return room.sounds._music.playing and not room.sounds._sleep_music.playing), "wach: wieder Spielmusik")
	room.brain.process_mode = Node.PROCESS_MODE_INHERIT
	room.sounds.next_mode()
	room.sounds.next_mode()
	_check(room.sounds.mode == RoomSounds.Mode.SILENT and not room.sounds._music.playing and room.sounds.to_save().mode == 2, "Ton laesst sich ausschalten")
	# Ein Halt im unguenstigsten Augenblick darf nicht verloren gehen, sonst rennt er ohne Ziel weiter
	room.brain.set_process(false)
	var runaways := []
	for after in range(0, 60, 3):
		room.pet.walker.stop()
		await _until(8, func() -> bool: return room.pet.life.posture == &"stand" and not room.pet.life.is_moving() and not room.pet.life.is_acting())
		room.pet.place(room.world.map.nearest_free(Vector2(1.0, 1.5)), randf() * TAU)
		room.pet.life.turn(90.0)
		for i in 2:
			await process_frame
		room.pet.walker.go(room.world.map.nearest_free(room.pet.spot() + Vector2(room.pet.model.basis.z.x, room.pet.model.basis.z.z) * 3.0), NAN, false, true)
		for i in after:
			await process_frame
		if after % 2 == 0:
			room.pet.walker.stop()
		else:
			room.pet.walker.face(0.0)
		if not await _until(9, func() -> bool: return not room.pet.walker.is_busy() and room.pet.life.posture == &"stand" and not room.pet.life.is_moving() and not room.pet.life.is_acting()):
			runaways.append(after)
			continue
		var stands := room.pet.spot()
		for i in 45:
			await process_frame
		if room.pet.spot().distance_to(stands) > 0.05:
			runaways.append(after)
	_check(runaways.is_empty(), "ein Halt gilt immer, auch beim Losrennen %s" % [runaways])
	room.brain.set_process(true)
	# Es kommt zum Kind, nicht zur Wand, hinter der die Kamera steht
	var astray := []
	var unseen := []
	for yaw in range(0, 360, 45):
		for distance: float in [6.0, 10.5, 17.0]:
			room.rig.set_view(yaw, 25.0, distance)
			room.rig.snap()
			var spot := room.world.spot_near_player()
			var apart := minf(room.shell.size.x / 2.0 - absf(spot.x), room.shell.size.y / 2.0 - absf(spot.y))
			var on_screen := room.rig.camera.unproject_position(Vector3(spot.x, 0.4, spot.y)) / root.get_visible_rect().size
			if apart < 1.6:
				astray.append([yaw, distance, spot])
			if not Rect2(0.1, 0.15, 0.8, 0.7).has_point(on_screen):
				unseen.append([yaw, distance, spot, on_screen])
	# Steht dort ein Sofa, weicht er daneben aus
	_check(astray.is_empty() and unseen.size() <= 1, "gerufen kommt er ins Bild und nicht an die Wand %s %s" % [astray, unseen])
	room.rig.reset_view()
	room.rig.snap()
	# Lange sich selbst ueberlassen: Nichts darf haengenbleiben oder entgleisen
	var doings := {}
	room.brain.activity_changed.connect(func(activity: PetActivity) -> void: doings[activity.name] = true)
	var outside := false
	for i in 30 * 360:
		if i % 1200 == 0:
			room.feeding.fill_water()
			room.feeding.fill_food(Catalog.find(&"food_wet"))
			for need in needs.list:
				needs.set_value(need.id, randf_range(25.0, 100.0))
		await process_frame
		# Tagsueber geht er auch von selbst in den Garten; auf dem Weg durch die Tuer ist er kurz zwischen beiden Karten
		var in_the_door: bool = room.pet.walker.room is WorldMap and absf(room.pet.spot().x - Garden.HERE.x) < 0.5
		outside = outside or not in_the_door and room.world.map.keep_inside(room.pet.spot()) != room.pet.spot()
	_check(doings.size() >= 5 and not outside, "sechs Minuten allein: %s" % ", ".join(doings.keys()))
	await _close_room(room)
