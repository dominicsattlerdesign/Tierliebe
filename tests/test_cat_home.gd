extends SceneTree
## Prueft die Katze im Spiel: Shop, Kauf, Katzenecke, Beduerfnisse, Klettern, Kratzen, Neugier auf Nachbarn, Namen, Spielstand.
##   godot --headless --fixed-fps 30 --path . --script res://tests/test_cat_home.gd [-- 1|2|3|4|5]

const ROOM := "res://game/room/living_room.tscn"
const CORNER := &"cat_corner"
const CAT := &"cat"

var _failed := 0
var _save := "user://test_c%d.json" % OS.get_process_id()


func _initialize() -> void:
	var parts: Array[Callable] = [_test_buying, _test_life, _test_climbing, _test_neighbours, _test_colors]
	var wanted := OS.get_cmdline_user_args()
	for i in parts.size():
		if wanted.is_empty() or str(i + 1) in wanted:
			await parts[i].call()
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


## Raum mit gekaufter Katze, auf Wunsch auch mit anderen Tieren.
func _open_with_cat(others: Array[StringName] = []) -> LivingRoom:
	for ending: String in ["", ".bak", ".new"]:
		if FileAccess.file_exists(_save + ending):
			DirAccess.remove_absolute(_save + ending)
	var room := await _open_room()
	room.state.inventory.earn(9000)
	for other in others:
		room.state.shop.buy(Catalog.find(&"pet_" + other))
		room.home_of(other).world.hour = func() -> float: return 12.0
	room.state.shop.buy(Catalog.find(&"pet_cat"))
	room.home_of(CAT).world.hour = func() -> float: return 12.0
	room.friends._next_in = 1e6
	return room


func _content(home: PetHome) -> void:
	for need in home.needs.list:
		home.needs.set_value(need.id, 95.0)


## Bleibt sie auf ihrem Podest? Auch hoch oben gilt der Rand.
func _is_inside(home: PetHome) -> bool:
	var at := home.pet.spot()
	return absf(at.x) < (home as Enclosure).size.x / 2.0 and absf(at.y) < (home as Enclosure).size.y / 2.0


