extends SceneTree
## Prueft das vierte Haustier im Spiel: Kauf, Voliere, Fliegen, Pflegen, Einrichten, Spielstand.
##   godot --headless --fixed-fps 30 --path . --script res://tests/test_parrot_home.gd [-- 1|2|3]
## 1 bis 3 sind Teile, die gleichzeitig laufen koennen.

const ROOM := "res://game/room/living_room.tscn"
const BIRD := &"parrot"
const CATEGORY := ItemData.Category

var _failed := 0
var _save := "user://test_p%d.json" % OS.get_process_id()


func _initialize() -> void:
	seed(4)
	var part := OS.get_cmdline_user_args()
	var all := part.is_empty()
	if all or "1" in part:
		_test_shop_goods()
		await _test_buying()
		await _test_no_space()
		await _test_camera()
		await _test_sizes()
	if all or "2" in part:
		await _test_hand()
		await _test_care()
		await _test_furnishing()
		await _test_mimic()
		await _test_reload()
	if all or "3" in part:
		await _test_flying()
		await _test_everyday()
		await _test_four_pets()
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


func _tap(at: Vector2) -> void:
	_finger(at, true)
	await _wait(0.1)
	_finger(at, false)
	await _wait(0.1)


func _open_with_bird() -> LivingRoom:
	_clean()
	var room := await _open_room()
	room.state.inventory.earn(8000)
	room.state.shop.buy(Catalog.find(&"pet_parrot"))
	room.home_of(BIRD).world.hour = func() -> float: return 12.0
	return room


## Von sich aus tut er nichts, damit eine Pruefung nicht dazwischen geraet.
func _calm(home: PetHome) -> void:
	home.brain.process_mode = Node.PROCESS_MODE_DISABLED


## Wie weit Fluegel, Schwanz, Kopf oder Fuesse aus der Voliere ragen (0 = gar nicht).
func _sticks_out(home: Aviary) -> float:
	var skeleton := home.pet.skeleton
	var worst := 0.0
	for bone in skeleton.get_bone_count():
		var at := home.to_local(skeleton.to_global(skeleton.get_bone_global_pose(bone).origin))
		worst = maxf(worst, maxf(absf(at.x) - home.size.x / 2.0, maxf(absf(at.z) - home.size.y / 2.0, maxf(-at.y - 0.05, at.y - home.height))))
	return worst


func _test_shop_goods() -> void:
	print("Papageien-Shop")
	for wanted: Array in [[CATEGORY.AVIARY, 3], [CATEGORY.PERCH, 3], [CATEGORY.TOY, 5], [CATEGORY.FOOD, 4], [CATEGORY.DECOR, 5]]:
		var sold := Catalog.in_category(wanted[0], &"aviary").filter(func(item: ItemData) -> bool: return item.for_sale and item.price > 0 and not item is ToyData)
		_check(sold.size() == wanted[1], "%s: %d Artikel" % [ItemData.CATEGORY_NAMES[wanted[0]], sold.size()])
		_check(sold.all(func(item: ItemData) -> bool: return item.model != null and item.icon != null and item.title != "" and item.description != ""), "  alle mit eigenem Modell, Bild, Name und Beschreibung")
	var models := {}
	for item: ItemData in Catalog.all().filter(func(item: ItemData) -> bool: return item.habitat == &"aviary"):
		models[item.model.resource_path] = true
	_check(models.size() == Catalog.all().filter(func(item: ItemData) -> bool: return item.habitat == &"aviary").size(), "kein Modell doppelt (%d)" % models.size())
	_check(not Catalog.find(&"brush").fits_habitat(&"aviary") and Catalog.find(&"brush").fits_habitat(&"hamster_cage"), "die Fellbuerste gibt es beim Papagei nicht, beim Hamster schon")


