extends SceneTree
## Prueft das Meerschweinchen im Spiel: Shop, Kauf, Gehege, Beduerfnisse, Heu, Neugier auf den Hamster, Namen, Spielstand.
##   godot --headless --fixed-fps 30 --path . --script res://tests/test_guinea_home.gd [-- 1|2|3]

const ROOM := "res://game/room/living_room.tscn"
const PEN := &"guinea_pen"
const PIG := &"guinea_pig"

var _failed := 0
var _save := "user://test_g%d.json" % OS.get_process_id()


func _initialize() -> void:
	var parts: Array[Callable] = [_test_buying, _test_life, _test_neighbour]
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


## Raum mit gekauftem Meerschweinchen, auf Wunsch auch mit Hamster.
func _open_with_pig(hamster := false) -> LivingRoom:
	for ending: String in ["", ".bak", ".new"]:
		if FileAccess.file_exists(_save + ending):
			DirAccess.remove_absolute(_save + ending)
	var room := await _open_room()
	room.state.inventory.earn(9000)
	if hamster:
		room.state.shop.buy(Catalog.find(&"pet_hamster"))
		room.home_of(&"hamster").world.hour = func() -> float: return 20.0
	room.state.shop.buy(Catalog.find(&"pet_guinea_pig"))
	room.friends._next_in = 1e6
	return room


func _test_buying() -> void:
	print("Shop")
	for wanted: Array in [[ItemData.Category.BED, 3], [ItemData.Category.TUNNEL, 3], [ItemData.Category.BOWL, 5], [ItemData.Category.TOY, 3], [ItemData.Category.BEDDING, 3], [ItemData.Category.FOOD, 3], [ItemData.Category.DECOR, 3]]:
		var sold := Catalog.in_category(wanted[0], PEN).filter(func(item: ItemData) -> bool: return item.for_sale and item.price > 0 and not item is ToyData)
		_check(sold.size() == wanted[1], "%s: %d" % [ItemData.CATEGORY_NAMES[wanted[0]], sold.size()])
		_check(sold.all(func(item: ItemData) -> bool: return not item.fits_habitat(&"hamster_cage") and item.icon != null), "%s: nichts davon gehoert in den Hamsterkaefig" % ItemData.CATEGORY_NAMES[wanted[0]])
	print("Kaufen")
	var room := await _open_with_pig(true)
	var shop := room.state.shop
	var home := room.home_of(PIG) as Enclosure
	var hamster := room.home_of(&"hamster")
	_check(home != null and room.current == home, "es ist da, und man ist gleich dort")
	_check(home != hamster and home.host() == home and home.inmates().size() == 1 and hamster.inmates().size() == 1, "Hamster und Meerschweinchen wohnen getrennt")
	_check(home.animal.joins == &"" and hamster.animal.joins == &"", "keins kann beim anderen einziehen")
	var piece := room.furnishing.find(PEN)
	_check(room.furnishing.fits(piece.data, piece.spot, piece.yaw, piece), "das Gehege steht frei (%s)" % piece.spot)
	_check(home.size.x * home.scale_in_room * home.size.y * home.scale_in_room > 1.5 * hamster.size.x * hamster.size.y * 0.24 * 0.24, "es ist deutlich groesser als der Hamsterkaefig")
	for role: StringName in [&"bed", &"hay", &"tunnel", &"food_bowl", &"water", &"toy"]:
		_check(home.furnishing.find_role(role) != null and (role in [&"food_bowl", &"water", &"toy"] or not home.furnishing.usable(role).is_empty()), "Grundausstattung, von vorn erreichbar: %s" % role)
	_check(home.furnishing.placed.all(func(p: Furnishing.Placed) -> bool: return home.furnishing.fits(p.data, p.spot, p.yaw, p)), "nichts ueberschneidet sich")
	_check(home.bedding() != null and home.posts.size() == 8, "Einstreu, vier Pfosten und vier Leisten")
	_check(shop.check(Catalog.find(&"pet_guinea_pig")) == Shop.Result.OK and home.has_place(), "fuer ein zweites ist noch Platz")
	print("Einrichten")
	for item in Catalog.all():
		if item.habitat != PEN or not item is FurnitureData or not item.for_sale:
			continue
		if not room.state.inventory.owns(item.id):
			_check(shop.buy(item) == Shop.Result.OK, "gekauft: %s" % item.title)
		var spot := home.furnishing.find_space(item, Vector2(0, 0.3))
		if is_nan(spot.x):
			for other in home.furnishing.placed.duplicate():
				home.furnishing.remove(other)
			spot = home.furnishing.find_space(item, Vector2(0, 0.3))
		_check(home.furnishing.place(item, spot) != null, "aufgestellt: %s" % item.title)
	_check(home.furnishing.find_role(&"water") != null and home.furnishing.find_role(&"food_bowl") != null, "Naepfe lassen sich nicht wegraeumen")
	for id: StringName in [&"pig_litter_fleece", &"pig_litter_meadow"]:
		shop.buy(Catalog.find(id))
		_check(home.bedding().id == id, "Einstreu gewechselt: %s" % id)
	print("Name")
	_check(home.pet_name == "Momo", "Vorschlag Momo")
	home.profile.rename("Wuschel") if home.profile.has_method(&"rename") else home.profile.set(&"name", "Wuschel")
	home.needs.set_value(&"hunger", 44.0)
	home.bond.points = 31.0
	var pieces := home.furnishing.placed.size()
	var stands := piece.spot
	await _close_room(room)
	print("Laden")
	room = await _open_room()
	home = room.home_of(PIG)
	_check(home != null and home.pet_name == "Wuschel", "Name bleibt")
	_check(home.furnishing.placed.size() == pieces and home.bedding().id == &"pig_litter_meadow" and home.bond.points >= 31.0 and absf(home.needs.value(&"hunger") - 44.0) < 1.0, "Einrichtung, Einstreu, Freundschaft und Hunger bleiben")
	_check(room.furnishing.find(PEN).spot.distance_to(stands) < 0.01 and room.home_of(&"hamster") != null, "Gehege steht noch da, der Hamster auch")
	await _close_room(room)