func _test_buying() -> void:
	print("Shop")
	for wanted: Array in [[ItemData.Category.FURNITURE, 7], [ItemData.Category.BED, 3], [ItemData.Category.TUNNEL, 2], [ItemData.Category.BOWL, 3], [ItemData.Category.TOY, 4], [ItemData.Category.FOOD, 3], [ItemData.Category.DECOR, 2]]:
		var sold := Catalog.in_category(wanted[0], CORNER).filter(func(item: ItemData) -> bool: return item.for_sale and item.price > 0 and item.habitat == CORNER)
		_check(sold.size() == wanted[1] and sold.all(func(item: ItemData) -> bool: return item.icon != null), "%s: %d" % [ItemData.CATEGORY_NAMES[wanted[0]], sold.size()])
	print("Kaufen")
	var room := await _open_with_cat()
	var shop := room.state.shop
	var home := room.home_of(CAT) as Enclosure
	_check(home != null and room.current == home and home.pet.walker is PetClimber, "sie ist da, kann klettern, und man ist gleich dort")
	_check(not room.homes[0].pet.walker is PetClimber, "der Polarfuchs bleibt am Boden")
	var piece := room.furnishing.find(CORNER)
	_check(room.furnishing.fits(piece.data, piece.spot, piece.yaw, piece), "die Katzenecke steht frei (%s)" % piece.spot)
	for role: StringName in [&"bed", &"climb", &"scratch", &"tunnel", &"food_bowl", &"water", &"toy"]:
		_check(home.furnishing.find_role(role) != null, "Grundausstattung: %s" % role)
	_check(home.furnishing.placed.all(func(p: Furnishing.Placed) -> bool: return home.furnishing.fits(p.data, p.spot, p.yaw, p)), "nichts ueberschneidet sich")
	_check(shop.buy(Catalog.find(&"pet_cat")) != Shop.Result.OK, "nicht zweimal kaufen")
	print("Einrichten")
	for item in Catalog.all():
		if item.habitat != CORNER or not item is FurnitureData or not item.for_sale:
			continue
		if not room.state.inventory.owns(item.id):
			_check(shop.buy(item) == Shop.Result.OK, "gekauft: %s" % item.title)
		for other in home.furnishing.placed.duplicate():
			home.furnishing.remove(other)
		var stands := home.furnishing.place(item, home.furnishing.find_space(item, Vector2(0, 0.3)))
		_check(stands != null and not item.is_essential(), "aufgestellt: %s" % item.title)
		home.furnishing.remove(stands)
		_check(home.furnishing.placed.is_empty() and room.state.inventory.owns(item.id), "und wieder weggeraeumt")
	_check(home.pet.is_inside_tree() and home.care != null, "auch in der leeren Ecke geht es weiter")
	for button: Callable in [home.care.climb, home.care.scratch, home.care.use_toys, home.care.give_water, home.care.send_to_bed]:
		button.call()
		await _wait(0.3)
	home.care.wake()
	for id: StringName in [&"cat_tree_big", &"cat_cave", &"cat_bowl_ears"]:
		home.furnishing.place(Catalog.find(id), home.furnishing.find_space(Catalog.find(id), Vector2(0, 0.3)))
	print("Name")
	_check(home.pet_name == "Mimi", "Vorschlag Mimi")
	home.profile.rename("Tiger") if home.profile.has_method(&"rename") else home.profile.set(&"name", "Tiger")
	home.needs.set_value(&"hunger", 44.0)
	home.bond.points = 31.0
	home.brain.request(^"Climb")
	await _until(40.0, func() -> bool: return home.pet.walker.is_perched())
	var where := piece.spot
	await _close_room(room)
	print("Laden")
	room = await _open_room()
	home = room.home_of(CAT)
	_check(home != null and home.pet_name == "Tiger", "Name bleibt")
	_check(home.furnishing.placed.size() == 3 and home.bond.points >= 31.0 and absf(home.needs.value(&"hunger") - 44.0) < 1.5, "Einrichtung, Freundschaft und Hunger bleiben (%d, %.0f)" % [home.furnishing.placed.size(), home.needs.value(&"hunger")])
	_check(room.furnishing.find(CORNER).spot.distance_to(where) < 0.01 and _is_inside(home), "die Katzenecke steht noch da, sie sitzt darin")
	await _close_room(room)