func _test_buying() -> void:
	print("Papagei kaufen")
	_clean()
	var room := await _open_room()
	var shop := room.state.shop
	var inventory := room.state.inventory
	inventory.coins = 200
	_check(shop.buy(Catalog.find(&"toy_bell")) == Shop.Result.NOT_NOW and inventory.coins == 200, "ohne Papagei gibt es kein Gloeckchen")
	_check(shop.buy(Catalog.find(&"pet_parrot")) == Shop.Result.TOO_EXPENSIVE and room.homes.size() == 1, "zu wenig Muenzen: kein Papagei")
	inventory.earn(1000)
	_check(shop.buy(Catalog.find(&"pet_parrot")) == Shop.Result.OK, "Kauf klappt")
	var home := room.home_of(BIRD) as Aviary
	_check(home != null and inventory.coins == 750 and room.current == home, "bezahlt, und man ist gleich an der Voliere")
	var piece := room.furnishing.find_role(&"aviary")
	_check(piece != null and piece.data.id == &"aviary_small" and room.furnishing.fits(piece.data, piece.spot, piece.yaw, piece), "die kleine Voliere steht frei im Zimmer")
	_check(not room.furnishing.can_remove(piece), "sie laesst sich nicht wegraeumen")
	for id: StringName in [&"perch_wood", &"bird_bowl", &"bird_bowl_water", &"swing_bird", &"toy_rope", &"nest_cozy", &"toy_nibble"]:
		var part := home.furnishing.find(id)
		_check(part != null and home.furnishing.fits(part.data, part.spot, part.yaw, part), "Grundausstattung steht: %s" % id)
	_check(home.needs.list.map(func(need: NeedData) -> StringName: return need.id) == [&"hunger", &"thirst", &"energy", &"joy", &"cleanliness", &"affection"], "die sechs Beduerfnisse der anderen Tiere")
	_check(home.needs != room.home.needs and home.bond != room.home.bond, "eigene Werte, eigene Freundschaft")
	_check(home.screens.size() == 6 and home.posts.size() == 4, "fuenf Gitterseiten, die Tuer und vier Pfosten gefunden")
	_check(home.has_place() and room._hindrance(Catalog.find(&"pet_parrot")) == "", "fuer einen zweiten ist noch Platz")
	await _close_room(room)


func _test_no_space() -> void:
	print("Kein Platz")
	_clean()
	var room := await _open_room()
	room.state.inventory.earn(5000)
	for x in range(-7, 8):
		for z in range(-5, 6):
			room.furnishing.place(Catalog.find(&"plant"), Vector2(x, z), 0.0, false)
	var coins := room.state.inventory.coins
	_check(room.state.shop.buy(Catalog.find(&"pet_parrot")) == Shop.Result.NOT_NOW and room.state.inventory.coins == coins, "volles Zimmer: kein Kauf, keine Muenzen weg")
	await _close_room(room)


func _test_camera() -> void:
	print("Kamera")
	var room := await _open_with_bird()
	var home := room.home_of(BIRD) as Aviary
	var rig := room.rig
	room.visit(room.home)
	await _wait(3.0)
	rig.set_view(10.0, 30.0, 8.0)
	await _wait(2.0)
	var before := [rig.rotation.y, rig.rotation.x, rig.camera.position.z]
	await _tap(rig.camera.unproject_position(room.furnishing.find_role(&"aviary").node.global_transform * Vector3(0.0, 0.3, 0.6)))
	_check(room.current == home, "Antippen der Voliere oeffnet sie")
	var smooth := true
	var last := rig.camera.global_position
	for i in 75:
		await process_frame
		smooth = smooth and rig.camera.global_position.distance_to(last) < 0.6
		last = rig.camera.global_position
	_check(smooth and not rig.is_gliding(), "die Kamera gleitet hin, ohne zu springen")
	var middle := rig.camera.unproject_position(home.to_global(Vector3(0, home.height / 2.0, 0)))
	_check(middle.distance_to(root.get_visible_rect().size / 2.0) < 170.0, "die Voliere ist im Bild (%s)" % middle.round())
	await _wait(1.0)
	var front := home.screens.filter(func(side: Furnishing.Placed) -> bool: return side.node.name.begins_with("side_front"))
	var back := home.screens.filter(func(side: Furnishing.Placed) -> bool: return side.node.name.begins_with("side_back"))
	_check(room.see_through.is_faded(front[0]) and not room.see_through.is_faded(back[0]), "das Gitter zur Kamera hin ist blass, das hintere nicht")
	rig.set_view(rad_to_deg(home.global_rotation.y) + 180.0, 20.0, 3.0)
	await _wait(1.5)
	_check(room.see_through.is_faded(back[0]) and not room.see_through.is_faded(front[0]), "von hinten ist es umgekehrt")
	rig.set_view(200.0, 60.0, 0.1)
	await _wait(2.0)
	_check(absf(rig.camera.position.z - rig.view.min_distance) < 0.05, "rundherum drehen und zoomen, mit Grenze")
	room.visit(room.home)
	await _wait(3.0)
	_check(absf(angle_difference(rig.rotation.y, before[0])) < 0.03 and absf(rig.camera.position.z - before[2]) < 0.1, "zurueck zur Ansicht von vorher")
	_check(not room.see_through.is_faded(front[0]), "von weitem ist das Gitter wieder ganz da")
	await _close_room(room)