func _test_life() -> void:
	print("Alltag")
	var room := await _open_with_pig()
	var home := room.home_of(PIG)
	var needs := home.needs
	var brain := home.brain
	for need in needs.list:
		needs.set_value(need.id, 60.0)
	_check(home.care.feed(Catalog.find(&"pig_food_pellets")), "Napf fuellen")
	_check(await _until(40.0, func() -> bool: return needs.value(&"hunger") > 85.0), "es frisst (%.0f)" % needs.value(&"hunger"))
	needs.set_value(&"thirst", 40.0)
	home.care.give_water()
	_check(await _until(40.0, func() -> bool: return needs.value(&"thirst") > 70.0), "es trinkt aus dem Napf (%.0f)" % needs.value(&"thirst"))
	await _until(12.0, func() -> bool: return not brain.is_doing(^"Drink"))
	needs.set_value(&"hunger", 40.0)
	home.care.offer_hay()
	var rack := home.furnishing.find_role(&"hay")
	_check(await _until(30.0, func() -> bool: return home.pet.life.current_act() == &"browse"), "es zupft Heu")
	_check(home.pet.spot().distance_to(rack.beside(Vector2(0, rack.data.use_from))) < 0.2, "genau vor der Raufe")
	_check(await _until(20.0, func() -> bool: return needs.value(&"hunger") > 50.0), "Heu stillt den kleinen Hunger (%.0f)" % needs.value(&"hunger"))
	await _until(20.0, func() -> bool: return not brain.is_doing(^"NibbleHay"))
	needs.set_value(&"hunger", 80.0)
	brain.request(^"NibbleHay")
	await _until(3.0, func() -> bool: return brain.is_doing(^"NibbleHay"))
	await _until(30.0, func() -> bool: return not brain.is_doing(^"NibbleHay"))
	_check(needs.value(&"hunger") < 81.0, "satt macht nur der Napf")
	var tunnel := home.furnishing.find_role(&"tunnel")
	brain.request(^"ExploreTunnel")
	_check(await _until(40.0, func() -> bool: return home.pet.spot().distance_to(tunnel.spot) < 0.25), "es laeuft durch den Tunnel")
	await _until(20.0, func() -> bool: return not brain.is_doing(^"ExploreTunnel"))
	needs.set_value(&"joy", 50.0)
	home.care.use_toys()
	_check(await _until(40.0, func() -> bool: return needs.value(&"joy") > 57.0), "Spielzeug macht froh")
	await _until(20.0, func() -> bool: return not brain.is_doing(^"UseToy"))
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
	_check(await _until(40.0, func() -> bool: return home.care.is_asleep()) and home.pet.spot().distance_to(home.furnishing.find_role(&"bed").spot) < 0.5, "es schlaeft im Haeuschen")
	home.care.wake()
	_check(await _until(15.0, func() -> bool: return not home.care.is_asleep()), "aufwecken geht")
	var inside := true
	for i in 1800:
		await process_frame
		var at := home.pet.spot()
		inside = inside and absf(at.x) < home.size.x / 2.0 and absf(at.y) < home.size.y / 2.0
	_check(inside, "eine Minute fuer sich: es bleibt im Gehege")
	await _close_room(room)


