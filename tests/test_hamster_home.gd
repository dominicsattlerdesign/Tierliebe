extends SceneTree
## Prueft das zweite Haustier im Spiel: Kauf, Kaefig, Kamera, Einrichten, Beduerfnisse, Wechsel und Spielstand.
##   godot --headless --fixed-fps 30 --path . --script res://tests/test_hamster_home.gd

const ROOM := "res://game/room/living_room.tscn"
const CAGE := &"hamster_cage"

var _failed := 0
var _save := "user://test_h%d.json" % OS.get_process_id()


func _initialize() -> void:
	_test_shop_goods()
	await _test_old_save()
	await _test_buying()
	await _test_no_space()
	await _test_camera()
	await _test_furnishing()
	await _test_hand()
	await _test_life()
	await _test_reload()
	for ending: String in ["", ".bak", ".new"]:
		if FileAccess.file_exists(_save + ending):
			DirAccess.remove_absolute(_save + ending)
	print("ERGEBNIS: %s" % ("OK" if _failed == 0 else "%d Fehler" % _failed))
	quit(mini(_failed, 1))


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


## Raum mit gekauftem Hamster, abends.
func _open_with_hamster() -> LivingRoom:
	for ending: String in ["", ".bak", ".new"]:
		if FileAccess.file_exists(_save + ending):
			DirAccess.remove_absolute(_save + ending)
	var room := await _open_room()
	room.state.inventory.earn(5000)
	room.state.shop.buy(Catalog.find(&"pet_hamster"))
	room.home_of(&"hamster").world.hour = func() -> float: return 20.0
	return room


func _test_shop_goods() -> void:
	print("Hamster-Shop")
	for wanted: Array in [[ItemData.Category.BED, 3], [ItemData.Category.WHEEL, 3], [ItemData.Category.TUNNEL, 3], [ItemData.Category.BOWL, 3], [ItemData.Category.TOY, 3], [ItemData.Category.BEDDING, 3], [ItemData.Category.FOOD, 3]]:
		var sold := Catalog.in_category(wanted[0], CAGE).filter(func(item: ItemData) -> bool: return item.for_sale and item.price > 0 and not item is ToyData)
		_check(sold.size() == wanted[1], "%s: %d fuer den Hamster" % [ItemData.CATEGORY_NAMES[wanted[0]], sold.size()])
	_check(Catalog.in_category(ItemData.Category.FURNITURE).all(func(item: ItemData) -> bool: return item.habitat == &"living_room"), "Wohnzimmer und Kaefig bleiben im Shop getrennt")


## Ein Spielstand von vor dem Hamster kennt weder "pets" noch gekaufte Tiere.
func _test_old_save() -> void:
	print("Alter Spielstand")
	SaveFile.write(_save, {"time": Time.get_unix_time_from_system(), "bond": 77.0, "needs": {"hunger": 61.0},
			"inventory": {"coins": 123, "items": {"brush": 1, "sofa": 1, "bowl_ceramic": 1}, "equipped": {}},
			"furniture": {"placed": [{"id": "sofa", "x": 0.0, "z": -2.5, "yaw": 0.0}]}})
	var room := await _open_room()
	_check(room.homes.size() == 1 and room.current == room.home, "nur der Polarfuchs ist da")
	_check(room.state.inventory.coins == 123 and room.state.bond.points >= 77.0 and absf(room.state.needs.value(&"hunger") - 61.0) < 1.0, "Muenzen, Freundschaft und Hunger sind noch da")
	_check(room.furnishing.placed.size() == 1, "das eingerichtete Zimmer bleibt, wie es war")
	_check(room.state.inventory.owns(&"pet_arctic_fox") and not room.state.inventory.owns(&"pet_hamster"), "der Fuchs gehoert dazu, der Hamster nicht")
	await _close_room(room)