func _test_sizes() -> void:
	print("Volierengroessen")
	var room := await _open_with_bird()
	var home := room.home_of(BIRD) as Aviary
	var shop := room.state.shop
	var volume := home.size.x * home.size.y * home.height
	for id: StringName in [&"aviary_large", &"aviary_premium"]:
		_check(shop.buy(Catalog.find(id)) == Shop.Result.OK, "%s gekauft" % id)
		await _wait(0.5)
		var now := home.size.x * home.size.y * home.height
		var piece := room.furnishing.find_role(&"aviary")
		_check(piece.data.id == id and home.housing.id == id and now > volume * 1.2, "  sie steht im Zimmer und hat mehr Luft")
		volume = now
		_check(room.furnishing.with_role(&"aviary").size() == 1 and home.furnishing.placed.size() == 7, "  nur eine Voliere, alles ist mit umgezogen")
		_check(home.furnishing.placed.all(func(part: Furnishing.Placed) -> bool: return home.furnishing.fits(part.data, part.spot, part.yaw, part)), "  und passt")
		_check(is_equal_approx((home.furnishing.find(&"swing_bird").node as HangingPiece).ceiling, home.height), "  die Schaukel haengt an der neuen Decke")
		_check(home.screens.size() == 6 and home.screens.all(func(side: Furnishing.Placed) -> bool: return is_instance_valid(side.node)), "  neues Gitter gefunden")
	for i in 3:
		home.furnishing.place(Catalog.find(&"plant_palm"), home.furnishing.find_space(Catalog.find(&"plant_palm"), Vector2(3, 0)), 0.0)
	room.state.inventory.equip(Catalog.find(&"aviary_small"))
	await _wait(0.5)
	_check(home.housing.id == &"aviary_small", "zurueck in die kleine")
	_check(home.furnishing.placed.all(func(part: Furnishing.Placed) -> bool: return home.furnishing.fits(part.data, part.spot, part.yaw, part)), "alles passt, der Rest ist im Lager")
	for role: StringName in [&"bed", &"food_bowl", &"water"]:
		_check(home.furnishing.find_role(role) != null, "  %s ist noch da" % role)
	await _wait(3.0)
	_check(_sticks_out(home) < 0.06, "der Papagei sitzt drinnen")
	await _close_room(room)