func _test_neighbour() -> void:
	print("Neugier auf den Hamster")
	var alone := await _open_with_pig()
	var watch := alone.home_of(PIG).brain.find(^"WatchNeighbour")
	watch._quiet_until = 0.0
	_check(watch.wish() == 0.0, "ohne Hamster gibt es nichts zu schauen")
	await _close_room(alone)
	var room := await _open_with_pig(true)
	var home := room.home_of(PIG)
	var hamster := room.home_of(&"hamster")
	watch = home.brain.find(^"WatchNeighbour")
	for each: PetHome in [home, hamster]:
		for need in each.needs.list:
			each.needs.set_value(need.id, 95.0)
	home.pet.place(home.map.nearest_free(Vector2(-3.0, 0.6)), 0.0)
	var to_hamster := func() -> float: return home.pet.model.global_position.distance_to(hamster.pet.model.global_position)
	watch._quiet_until = watch._clock + 30.0
	_check(watch.wish() == 0.0, "nicht staendig")
	room.friends.heard(hamster, "squeak_happy_1")
	watch._clock += 2.0
	_check(watch.wish() >= 0.3, "ein Ton vom Hamster macht es neugierig (%.2f)" % watch.wish())
	var before: float = to_hamster.call()
	home.brain.request(^"WatchNeighbour")
	var clips := {}
	var looked := false
	var nearest := before
	hamster.brain.request(^"RunWheel")
	await _until(3.0, func() -> bool: return home.brain.is_doing(^"WatchNeighbour"))
	for i in 1500:
		await process_frame
		if not home.brain.is_doing(^"WatchNeighbour"):
			break
		clips[home.pet.life.current_act()] = true
		looked = looked or home.get_node(NodePath(str(home.get_path_to(home.pet.skeleton)) + "/GazeLayer")).is_watching()
		nearest = minf(nearest, to_hamster.call())
	_check(nearest < before - 0.5, "es laeuft an die Seite zum Hamster (%.1f -> %.1f m)" % [before, nearest])
	_check(clips.has(&"peek") and looked, "reckt sich und schaut ihm nach")
	_check(clips.has(&"joy") or clips.has(&"wheek") or clips.has(&"sniff"), "und reagiert auf ihn (%s)" % [clips.keys()])
	_check(absf(home.pet.spot().x) < home.size.x / 2.0 and absf(home.pet.spot().y) < home.size.y / 2.0, "bleibt dabei im eigenen Gehege")
	hamster.brain.request(^"Sleep")
	await _until(40.0, func() -> bool: return hamster.pet.life.posture == &"sleep")
	watch._quiet_until = 0.0
	_check(watch.wish() == 0.0, "ein schlafender Hamster wird in Ruhe gelassen")
	hamster.care.wake()
	await _until(15.0, func() -> bool: return hamster.pet.life.posture != &"sleep")
	print("Freunde")
	var pair := room.friends.relationships.between(PIG, &"hamster")
	for other: StringName in [&"hamster", &"arctic_fox"]:
		_check(MeetingData.for_pair(PIG, other, 0.0).all(func(data: MeetingData) -> bool: return data.suits(PIG, other) == 3), "eigene Begegnung mit %s" % other)
	for each in hamster.needs.list:
		hamster.needs.set_value(each.id, 95.0)
		home.needs.set_value(each.id, 95.0)
	var value := pair.value
	_check(room.friends.bring_together(PIG, &"hamster") == "", "Begegnung mit dem Hamster beginnt")
	var ok := await _until(80.0, func() -> bool: return room.friends.current == null)
	_check(ok and pair.value > value, "sie werden vertrauter (%.1f)" % pair.value)
	_check(home.pet.model.get_parent() != hamster.pet.model.get_parent() and home.pet.spot().length() < home.size.length() / 2.0, "jedes in seinem Gehege")
	await _close_room(room)