func _test_buying() -> void:
	print("Hamster kaufen")
	for ending: String in ["", ".bak", ".new"]:
		if FileAccess.file_exists(_save + ending):
			DirAccess.remove_absolute(_save + ending)
	var room := await _open_room()
	var shop := room.state.shop
	var inventory := room.state.inventory
	inventory.coins = 200
	_check(shop.buy(Catalog.find(&"wheel_wood")) == Shop.Result.NOT_NOW and inventory.coins == 200, "ohne Hamster gibt es kein Laufrad, und es kostet nichts")
	_check(shop.buy(Catalog.find(&"pet_hamster")) == Shop.Result.TOO_EXPENSIVE and room.homes.size() == 1, "zu wenig Muenzen: kein Hamster")
	inventory.earn(1000)
	_check(shop.buy(Catalog.find(&"pet_hamster")) == Shop.Result.OK, "Kauf klappt")
	var home := room.home_of(&"hamster") as Enclosure
	_check(home != null and room.homes.size() == 2 and inventory.coins == 950, "Hamster ist da und bezahlt")
	_check(room.furnishing.find(CAGE) != null and room.current == home, "der Kaefig steht im Zimmer, und man ist gleich dort")
	var piece := room.furnishing.find(CAGE)
	_check(room.furnishing.fits(piece.data, piece.spot, piece.yaw, piece), "er steht frei, ohne etwas zu ueberdecken")
	for role: StringName in [&"bed", &"wheel", &"tunnel", &"food_bowl", &"water", &"toy"]:
		_check(home.furnishing.find_role(role) != null, "Grundausstattung: %s" % role)
	var clean := home.furnishing.placed.all(func(p: Furnishing.Placed) -> bool: return home.furnishing.fits(p.data, p.spot, p.yaw, p))
	_check(clean, "nichts davon ueberschneidet sich")
	_check((home as Enclosure).bedding() != null, "Einstreu liegt auf dem Boden")
	_check(home.needs != room.home.needs and home.bond != room.home.bond, "eigene Beduerfnisse und eigene Freundschaft")
	_check(shop.check(Catalog.find(&"pet_hamster")) == Shop.Result.OK and home.has_place(), "fuer ein zweites ist noch Platz")
	var fox_hunger := room.home.needs.value(&"hunger")
	home.needs.set_value(&"hunger", 20.0)
	_check(room.home.needs.value(&"hunger") == fox_hunger, "Hunger des Hamsters laesst den Fuchs satt")
	await _close_room(room)


func _test_no_space() -> void:
	print("Kein Platz")
	for ending: String in ["", ".bak", ".new"]:
		if FileAccess.file_exists(_save + ending):
			DirAccess.remove_absolute(_save + ending)
	var room := await _open_room()
	room.state.inventory.earn(1000)
	var plant: FurnitureData = Catalog.find(&"plant")
	for x in range(-7, 8):
		for z in range(-5, 6):
			room.furnishing.place(plant, Vector2(x, z), 0.0, false)
	var coins := room.state.inventory.coins
	_check(room.state.shop.buy(Catalog.find(&"pet_hamster")) == Shop.Result.NOT_NOW and room.state.inventory.coins == coins, "volles Zimmer: kein Kauf, keine Muenzen weg")
	await _close_room(room)