func _test_hand() -> void:
	print("Hand")
	var room := await _open_with_bird()
	var home := room.home_of(BIRD) as Aviary
	home.needs.set_value(&"energy", 80.0)
	home.needs.set_value(&"thirst", 90.0)
	await _wait(3.0)
	var camera := room.rig.camera
	var at := func(local: Vector3) -> Vector2: return camera.unproject_position(home.to_global(local))
	home.brain.interrupt()
	await _tap(at.call(Vector3(1.75, 1.3, -1.0)))
	_check(home.brain.is_doing(^"Flutter") or home.brain._requested == home.brain.find(^"Flutter"), "eine Stange antippen schickt ihn dorthin")
	_check(await _until(12.0, func() -> bool: return home.flyer.seat != null and home.flyer.seat.piece.data.id == &"perch_wood"), "er landet auf der Stange")
	await _wait(0.5)
	var bar := home.furnishing.find(&"perch_wood")
	_check(home.pet.model.position.distance_to(bar.node.position + Vector3(0, 1.35, 0)) < 0.02, "seine Fuesse sind genau auf der Stange")
	_check((home.pet.skeleton.get_node(^"PerchGrip") as PerchGrip).amount > 0.9, "die Zehen greifen zu")
	var affection := home.needs.value(&"affection")
	await _tap(camera.unproject_position(home.to_global(home.pet.head_position())))
	_check(home.needs.value(&"affection") > affection, "antippen streichelt ihn")
	room.hud._care_pressed(&"swing")
	_check(home.brain.is_doing(^"RideSwing") or home.brain._requested != null, "der Knopf Schaukeln")
	_check(await _until(14.0, func() -> bool: return home.flyer.seat != null and home.flyer.seat.piece.data.id == &"swing_bird"), "er sitzt auf der Schaukel")
	var swing := home.furnishing.find(&"swing_bird").node as HangingPiece
	var far := [0.0]
	var gap := [0.0]
	await _until(8.0, func() -> bool:
		far[0] = maxf(far[0], absf(swing.tilt.x))
		if home.flyer.seat != null:
			gap[0] = maxf(gap[0], home.pet.model.position.distance_to(home.flyer.seat.pose().origin))
		return false)
	_check(far[0] > deg_to_rad(4.0), "sie kommt in Schwung (%.0f Grad)" % rad_to_deg(far[0]))
	_check(gap[0] < 0.08, "und er bleibt darauf sitzen (%.3f)" % gap[0])
	await _close_room(room)


func _test_care() -> void:
	print("Pflege")
	var room := await _open_with_bird()
	var home := room.home_of(BIRD) as Aviary
	var needs := home.needs
	for id: StringName in [&"bird_food_seeds", &"bird_food_fruit", &"bird_food_veg", &"bird_food_treat"]:
		var food := Catalog.find(id)
		room.state.inventory.add(id, 3)
		needs.set_value(&"hunger", 15.0)
		needs.set_value(&"energy", 80.0)
		needs.set_value(&"thirst", 90.0)
		_check(home.care.feed(food), "%s in den Napf" % food.title)
		_check(await _until(30.0, func() -> bool: return not home.feeding.has_food()), "  er frisst es auf")
		_check(needs.value(&"hunger") > 15.0 + food.effects[&"hunger"] * 0.8, "  und wird satter (%.0f)" % needs.value(&"hunger"))
	needs.set_value(&"thirst", 15.0)
	home.care.give_water()
	_check(await _until(25.0, func() -> bool: return needs.value(&"thirst") > 40.0), "er trinkt")
	needs.set_value(&"cleanliness", 20.0)
	var mister := Catalog.find(&"bird_mister")
	_check(room.state.inventory.owns(&"bird_mister"), "der Dusch-Sprueher gehoert dazu")
	for i in 60:
		home.care.stroke(mister, 0.05, 1.0 / 30.0, {"position": home.pet.head_position(), "normal": Vector3.UP, "zone": &"chest", "distance": 1.0})
		await process_frame
	_check(needs.value(&"cleanliness") > 32.0, "spruehen macht ihn sauber (%.0f)" % needs.value(&"cleanliness"))
	await _wait(4.0)
	var joy := needs.value(&"joy")
	needs.set_value(&"joy", 40.0)
	home.care.use_toys()
	_check(await _until(30.0, func() -> bool: return needs.value(&"joy") > 46.0), "Spielzeug macht Freude (vorher %.0f)" % joy)
	needs.set_value(&"energy", 30.0)
	home.care.send_to_bed()
	_check(await _until(30.0, func() -> bool: return home.pet.life.posture == &"sleep"), "er geht schlafen")
	var nest := home.furnishing.find_role(&"bed")
	_check(home.pet.spot().distance_to(nest.spot) < 0.1 and home.pet.model.position.y > 0.5, "im Nest (%s)" % home.pet.model.position.snapped(Vector3.ONE * 0.01))
	var before := needs.value(&"energy")
	await _wait(5.0)
	_check(needs.value(&"energy") > before + 1.5, "und ruht sich aus")
	await _close_room(room)