func _test_life() -> void:
	print("Alltag")
	var room := await _open_with_cat()
	var home := room.home_of(CAT)
	var needs := home.needs
	var brain := home.brain
	_check(needs.list.size() == 6, "Hunger, Durst, Muedigkeit, Froehlichkeit, Sauberkeit, Zuneigung")
	for need in needs.list:
		needs.set_value(need.id, 60.0)
	_check(home.care.feed(Catalog.find(&"cat_food_dry")), "Napf fuellen")
	_check(await _until(40.0, func() -> bool: return needs.value(&"hunger") > 80.0), "sie frisst (%.0f)" % needs.value(&"hunger"))
	needs.set_value(&"thirst", 40.0)
	home.care.give_water()
	_check(await _until(40.0, func() -> bool: return needs.value(&"thirst") > 70.0), "sie trinkt (%.0f)" % needs.value(&"thirst"))
	await _until(12.0, func() -> bool: return not brain.is_doing(^"Drink"))
	var tunnel := home.furnishing.find_role(&"tunnel")
	# Auch wenn die Spielmaus zwischen Tunnel und Naepfen liegt, gibt es zu beiden Seiten einen Weg
	for side: float in [1.0, -1.0]:
		var end := tunnel.beside(Vector2(tunnel.data.passage * side, 0))
		for start: Vector2 in [Vector2.ZERO, home.pet.spot()]:
			_check(start.distance_to(end) < 0.9 or home.map._sees(start, end) or home.map.find_path(start, end).size() > 1, "  Weg vom %s zum Tunnel" % ("Fressplatz" if start != Vector2.ZERO else "Podest"))
	brain.request(^"ExploreTunnel")
	_check(await _until(40.0, func() -> bool: return home.pet.spot().distance_to(tunnel.spot) < 0.25), "sie laeuft durch den Tunnel")
	await _until(20.0, func() -> bool: return not brain.is_doing(^"ExploreTunnel"))
	needs.set_value(&"joy", 50.0)
	home.care.use_toys()
	var toy := home.furnishing.placed.filter(func(p: Furnishing.Placed) -> bool: return p.data.role == &"toy").map(func(p: Furnishing.Placed) -> float: return p.node.position.y)
	# Manchmal jagt sie stattdessen einfach der Maus nach: dann bittet man sie noch einmal
	var sneaks := false
	for i in 8:
		sneaks = await _until(40.0, func() -> bool: return home.pet.life.current_act() == &"sneak" or not brain.is_on_request() and not brain.is_about_to(^"UseToy")) \
				and home.pet.life.current_act() == &"sneak"
		if sneaks:
			break
		needs.set_value(&"joy", 50.0)
		home.care.use_toys()
		await _wait(0.5)
	_check(sneaks, "sie schleicht sich ans Spielzeug an")
	_check(await _until(40.0, func() -> bool: return needs.value(&"joy") > 53.0), "Spielen macht froh")
	await _until(20.0, func() -> bool: return not brain.is_doing(^"UseToy"))
	await _wait(1.0)
	_check(home.furnishing.placed.filter(func(p: Furnishing.Placed) -> bool: return p.data.role == &"toy").map(func(p: Furnishing.Placed) -> float: return p.node.position.y) == toy, "das Spielzeug liegt wieder am Boden")
	needs.set_value(&"joy", 50.0)
	home.care.scratch()
	_check(await _until(40.0, func() -> bool: return home.pet.life.current_act() == &"scratch"), "sie kratzt an der Saeule")
	_check(await _until(15.0, func() -> bool: return needs.value(&"joy") > 51.0), "Kratzen macht froh")
	await _until(20.0, func() -> bool: return not brain.is_doing(^"Scratch"))
	needs.set_value(&"affection", 50.0)
	needs.set_value(&"cleanliness", 50.0)
	var hit := {"zone": &"spine", "position": home.pet.head_position(), "normal": Vector3.UP}
	for tool: ItemData in [null, Catalog.find(&"brush")]:
		for i in 60:
			home.care.stroke(tool, 0.03, 1.0 / 30.0, hit)
			await process_frame
	_check(needs.value(&"affection") > 51.0 and needs.value(&"cleanliness") > 51.0, "Streicheln und Buersten wirken (%.0f, %.0f)" % [needs.value(&"affection"), needs.value(&"cleanliness")])
	needs.set_value(&"energy", 50.0)
	home.care.send_to_bed()
	_check(await _until(50.0, func() -> bool: return home.care.is_asleep()) and home.pet.spot().distance_to(home.furnishing.find_role(&"bed").spot) < 0.5, "sie rollt sich im Nest zusammen")
	home.care.wake()
	_check(await _until(15.0, func() -> bool: return not home.care.is_asleep()), "aufwecken geht")
	await _close_room(room)