func _test_camera() -> void:
	print("Kamera und Wechsel")
	var room := await _open_with_hamster()
	var home := room.home_of(&"hamster") as Enclosure
	var rig := room.rig
	room.visit(room.home)
	await _wait(3.0)
	rig.set_view(40.0, 30.0, 8.0)
	await _wait(2.0)
	var before := [rig.rotation.y, rig.rotation.x, rig.camera.position.z]
	# Mit dem Finger auf den Kaefig tippen, dort, wo Kruemel gerade nicht ist
	var piece := room.furnishing.find(CAGE)
	var at := rig.camera.unproject_position(piece.node.global_transform * Vector3(0.0, 0.3, 0.0))
	_finger(at, true)
	await _wait(0.1)
	_finger(at, false)
	await _wait(0.1)
	_check(room.current == home, "Antippen des Kaefigs oeffnet ihn")
	var smooth := true
	var last := rig.camera.global_position
	for i in 60:
		await process_frame
		smooth = smooth and rig.camera.global_position.distance_to(last) < 0.6
		last = rig.camera.global_position
	_check(smooth and not rig.is_gliding(), "die Kamera gleitet hin, ohne zu springen")
	var middle := rig.camera.unproject_position(home.to_global(Vector3(0, 1.0, 0)))
	_check(middle.distance_to(root.get_visible_rect().size / 2.0) < 110.0, "der Kaefig ist in der Mitte des Bildes")
	_check(room.see_through.pet == home.pet and room.hand().pet == home.pet and room.decorator().furnishing == home.furnishing, "Hand und Einrichten gelten jetzt dem Hamster")
	# Jeden Pfosten einmal genau vor das Tier bringen
	_check((home as Enclosure).posts.size() == 4, "vier Eckpfosten")
	home.pet.place(Vector2(0, 0.4), 0.0)
	home.process_mode = Node.PROCESS_MODE_DISABLED
	for post in (home as Enclosure).posts:
		var way := post.node.to_global(post.bounds.get_center()) - home.pet.global_position
		rig.set_view(rad_to_deg(atan2(way.x, way.z)), 12.0, 1.8)
		await _wait(1.5)
		_check(room.see_through.is_faded(post) and (home as Enclosure).posts.filter(room.see_through.is_faded).size() == 1, "nur der Pfosten vor Kruemel wird durchscheinend")
	home.process_mode = Node.PROCESS_MODE_INHERIT
	rig.set_view(90.0, 60.0, 0.1)
	await _wait(2.0)
	_check(absf(rig.camera.position.z - rig.view.min_distance) < 0.05, "Drehen und Zoomen im Kaefig, mit Grenze")
	room.visit(room.home)
	await _wait(3.0)
	_check(absf(angle_difference(rig.rotation.y, before[0])) < 0.03 and absf(rig.rotation.x - before[1]) < 0.03 and absf(rig.camera.position.z - before[2]) < 0.1, "zurueck zur Ansicht von vorher")
	for i in 6:
		room.visit(room.homes[i % 2])
		await process_frame
	room.visit(room.home)
	await _wait(2.5)
	_check(room.current == room.home and absf(rig.camera.position.z - before[2]) < 0.1, "schnelles Hin und Her bringt nichts durcheinander")
	await _close_room(room)