func _test_furnishing() -> void:
	print("Einrichten")
	var room := await _open_with_bird()
	var home := room.home_of(BIRD) as Aviary
	room.state.shop.buy(Catalog.find(&"aviary_premium"))
	await _wait(0.3)
	room.hud._toggle_decorating()
	var decorator := room.decorator()
	for id: StringName in [&"perch_branch", &"perch_climb", &"perch_color", &"toy_bell", &"toy_hanging", &"plant_flowers", &"deco_mirror", &"deco_garland"]:
		var item: FurnitureData = Catalog.find(id)
		_check(room.state.shop.buy(item) == Shop.Result.OK, "%s gekauft" % item.title)
		var ok := decorator.bring(item, Vector2.ZERO)
		_check(ok and home.furnishing.find(id) != null, "  aufgestellt")
		if ok and id in [&"perch_climb", &"plant_flowers", &"deco_mirror"]:
			# Platz fuer die naechsten
			decorator.store_selected()
	var bell := home.furnishing.find(&"toy_bell")
	decorator.select(bell)
	var spot := home.furnishing.find_space(bell.data, Vector2(3, 1), 0.0, bell)
	_check(home.furnishing.move(bell, spot, 0.0) and bell.spot.is_equal_approx(spot), "das Gloeckchen laesst sich verschieben")
	var turned := home.furnishing.find(&"bird_bowl")
	decorator.select(turned)
	decorator.rotate_selected()
	_check(absf(absf(turned.yaw) - PI / 4) < 0.01, "drehen geht")
	var under := home.furnishing.find(&"swing_bird")
	var bowl := home.furnishing.find(&"bird_bowl")
	_check(home.furnishing.fits(bowl.data, under.spot, 0.0, bowl) or home.furnishing.placed.any(func(other: Furnishing.Placed) -> bool: return other != bowl and not other.data.hangs and other.spot.distance_to(under.spot) < 1.2), "unter der Schaukel ist Platz fuer einen Napf")
	_check(not home.furnishing._meet(Catalog.find(&"bird_bowl"), Catalog.find(&"swing_bird")) and home.furnishing._meet(Catalog.find(&"perch_climb"), Catalog.find(&"swing_bird")), "der Klettermast passt nicht darunter, der Napf schon")
	decorator.select(home.furnishing.find_role(&"bed"))
	decorator.store_selected()
	_check(home.furnishing.find_role(&"bed") != null, "das Nest bleibt")
	room.hud._toggle_decorating()
	# Ihm die Stange unter den Fuessen wegraeumen
	home.needs.set_value(&"energy", 80.0)
	home.brain.find(^"Flutter").ask(PetFlyer.Seat.of(home.furnishing.find(&"perch_wood")))
	home.brain.request(^"Flutter")
	await _until(14.0, func() -> bool: return home.flyer.seat != null and home.flyer.seat.piece.data.id == &"perch_wood")
	home.furnishing.remove(home.furnishing.find(&"perch_wood"))
	_check(await _until(8.0, func() -> bool: return not home.flyer.is_airborne() and (home.flyer.seat != null or home.pet.model.position.y < 0.05)), "Stange weg: Er fliegt auf und landet sicher")
	await _close_room(room)