func _test_climbing() -> void:
	print("Klettern")
	var room := await _open_with_cat()
	var home := room.home_of(CAT)
	var walker := home.pet.walker as PetClimber
	_content(home)
	for id: StringName in [&"cat_tree_small", &"cat_tree_big", &"cat_tree_trunk", &"cat_window_seat", &"cat_climb_steps"]:
		var item: FurnitureData = Catalog.find(id)
		home.brain.interrupt()
		await _until(5.0, func() -> bool: return not walker.is_leaping())
		home.furnishing.clear()
		await _wait(0.2)
		home.pet.place(Vector2(-2.2, 2.0), 0.0)
		var piece := home.furnishing.place(item, Vector2.ZERO)
		_check(walker.seats().size() == item.perches.size(), "%s: alle %d Plaetze erreichbar" % [item.title, item.perches.size()])
		home.brain.process_mode = Node.PROCESS_MODE_DISABLED
		var top := PetFlyer.Seat.of(piece, item.perches.size() - 1)
		walker.climb_to(top)
		var clips := {}
		var jump := 0.0
		var last := home.pet.model.position
		var up := false
		for i in 1200:
			await process_frame
			clips[home.pet.life.current_act()] = true
			jump = maxf(jump, last.distance_to(home.pet.model.position))
			last = home.pet.model.position
			if walker.seat != null and walker.seat.index == top.index and not walker.is_busy():
				up = true
				break
		_check(up and home.pet.model.position.distance_to(top.pose().origin) < 0.02, "sitzt ganz oben (%.2f)" % home.pet.model.position.y)
		_check(clips.has(&"climb") == (item.perches[0].y > PetClimber.JUMP_UP) and jump < 0.4, "%s, ohne zu springen im Bild (%.2f)" % ["am Stamm hinauf" if clips.has(&"climb") else "Stufe um Stufe", jump])
		walker.go(Vector2(-2.2, 2.0))
		_check(await _until(40.0, func() -> bool: return not walker.is_busy()) and home.pet.model.position.y < 0.05 and home.pet.spot().distance_to(Vector2(-2.2, 2.0)) < 0.3, "und wieder herunter")
		home.brain.process_mode = Node.PROCESS_MODE_INHERIT
	print("Unterbrechen")
	home.furnishing.clear()
	var tree := home.furnishing.place(Catalog.find(&"cat_tree_big"), Vector2.ZERO)
	home.care.climb()
	_check(await _until(40.0, func() -> bool: return walker.is_leaping()), "der Knopf Klettern wirkt")
	home.brain.interrupt()
	_check(await _until(4.0, func() -> bool: return not walker.is_leaping()), "ein Sprung wird immer zu Ende gebracht")
	home.care.climb()
	await _until(40.0, func() -> bool: return walker.is_perched())
	await _wait(0.5)
	home.furnishing.remove(tree)
	_check(await _until(6.0, func() -> bool: return not walker.is_perched() and not walker.is_leaping() and home.pet.model.position.y < 0.05), "Baum weg: sie kommt sanft am Boden an")
	home.furnishing.place(Catalog.find(&"cat_tree_big"), Vector2.ZERO)
	home.brain.request(^"Climb")
	await _until(40.0, func() -> bool: return walker.is_perched())
	home.furnishing.place(Catalog.find(&"cat_bowl_fish"), home.furnishing.find_space(Catalog.find(&"cat_bowl_fish"), Vector2(2, 1.5)))
	home.needs.set_value(&"hunger", 30.0)
	home.care.feed(Catalog.find(&"cat_food_dry"))
	_check(await _until(60.0, func() -> bool: return home.needs.value(&"hunger") > 50.0) and home.pet.model.position.y < 0.05, "zum Fressen springt sie herunter")
	await _close_room(room)