func _finger(at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = root.get_final_transform() * at
	event.pressed = pressed
	Input.parse_input_event(event)


func _test_furnishing() -> void:
	print("Kaefig einrichten")
	var room := await _open_with_hamster()
	var home := room.home_of(&"hamster") as Enclosure
	var inside := home.furnishing
	room.hud._toggle_decorating()
	var decorator := room.decorator()
	_check(decorator.active and decorator.furnishing == inside, "Einrichtungsmodus gilt dem Kaefig")
	var cork: FurnitureData = Catalog.find(&"tunnel_cork")
	_check(room.state.shop.buy(cork) == Shop.Result.OK and room.state.inventory.count(cork.id) == 1, "Korktunnel gekauft, liegt im Inventar")
	var wheel := inside.find_role(&"wheel")
	_check(inside.place(cork, wheel.spot) == null, "auf dem Laufrad ist kein Platz")
	_check(inside.place(cork, Vector2(3.5, 0)) == null, "in der Glaswand auch nicht")
	_check(not inside.move(wheel, inside.find_role(&"bed").spot, 0.0), "Verschieben auf das Haus geht nicht")
	var chew := inside.find_role(&"toy")
	_check(inside.move(chew, chew.spot + Vector2(0.1, -0.2), PI / 2) and absf(chew.yaw - PI / 2) < 0.01, "verschieben und drehen geht")
	_check(inside.remove(inside.find_role(&"tunnel")) and inside.find_role(&"tunnel") == null, "Tunnel wegraeumen geht")
	_check(room.state.inventory.count(&"tunnel_wood") == 1, "er liegt danach wieder im Inventar")
	_check(inside.place(cork, inside.find_space(cork, Vector2(1.3, 1.4))) != null, "der neue Tunnel passt an seine Stelle")
	_check(not inside.remove(inside.find_role(&"water")) and not inside.remove(inside.find_role(&"food_bowl")), "Trinkflasche und letzter Napf bleiben")
	var bowl: FurnitureData = Catalog.find(&"ham_bowl_wood")
	room.state.shop.buy(bowl)
	inside.place(bowl, inside.find_space(bowl, Vector2(-1.0, 0.0)))
	_check(home.feeding.food_bowl_item() == bowl and inside.remove(inside.find(&"ham_bowl_ceramic")), "mit neuem Napf darf der alte weg")
	# Etwas genau auf das Tier stellen: Es rueckt zur Seite
	home.pet.place(home.map.nearest_free(Vector2(0, 0.2)), 0.0)
	var forage: FurnitureData = Catalog.find(&"toy_forage")
	if inside.place(forage, home.pet.spot()) != null:
		await process_frame
		_check(home.map.is_free(home.pet.spot()), "steht etwas auf dem Hamster, rueckt er daneben")
	room.hud._toggle_decorating()
	_check(room.furnishing.can_remove(room.furnishing.find(CAGE)) == false, "der Kaefig selbst laesst sich nicht wegraeumen")
	var cage := room.furnishing.find(CAGE)
	var spot := room.furnishing.find_space(cage.data, Vector2(2.0, 0.5), PI / 2)
	_check(room.furnishing.move(cage, spot, PI / 2), "aber umstellen")
	await process_frame
	await process_frame
	_check(Vector2(home.global_position.x, home.global_position.z).distance_to(spot) < 0.01 and absf(angle_difference(home.global_rotation.y, PI / 2)) < 0.01, "und der Hamster zieht mit um")
	await _close_room(room)


## Durch die Scheibe hindurch: streicheln, buersten, Futter in den Napf ziehen.
func _test_hand() -> void:
	print("Hand im Kaefig")
	var room := await _open_with_hamster()
	var home := room.home_of(&"hamster") as Enclosure
	await _wait(3.0)
	home.pet.place(Vector2(-0.5, 0.4), 0.0)
	room.rig.set_view(10.0, 20.0, 1.6)
	await _wait(2.0)
	for tool: StringName in [&"", &"brush"]:
		if tool != &"":
			room.hand().hold(Catalog.find(tool))
		var need := &"affection" if tool == &"" else &"cleanliness"
		home.needs.set_value(need, 40.0)
		for i in 60:
			var at := room.rig.camera.unproject_position(home.pet.to_global(home.pet.head_position())) + Vector2(sin(i * 0.6) * 35.0, 0)
			var event: InputEventMouse = InputEventMouseMotion.new()
			if i == 0 or i == 59:
				event = InputEventMouseButton.new()
				event.button_index = MOUSE_BUTTON_LEFT
				event.pressed = i == 0
			else:
				event.relative = Vector2(8, 0)
				event.button_mask = MOUSE_BUTTON_MASK_LEFT
			event.position = at
			event.global_position = at
			root.push_input(event, true)
			await process_frame
		_check(home.needs.value(need) > 43.0, "%s wirkt (%s %.0f)" % ["Streicheln" if tool == &"" else "Buersten", need, home.needs.value(need)])
	room.hand().hold(null)
	room.rig.reset_view()
	room.rig.snap()
	home.needs.set_value(&"hunger", 40.0)
	room.hud._care_pressed(&"feed")
	await _wait(0.2)
	var start: Vector2 = (room.hud.tray._row.get_child(0) as Control).get_global_rect().get_center()
	var bowl := room.rig.camera.unproject_position(home.to_global(home.feeding.food_position()))
	var had := room.state.inventory.count(&"ham_food_mix")
	_finger(start, true)
	await _wait(0.1)
	for i in 11:
		var drag := InputEventScreenDrag.new()
		drag.position = root.get_final_transform() * start.lerp(bowl, i / 10.0)
		drag.relative = (bowl - start) / 10.0
		Input.parse_input_event(drag)
		await process_frame
	_finger(bowl, false)
	await _wait(0.1)
	_check(home.feeding.has_food() and room.state.inventory.count(&"ham_food_mix") == had - 1, "Futter aus der Leiste in den Hamsternapf gezogen")
	# Einrichten mit dem Finger: Laufrad ziehen
	room.hud._toggle_decorating()
	room.rig.snap()
	await process_frame
	var toy := home.furnishing.find_role(&"toy")
	var from := room.rig.camera.unproject_position(toy.node.global_position)
	var to := room.rig.camera.unproject_position(home.to_global(Vector3(0.0, 0.0, 0.4)))
	var old := toy.spot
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
	_check(toy.spot.distance_to(old) > 1.0 and home.furnishing.fits(toy.data, toy.spot, toy.yaw, toy), "Spielzeug mit dem Finger verschoben (%s)" % toy.spot.snappedf(0.1))
	await _close_room(room)


func _test_life() -> void:
	print("Hamster-Alltag")
	var room := await _open_with_hamster()
	var home := room.home_of(&"hamster") as Enclosure
	var needs := home.needs
	var brain := home.brain
	for need in needs.list:
		needs.set_value(need.id, 60.0)
	_check(home.care.feed(Catalog.find(&"ham_food_mix")), "Napf fuellen")
	_check(await _until(40.0, func() -> bool: return needs.value(&"hunger") > 85.0), "er frisst und wird satt (%.0f)" % needs.value(&"hunger"))
	needs.set_value(&"thirst", 40.0)
	home.care.give_water()
	_check(await _until(40.0, func() -> bool: return needs.value(&"thirst") > 70.0), "er trinkt aus der Flasche (%.0f)" % needs.value(&"thirst"))
	await _until(12.0, func() -> bool: return not brain.is_doing(^"Drink"))
	needs.set_value(&"joy", 50.0)
	home.care.run_wheel()
	var rotor := home.furnishing.find_role(&"wheel").node.get_node(^"Part") as Node3D
	var turned := rotor.rotation.z
	_check(await _until(30.0, func() -> bool: return home.pet.life.player.current_animation == &"wheel"), "er rennt im Laufrad")
	var spot := home.pet.spot()
	await _wait(2.0)
	_check(not is_equal_approx(turned, rotor.rotation.z) and home.pet.spot().distance_to(spot) < 0.05, "das Rad dreht sich, er bleibt darin")
	_check(await _until(40.0, func() -> bool: return not brain.is_doing(^"RunWheel")), "und steigt wieder aus")
	_check(needs.value(&"joy") > 58.0 and home.map.is_free(home.pet.spot()), "Laufrad macht froh (%.0f), danach steht er wieder frei" % needs.value(&"joy"))
	var tunnel := home.furnishing.find_role(&"tunnel")
	brain.request(^"ExploreTunnel")
	_check(await _until(40.0, func() -> bool: return home.pet.spot().distance_to(tunnel.spot) < 0.2), "er laeuft durch den Tunnel")
	await _until(20.0, func() -> bool: return not brain.is_doing(^"ExploreTunnel"))
	_check(home.map.is_free(home.pet.spot()), "und kommt wieder heraus")
	needs.set_value(&"joy", 50.0)
	home.care.use_toys()
	_check(await _until(40.0, func() -> bool: return needs.value(&"joy") > 57.0), "Spielzeug macht froh")
	await _until(20.0, func() -> bool: return not brain.is_doing(^"UseToy"))
	needs.set_value(&"cleanliness", 30.0)
	room.state.shop.buy(Catalog.find(&"litter_natural"))
	_check((home as Enclosure).bedding().id == &"litter_natural" and needs.value(&"cleanliness") > 80.0, "neue Einstreu macht sauber (%.0f)" % needs.value(&"cleanliness"))
	needs.set_value(&"affection", 50.0)
	var hit := {"zone": &"head", "position": home.pet.head_position(), "normal": Vector3.UP}
	for i in 60:
		home.care.stroke(null, 0.03, 1.0 / 30.0, hit)
		await process_frame
	_check(needs.value(&"affection") > 51.0, "Streicheln schenkt Zuneigung (%.0f)" % needs.value(&"affection"))
	# Abends, sonst macht er vielleicht schon von selbst ein Nickerchen, und der Knopf weckt ihn
	home.world.hour = func() -> float: return 20.0
	await _until(60.0, func() -> bool: return not brain.is_doing(^"Sleep"))
	needs.set_value(&"energy", 50.0)
	home.care.send_to_bed()
	_check(await _until(40.0, func() -> bool: return home.care.is_asleep()), "er schlaeft")
	_check(home.pet.spot().distance_to(home.furnishing.find_role(&"bed").spot) < 0.5, "im Haeuschen")
	var hungry := needs.value(&"hunger")
	await _wait(20.0)
	_check(needs.value(&"hunger") > hungry - 0.2 and needs.value(&"energy") > 55.0, "im Schlaf kein Hunger, aber Erholung (%.2f -> %.2f, %.0f)" % [hungry, needs.value(&"hunger"), needs.value(&"energy")])
	home.care.wake()
	_check(await _until(15.0, func() -> bool: return not home.care.is_asleep()), "aufwecken geht")
	# Kommt aus jedem Haus wieder heraus, auch wenn der Schlafplatz weggeraeumt wird
	home.furnishing.remove(home.furnishing.find_role(&"bed"))
	await _wait(3.0)
	home.care.send_to_bed()
	_check(await _until(40.0, func() -> bool: return home.care.is_asleep()), "ohne Haeuschen schlaeft er auf der Einstreu (%s, %s)" % [brain.current.name, home.pet.life.posture])
	home.care.wake()
	home.world.hour = func() -> float: return 12.0
	var nap := brain.find(^"Sleep")
	nap._awake_until = 0.0
	needs.set_value(&"energy", 90.0)
	var by_day: float = nap.wish()
	home.world.hour = func() -> float: return 22.0
	_check(by_day > 0.0 and nap.wish() == 0.0 and brain.find(^"RunWheel") != null, "tagsueber doest er, abends ist er munter")
	# Unbesucht geht das Leben weiter, der Fuchs auch
	room.visit(room.home)
	var fox := room.home.needs.value(&"hunger")
	await _wait(10.0)
	_check(room.home.needs.value(&"hunger") < fox and room.home.brain.current != null and brain.current != null, "beide Tiere leben weiter, auch wenn man nur eines besucht")
	await _close_room(room)


func _test_reload() -> void:
	print("Speichern und Laden")
	var room := await _open_with_hamster()
	var home := room.home_of(&"hamster") as Enclosure
	for id: StringName in [&"wheel_premium", &"litter_premium", &"house_ceramic"]:
		room.state.shop.buy(Catalog.find(id))
	home.furnishing.remove(home.furnishing.find(&"wheel_simple"))
	home.furnishing.place(Catalog.find(&"wheel_premium"), Vector2(2.4, -1.65))
	home.needs.set_value(&"hunger", 33.0)
	home.bond.points = 55.0
	home.care.feed(Catalog.find(&"ham_food_mix"))
	room.home.needs.set_value(&"hunger", 88.0)
	var pieces := home.furnishing.placed.size()
	var cage := room.furnishing.find(CAGE).spot
	await _close_room(room)
	# So tun, als waere das Spiel sehr lange zu gewesen
	var saved := SaveFile.read(_save)
	saved.time = float(saved.time) - 400.0 * 86400.0
	SaveFile.write(_save, saved)
	room = await _open_room()
	home = room.home_of(&"hamster")
	_check(home != null and room.current == room.home, "der Hamster ist noch da, Start beim Fuchs")
	_check(home.furnishing.placed.size() == pieces and home.furnishing.find(&"wheel_premium") != null and home.furnishing.find(&"wheel_simple") == null, "Kaefig ist eingerichtet wie vorher")
	_check((home as Enclosure).bedding().id == &"litter_premium", "Einstreu ist noch die gewaehlte")
	_check(home.bond.points >= 55.0 and home.feeding.has_food(), "Freundschaft und Futter im Napf sind noch da")
	_check(absf(home.needs.value(&"hunger") - 33.0) < 1.0, "400 Tage Pause kosten den Hamster nichts (%.0f)" % home.needs.value(&"hunger"))
	_check(room.furnishing.find(CAGE).spot.distance_to(cage) < 0.01, "der Kaefig steht am selben Platz")
	_check(room.state.inventory.count(&"house_ceramic") == 1, "Ungenutztes liegt im Inventar")
	await _close_room(room)