func _test_mimic() -> void:
	print("Nachahmen")
	var room := await _open_with_bird()
	var home := room.home_of(BIRD) as Aviary
	home.needs.set_value(&"energy", 80.0)
	var said := []
	home.brain.find(^"Mimic").spoke.connect(func(sound: String) -> void: said.append(sound))
	room.sounds._say(room.home, "_happy_1")
	home.care.chat()
	_check(await _until(20.0, func() -> bool: return not said.is_empty()), "er plappert, wenn man ihn bittet")
	_check(said[0] == "voice_happy_1", "und zwar das Bellen, das er gerade gehoert hat (%s)" % [said])
	_check(await _until(5.0, func() -> bool: return home.pet.life.current_act() == &"talk"), "der Schnabel bewegt sich dazu")
	_check(ResourceLoader.exists("res://game/audio/voice_happy_1.wav") and ["chirp_happy_1", "chirp_happy_2", "chirp_happy_3", "chirp_sad", "chirp_yawn", "chirp_song_1", "chirp_song_2", "chirp_hello", "chirp_whistle", "flutter", "jingle", "rattle", "creak", "spray"].all(func(file: String) -> bool: return ResourceLoader.exists("res://game/audio/%s.wav" % file)), "alle Toene sind da")
	await _close_room(room)


func _test_reload() -> void:
	print("Spielstand")
	var room := await _open_with_bird()
	var home := room.home_of(BIRD) as Aviary
	room.state.shop.buy(Catalog.find(&"aviary_large"))
	room.state.shop.buy(Catalog.find(&"toy_bell"))
	home.furnishing.place(Catalog.find(&"toy_bell"), home.furnishing.find_space(Catalog.find(&"toy_bell"), Vector2(2, 0)))
	home.needs.set_value(&"hunger", 61.0)
	home.bond.points = 77.0
	var layout := home.furnishing.to_save()
	await _close_room(room)
	room = await _open_room()
	home = room.home_of(BIRD) as Aviary
	_check(home != null and home.housing.id == &"aviary_large", "Papagei und grosse Voliere sind noch da")
	_check(home.furnishing.to_save() == layout, "alles steht, wo es stand")
	_check(absf(home.needs.value(&"hunger") - 61.0) < 1.0 and home.bond.points >= 77.0, "Werte und Freundschaft auch")
	_check(is_equal_approx((home.furnishing.find(&"swing_bird").node as HangingPiece).ceiling, home.height), "Haengendes haengt an der richtigen Decke")
	await _close_room(room)


func _test_flying() -> void:
	print("Fliegen")
	for id: StringName in [&"aviary_small", &"aviary_premium"]:
		var room := await _open_with_bird()
		var home := room.home_of(BIRD) as Aviary
		if id != &"aviary_small":
			room.state.shop.buy(Catalog.find(id))
			for extra: StringName in [&"perch_climb", &"perch_branch"]:
				room.state.shop.buy(Catalog.find(extra))
				var spot := home.furnishing.find_space(Catalog.find(extra), Vector2(0, 0))
				if not is_nan(spot.x):
					home.furnishing.place(Catalog.find(extra), spot)
		home.brain.interrupt()
		await _wait(1.0)
		_calm(home)
		await _until(8.0, func() -> bool: return not home.flyer.is_airborne() and not home.pet.life.is_acting())
		var worst := [0.0, 0.0]
		var last := [home.pet.model.position]
		var watch := func() -> bool:
			worst[0] = maxf(worst[0], _sticks_out(home))
			worst[1] = maxf(worst[1], home.pet.model.position.distance_to(last[0]))
			last[0] = home.pet.model.position
			return not home.flyer.is_busy()
		var all_good := true
		var seats := home.seats()
		seats.shuffle()
		for seat in seats:
			home.flyer.fly_to(seat)
			all_good = all_good and await _until(9.0, watch) and home.flyer.seat == seat
			await _until(0.4, watch)
		_check(all_good, "%s: alle %d Sitzplaetze erreicht" % [id, seats.size()])
		var good := true
		for i in 8:
			var to := home.map.random_point()
			home.flyer.go(to, NAN, true)
			good = good and await _until(20.0, watch) and home.pet.spot().distance_to(to) < 0.1 and home.pet.model.position.y < 0.7
		_check(good, "  acht Orte am Boden auch")
		_check(worst[0] < 0.10, "  nichts ragt durchs Gitter (%.2f)" % worst[0])
		_check(worst[1] < 0.14, "  keine Spruenge (%.2f je Bild)" % worst[1])
		# Mitten im Flug unterbrechen
		home.flyer.fly_to(seats[0])
		await _until(6.0, func() -> bool: return home.pet.life.posture == &"fly")
		var told := []
		home.flyer.finished.connect(func(ok: bool) -> void: told.append(ok), CONNECT_ONE_SHOT)
		home.flyer.stop()
		_check(told == [false] and home.flyer.is_airborne(), "  unterbrochen: sofort gemeldet, aber noch in der Luft")
		_check(await _until(8.0, func() -> bool: return not home.flyer.is_airborne()), "  und dann sicher gelandet")
		# In der Luft umdisponieren, auch waehrend des Aufsetzens
		home.flyer.fly_to(seats[1])
		await _until(9.0, func() -> bool: return home.flyer._air == PetFlyer.Air.LAND)
		home.flyer.fly_to(seats[0])
		_check(await _until(14.0, watch) and home.flyer.seat == seats[0], "  beim Aufsetzen umentschieden: landet und fliegt weiter")
		await _close_room(room)