func _test_neighbours() -> void:
	print("Neugier auf die Nachbarn")
	var room := await _open_with_cat([&"parrot", &"goldfish", &"hamster", &"guinea_pig"])
	var home := room.home_of(CAT)
	var walker := home.pet.walker as PetClimber
	var watch := home.brain.find(^"WatchNeighbour")
	for each in room.homes:
		_content(each)
	watch._quiet_until = watch._clock + 100.0
	_check(watch.wish() == 0.0, "nicht staendig")
	for other: StringName in [&"parrot", &"hamster", &"guinea_pig"]:
		watch._quiet_until = watch._clock + 100.0
		room.friends.heard(room.home_of(other), {&"parrot": "chirp_1", &"hamster": "squeak_happy_1", &"guinea_pig": "wheek_1"}[other])
		watch._clock += 2.0
		_check(watch.wish() >= 0.3, "ein Ton macht sie neugierig: %s (%.2f)" % [other, watch.wish()])
		# Schaut sie gerade schon von selbst jemandem zu, erst das zu Ende bringen: gemeint ist der Blick nach diesem Ton
		await _until(40.0, func() -> bool: return not home.brain.is_doing(^"WatchNeighbour"))
		watch._quiet_until = 0.0
		home.brain.request(^"WatchNeighbour")
		var started := await _until(20.0, func() -> bool: return home.brain.is_doing(^"WatchNeighbour"))
		var looked := false
		for i in 1800:
			await process_frame
			if not home.brain.is_doing(^"WatchNeighbour"):
				break
			looked = looked or home.get_node(NodePath(str(home.get_path_to(home.pet.skeleton)) + "/GazeLayer")).is_watching()
		_check(looked and _is_inside(home), "schaut hin und bleibt in ihrer Ecke (begonnen %s, geschaut %s, drinnen %s, danach %s)" % [started, looked, _is_inside(home), home.brain.current.name])
	print("Freunde")
	for other: StringName in [&"arctic_fox", &"parrot", &"goldfish", &"hamster", &"guinea_pig"]:
		var meetings := MeetingData.for_pair(CAT, other, 0.0)
		_check(not meetings.is_empty() and meetings.all(func(data: MeetingData) -> bool: return data.suits(CAT, other) == 3), "eigene Begegnung mit %s" % other)
	for other: StringName in [&"goldfish", &"parrot", &"arctic_fox"]:
		for each in room.homes:
			_content(each)
		var pair := room.friends.relationships.between(CAT, other)
		var value := pair.value
		var why: String = room.friends.bring_together(CAT, other)
		var inside := true
		var frames := 2700
		while frames > 0 and room.friends.current != null:
			await process_frame
			frames -= 1
			inside = inside and _is_inside(home)
		_check(why == "" and frames > 0 and pair.value > value and inside, "Begegnung mit %s, jeder bleibt bei sich (%.1f) %s" % [other, pair.value, why])
	print("Drei Minuten fuer sich")
	# In den Garten geht sie hier nicht; das prueft test_garden.gd
	home.brain.find(^"Stroll")._quiet_until = 1e6
	var inside := true
	var others := true
	var high := 0
	var done := {}
	for i in 5400:
		await process_frame
		inside = inside and _is_inside(home)
		high += 1 if walker.is_perched() else 0
		done[home.brain.current.name if home.brain.current != null else &""] = true
		for each in room.homes:
			if each != home and each.pet.model.global_position.distance_to(home.pet.model.global_position) < 0.35:
				others = false
	_check(inside, "sie bleibt in der Katzenecke (%s)" % [done.keys()])
	_check(others, "und kommt keinem zu nahe; %.0f s sass sie oben" % (high / 30.0))
	await _close_room(room)


func _swatches(looks: LookEditor, part: String) -> Array[Node]:
	return looks._rows.get_node(part).get_children()


## Auflegen, ziehen, loslassen.
func _finger(index: int, at: Vector2, by: Vector2) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = index
	touch.position = at
	touch.pressed = true
	root.push_input(touch, true)
	var drag := InputEventScreenDrag.new()
	drag.index = index
	drag.position = at + by
	drag.relative = by
	root.push_input(drag, true)
	touch = touch.duplicate()
	touch.position = at + by
	touch.pressed = false
	root.push_input(touch, true)


func _wears(room: LivingRoom, coat: StringName, eyes: StringName) -> bool:
	var pet := room.home_of(CAT).pet
	var look := pet.animal.looks[0].choice(coat)
	var body: MeshInstance3D = pet.model.get_node("Model/cat_rig/Skeleton3D/cat_body")
	var skin := body.get_surface_override_material(0) as BaseMaterial3D
	var plain := body.mesh.surface_get_material(0) as BaseMaterial3D
	var wanted := look.texture() if look.texture_path != "" else plain.albedo_texture
	var hair := skin.next_pass as ShaderMaterial
	var eye: MeshInstance3D = pet.model.get_node("Model/cat_rig/Skeleton3D/cat_eye_L")
	var eye_look := pet.animal.looks[1].choice(eyes)
	var eye_wanted := eye_look.texture() if eye_look.texture_path != "" else (eye.mesh.surface_get_material(0) as BaseMaterial3D).albedo_texture
	return skin.albedo_texture == wanted and hair.get_shader_parameter("albedo_texture") == wanted \
			and (eye.get_active_material(0) as BaseMaterial3D).albedo_texture == eye_wanted


func _test_colors() -> void:
	print("Farben aussuchen")
	var cat: AnimalData = load("res://game/data/animals/cat.tres")
	_check(cat.looks.size() == 2 and cat.looks[0].choices.size() == 8 and cat.looks[1].choices.size() == 4, "8 Felle und 4 Augenfarben")
	var pictures := {}
	var entry := PetBook.Entry.new()
	for coat in cat.looks[0].choices:
		for eyes in cat.looks[1].choices:
			entry.look[&"coat"] = coat.id
			entry.look[&"eyes"] = eyes.id
			pictures[cat.portrait_of(entry)] = true
	_check(pictures.size() == 32 and not pictures.has(null), "zu jeder Mischung ein eigenes Bild")
	var room := await _open_room()
	room.asks_names = true
	room.state.inventory.earn(9000)
	var names := room.hud.names
	var looks := room.hud.looks
	var panel := room.hud.panel
	await panel._buy(Catalog.find(&"pet_hamster"))
	while room.hud.moving_in.visible:
		await process_frame
	_check(names.visible and not looks.visible and not names._look.visible, "der Hamster hat keine Farbwahl")
	names._confirm()
	var coins := room.state.inventory.coins
	for again: bool in [false, true]:
		panel.open(true, ItemData.Category.PET, ItemPanel.PETS)
		panel._buy(Catalog.find(&"pet_cat"))
		while not looks.visible:
			await process_frame
		if not again:
			_check(room.home_of(CAT) == null and room.state.inventory.coins == coins and not room.hud.moving_in.visible, "erst aussuchen, dann bezahlen")
			_check(_swatches(looks, "coat").size() == 8 and _swatches(looks, "eyes").size() == 4 and "420" in looks._done.text, "Farben und Preis stehen da")
			_check(root.disable_3d and looks._stage._pet != null, "das Tier steht auf der Buehne, das Zimmer ruht")
			var yaw := looks._stage._yaw
			looks._stage.turn(Vector2(120, 0))
			looks._stage.zoom(0.8)
			await process_frame
			_check(not is_equal_approx(looks._stage._yaw, yaw) and looks._stage._camera.position.z < looks._stage._far, "drehen und heranholen")
			yaw = looks._stage._yaw
			_finger(0, Vector2(300, 400), Vector2(80, 0))
			await process_frame
			_check(absf(looks._stage._yaw - yaw) > 20.0 and looks._stage._touches.is_empty(), "auch mit dem Finger (%.0f Grad)" % (looks._stage._yaw - yaw))
			looks._close({})
			await process_frame
			_check(room.home_of(CAT) == null and room.state.inventory.coins == coins and not root.disable_3d and room.loader._kept.is_empty(), "das Kreuz kauft nichts")
	_check(_swatches(looks, "coat")[0].chosen and _swatches(looks, "eyes")[0].chosen, "zuerst ist sie silbern mit gruenen Augen")
	_swatches(looks, "coat")[1].pressed.emit()
	_swatches(looks, "eyes")[1].pressed.emit()
	_check(_swatches(looks, "coat")[1].chosen and not _swatches(looks, "coat")[0].chosen, "  der gewaehlte Knopf ist markiert")
	var fur_on_stage: DyedFur = looks._stage._pet.get_node("BodyFur")
	_check(fur_on_stage.texture == load("res://animals/cat/coats/coat_red.png"), "  und die Vorschau traegt sie")
	looks._done.pressed.emit()
	while room.hud.moving_in.visible:
		await process_frame
	await process_frame
	_check(_wears(room, &"red", &"blue") and room.state.inventory.coins == coins - 420, "gekauft, und sie ist rot mit blauen Augen")
	_check(names.visible and not names._look.visible, "dann kommt die Frage nach dem Namen")
	names._field.text = "Mina"
	names._confirm()
	_check(not names.visible and room.home_of(CAT).pet_name == "Mina", "Name und Farbe zusammen bestaetigt")
	var red := room.home_of(CAT).portrait
	_check(room.hud._pets_row.get_children().any(func(button: Button) -> bool: return button.icon == red), "der Tierknopf zeigt die rote Katze")
	# Spaeter aendern
	room.hud.rename(room.home_of(CAT))
	_check(names._look.visible, "spaeter gibt es dort den Knopf fuer die Farben")
	names._look.pressed.emit()
	_check(looks.visible and not names.visible and _swatches(looks, "coat")[1].chosen, "  er zeigt, was sie traegt")
	looks.pick(&"coat", &"black")
	_check(_wears(room, &"red", &"blue"), "  im Zimmer aendert sich noch nichts")
	looks._done.pressed.emit()
	await process_frame
	_check(_wears(room, &"black", &"blue"), "spaeter umfaerben geht auch")
	var fur: DyedFur = room.home_of(CAT).pet.model.get_node("BodyFur")
	_check(fur._shells[0].shader != FurShells.SHELL_SHADER and fur._shells[0].shader != FurShells.FAST_SHADER, "  dunkles Fell hat seinen eigenen Shader")
	fur.fast_light = not fur.fast_light
	await process_frame
	await process_frame
	_check(_wears(room, &"black", &"blue") and fur._shells[0].shader == DyedFur._dark(FurShells.FAST_SHADER if fur.fast_light else FurShells.SHELL_SHADER), "  auch nach einem Wechsel der Qualitaet")
	room.hud.restyle(room.home_of(CAT).profile)
	looks._surprise()
	looks._close({})
	await process_frame
	_check(_wears(room, &"black", &"blue"), "Abbrechen aendert nichts")
	room.state.book.paint(room.home_of(CAT).profile, {&"coat": &"red", &"eyes": &"blue"})
	_check(fur._shells[0].shader == FurShells.FAST_SHADER or fur._shells[0].shader == FurShells.SHELL_SHADER, "  helles Fell nimmt wieder den gemeinsamen Shader")
	await _close_room(room)
	room = await _open_room()
	_check(_wears(room, &"red", &"blue") and room.home_of(CAT).pet_name == "Mina", "nach dem Neustart ist sie noch rot")
	await _close_room(room)
	# Spielstand aus Prototyp 37 (Fell und Augen einzeln), aus Prototyp 33 und einer mit unbekannter Farbe
	for coat: String in ["red", "", "neon"]:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_save))
		_forget_colors(data, coat)
		var file := FileAccess.open(_save, FileAccess.WRITE)
		file.store_string(JSON.stringify(data))
		file.close()
		room = await _open_room()
		_check(_wears(room, &"red" if coat == "red" else &"silver", &"green"), "alter Spielstand mit Fell '%s'" % coat)
		await _close_room(room)


func _forget_colors(data: Variant, coat: String) -> void:
	if data is Array:
		for part: Variant in data:
			_forget_colors(part, coat)
	elif data is Dictionary:
		if data.has("species"):
			data.erase("look")
			data.erase("coat")
			data.erase("eyes")
			if coat != "":
				data["coat"] = coat
				data["eyes"] = coat
		for key: Variant in data:
			_forget_colors(data[key], coat)