func _test_everyday() -> void:
	print("Alltag")
	var room := await _open_with_bird()
	var home := room.home_of(BIRD) as Aviary
	for need: StringName in [&"energy", &"joy", &"thirst", &"hunger"]:
		home.needs.set_value(need, 85.0)
	var done := {}
	home.brain.activity_changed.connect(func(activity: PetActivity) -> void: done[activity.name] = true)
	var clips := {}
	home.pet.life.player.animation_started.connect(func(clip: StringName) -> void: clips[clip] = true)
	var worst := 0.0
	var habits: Array[StringName] = [&"Flutter", &"RideSwing", &"Mimic", &"Chirp", &"Preen", &"UseToy"]
	for i in 600 * 10:
		# Fuenf Minuten; Putzen kommt darin im Schnitt nur zweimal vor, also notfalls laenger zuschauen
		if i >= 300 * 10 and habits.all(func(habit: StringName) -> bool: return done.has(habit)):
			break
		for k in 3:
			await process_frame
		worst = maxf(worst, _sticks_out(home))
	for activity in habits:
		_check(done.has(activity), "von sich aus: %s" % activity)
	for clip: StringName in [&"fly", &"take_off", &"land", &"chirp", &"preen", &"talk", &"pump", &"nibble"]:
		_check(clips.has(clip), "  Bewegung %s" % clip)
	_check(worst < 0.10, "in mindestens fuenf Minuten nie ausserhalb der Voliere (%.2f)" % worst)
	await _close_room(room)


func _test_four_pets() -> void:
	print("Vier Tiere")
	_clean()
	var room := await _open_room()
	room.state.inventory.earn(9000)
	for pet: StringName in [&"pet_hamster", &"pet_goldfish", &"pet_parrot"]:
		_check(room.state.shop.buy(Catalog.find(pet)) == Shop.Result.OK, "%s passt noch ins Zimmer" % Catalog.find(pet).title)
	_check(room.homes.size() == 4, "alle vier wohnen da")
	var fox := room.home
	var reach := true
	for role: StringName in [&"bed", &"feeding"]:
		var spot := fox.map.nearest_free(room.furnishing.find_role(role).spot)
		reach = reach and not fox.map.find_path(fox.map.nearest_free(Vector2(0, 0.5)), spot).is_empty()
	_check(reach, "der Fuchs kommt noch zu Bett und Napf")
	for home in room.homes:
		room.visit(home)
		await _wait(1.6)
		_check(room.hud._care_bar.get_children().filter(func(button: Control) -> bool: return button.visible).size() == home.animal.interactions.size(), "%s: eigene Pflegeknoepfe" % home.pet_name)
		home.care.stroke(null, 0.3, 1.0, {"position": home.pet.head_position(), "normal": Vector3.UP, "zone": &"head", "distance": 1.0})
	var last := Time.get_ticks_msec()
	await _wait(6.0)
	_check(room.homes.all(func(home: PetHome) -> bool: return home.brain.current != null), "alle sind beschaeftigt (%d ms)" % (Time.get_ticks_msec() - last))
	await _close_room(room)
	room = await _open_room()
	_check(room.homes.size() == 4, "und nach dem Neustart alle wieder da")
	await _close_room(room)
