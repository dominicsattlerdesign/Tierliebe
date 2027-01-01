extends SceneTree
## Prueft zwei Tiere in einem Zuhause: Hamster, Meerschweinchen, Papagei, Schlange.
##   godot --headless --fixed-fps 30 --path . --script res://tests/test_two_homes.gd [-- 1|2|3|4|5]

const ROOM := "res://game/room/living_room.tscn"
const SPECIES: Array[StringName] = [&"hamster", &"guinea_pig", &"parrot", &"snake"]

var _failed := 0
var _save := "user://test_two%d.json" % OS.get_process_id()


func _initialize() -> void:
	seed(7)
	var wanted := OS.get_cmdline_user_args()
	for i in SPECIES.size():
		if wanted.is_empty() or str(i + 1) in wanted:
			await _test(SPECIES[i])
	if wanted.is_empty() or "5" in wanted:
		await _test_old_save()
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


func _open_room() -> LivingRoom:
	var room: LivingRoom = load(ROOM).instantiate()
	room.get_node("State").save_path = _save
	room.asks_names = false
	root.add_child(room)
	await process_frame
	await process_frame
	room.friends._next_in = 1e6
	for home in room.homes:
		home.world.hour = func() -> float: return 20.0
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


func _fill(home: PetHome, value := 90.0) -> void:
	for need in home.needs.list:
		home.needs.set_value(need.id, value)


func _both(room: LivingRoom, species: StringName) -> Array[PetHome]:
	return room.homes.filter(func(home: PetHome) -> bool: return home.animal.id == species)


func _buy(room: LivingRoom, species: StringName) -> bool:
	return room.state.shop.buy(Catalog.find(StringName("pet_" + species))) == Shop.Result.OK


func _gap(a: PetHome, b: PetHome) -> float:
	return a.pet.model.position.distance_to(b.pet.model.position)


func _test(species: StringName) -> void:
	print("Zwei: %s" % species)
	_clean()
	var room := await _open_room()
	room.state.inventory.earn(9000)
	_check(_buy(room, species), "das erste kaufen")
	var a := room.home_of(species) as Enclosure
	var cages := room.furnishing.placed.size()
	var pieces := a.furnishing.placed.size()
	_check(_buy(room, species), "das zweite kaufen")
	var both := _both(room, species)
	_check(both.size() == 2, "zwei Tiere")
	if both.size() < 2:
		return
	var b := both[1] as Enclosure
	_check(room.current == b and b.host() == a and a.inmates() == [a, b] and b.furnishing == a.furnishing and b.feeding == a.feeding, "sie teilen sich Zuhause, Moebel und Futter")
	_check(room.furnishing.placed.size() == cages and b.piece_in_room() == a.piece_in_room(), "kein zweiter Kaefig im Zimmer")
	_check(a.furnishing.placed.size() >= pieces and a.furnishing.placed.all(func(p: Furnishing.Placed) -> bool: return a.furnishing.fits(p.data, p.spot, p.yaw, p)), "das zweite bringt ein Bett mit, nichts ueberschneidet sich (%d statt %d Sachen, %d Betten)" % [a.furnishing.placed.size(), pieces, a.furnishing.with_role(&"bed").size()])
	var gift := Catalog.find(a.animal.habitat.mate_brings) as FurnitureData
	var turns: Array[float] = [0.0, PI / 2, PI, -PI / 2]
	_check(a.furnishing.count(gift.id) == 2 or room.hud._hint.text.contains("Meine Sachen"), "sonst sagt ein Satz, wo das Bett liegt; selbst aufstellbar: %s" % turns.any(func(turn: float) -> bool: return not is_nan(a.furnishing.find_space(gift, Vector2.ZERO, turn).x)))
	_check(a.pet_name != b.pet_name and a.needs != b.needs and a.bond != b.bond, "eigener Name, eigene Werte (%s, %s)" % [a.pet_name, b.pet_name])
	_check(a.transform.is_equal_approx(b.transform), "am selben Ort")
	_check(room.hud._mates_row.visible and room.hud._mates_row.get_child_count() == 2, "beide haben einen Knopf")
	if species != &"snake":
		_check(room._hindrance(Catalog.find(StringName("pet_" + species))) != "" and not _buy(room, species), "ein drittes passt nicht: %s" % room._hindrance(Catalog.find(StringName("pet_" + species))))
	for home in both:
		home.world.hour = func() -> float: return 20.0
	# Antippen
	var eye := a.to_local(room.rig.camera.global_position)
	a.pet.place(a.map.nearest_free(Vector2(-1.2, 0.9)), 0.0)
	b.pet.place(a.map.nearest_free(Vector2(1.2, 0.9)), 0.0)
	await process_frame
	await process_frame
	eye = b.to_local(room.rig.camera.global_position)
	_check(b.tapped(eye, (a.pet.head_position() - eye).normalized()) and room.current == a, "ein Tipp auf das andere besucht es")
	await _live(room, a, b)
	await _eat(room, a, b)
	await _sleep(a, b)
	if species == &"hamster":
		await _wheel(a, b)
	elif species == &"parrot":
		await _fly(room, a, b)
	elif species == &"snake":
		await _warm(a, b)
	# Pflege fuer beide
	for home in both:
		_fill(home)
		home.needs.set_value(&"cleanliness", 20.0)
	if a.bedding() != null:
		a.needs.set_value(&"cleanliness", 99.0)
		var other := Catalog.in_category(ItemData.Category.BEDDING, a.animal.habitat.id).filter(func(item: ItemData) -> bool: return item != a.bedding())[0] as BeddingData
		room.state.inventory.add(other.id)
		a.care.change_bedding(other)
		_check(b.needs.value(&"cleanliness") > 30.0 and a.bedding() == other and b.bedding() == null, "frische Einstreu hilft beiden (%.0f)" % b.needs.value(&"cleanliness"))
	# Begegnung
	for home in both:
		_fill(home)
	await _until(60.0, func() -> bool: return both.all(func(home: PetHome) -> bool: return not home.care.is_asleep() and home.brain.current.can_be_interrupted()))
	var pair := room.friends.relationships.between(a.id, b.id)
	var value := pair.value
	var why := room.friends.bring_together(a.id, b.id)
	_check(why == "", "sie begegnen sich %s" % why)
	_check(await _until(90.0, func() -> bool: return room.friends.current == null) and pair.value > value, "und moegen sich danach mehr (%.1f)" % pair.value)
	# Speichern
	room.state.book.rename(b.profile, "Zwilling")
	a.needs.set_value(&"hunger", 71.0)
	b.needs.set_value(&"hunger", 44.0)
	pieces = a.furnishing.placed.size()
	var coins := room.state.inventory.coins
	await _close_room(room)
	room = await _open_room()
	both = _both(room, species)
	a = both[0]
	b = both[1]
	_check(both.size() == 2 and b.host() == a and b.pet_name == "Zwilling" and room.furnishing.placed.size() == cages, "nach dem Laden wohnen sie wieder zusammen")
	_check(absf(a.needs.value(&"hunger") - 71.0) < 1.5 and absf(b.needs.value(&"hunger") - 44.0) < 1.5 and a.furnishing.placed.size() == pieces and room.state.inventory.coins == coins, "Werte, Moebel und Muenzen stimmen")
	if species == &"parrot":
		for size: StringName in [&"aviary_large", &"aviary_medium"]:
			var bigger := Catalog.find(size)
			if bigger == null:
				continue
			room.state.inventory.earn(3000)
			room.visit(b)
			b.wants_out = true
			await _until(60.0, func() -> bool: return b.is_out)
			_check(room.state.shop.buy(bigger) == Shop.Result.OK and a.housing == bigger and b.housing == bigger and a.size == b.size and not b.is_out, "beide ziehen mit um: %s" % bigger.title)
			break
	await _close_room(room)


## Mehrere Minuten Alltag: nie ineinander, nie im Moebel, keins haengt fest.
func _live(room: LivingRoom, a: Enclosure, b: Enclosure) -> void:
	var most := 0
	var deep := 0
	var frames := 0
	var nearest := INF
	var doing := [{}, {}]
	var travelled := [0.0, 0.0]
	var last := [a.pet.spot(), b.pet.spot()]
	var outside := 0
	var at := {}
	for i in 30 * 200:
		if i % 600 == 0:
			for home: PetHome in [a, b]:
				_fill(home, 92.0)
		await process_frame
		frames += 1
		for k in 2:
			var home: Enclosure = [a, b][k]
			doing[k][home.brain.current.name] = true
			travelled[k] += home.pet.spot().distance_to(last[k])
			last[k] = home.pet.spot()
			outside += int(not (home is Aviary and (home.flyer.seat != null or home.flyer.is_airborne())) and home.map.keep_inside(home.pet.spot()).distance_to(home.pet.spot()) > 0.35)
		var room_for := (a.animal.walk_radius + b.animal.walk_radius) * 0.95
		var close := _gap(a, b)
		nearest = minf(nearest, close)
		if close < room_for * 0.6:
			most += 1
			var key := "%s/%s" % [a.brain.current.name, b.brain.current.name]
			at[key] = at.get(key, 0) + 1
		deep += int(close < room_for * 0.3)
	_check(most < frames * 0.02 and deep < 20, "sie stecken nicht ineinander (%d und %d von %d Bildern, naechster Abstand %.2f) %s" % [most, deep, frames, nearest, at])
	_check(outside == 0 and travelled.min() > 8.0, "beide sind unterwegs und bleiben drin (%.0f m, %.0f m)" % travelled)
	_check(mini(doing[0].size(), doing[1].size()) >= (3 if a.animal.id == &"hamster" else 5), "beide tun Verschiedenes: %s | %s" % [", ".join(doing[0].keys()), ", ".join(doing[1].keys())])


func _eat(room: LivingRoom, a: Enclosure, b: Enclosure) -> void:
	var food: ItemData = room.state.inventory.owned(ItemData.Category.FOOD, a.animal.habitat.id)[0]
	room.state.inventory.add(food.id, 9)
	for home: PetHome in [a, b]:
		_fill(home)
		home.needs.set_value(&"hunger", 20.0)
		home.needs.set_value(&"thirst", 20.0)
	a.feeding.clear_food()
	a.feeding.fill_water()
	room.visit(a)
	var least := INF
	var fed := 0
	for i in 30 * 150:
		if not a.feeding.has_food() and i % 150 == 0 and fed < 4 and (a.needs.value(&"hunger") < 50.0 or b.needs.value(&"hunger") < 50.0):
			fed += int(a.care.feed(food))
		if not a.feeding.has_water():
			a.feeding.fill_water()
		await process_frame
		if a.brain.current.name in [&"Eat", &"Drink"] and b.brain.current.name in [&"Eat", &"Drink"] and a.pet.life.is_acting() and b.pet.life.is_acting():
			least = minf(least, _gap(a, b))
	_check([a, b].all(func(home: PetHome) -> bool: return home.needs.value(&"hunger") > 40.0 and home.needs.value(&"thirst") > 40.0), "beide werden satt (%d Portionen; Hunger %.0f, %.0f; Durst %.0f, %.0f)" % [fed, a.needs.value(&"hunger"), b.needs.value(&"hunger"), a.needs.value(&"thirst"), b.needs.value(&"thirst")])
	_check(least > a.animal.walk_radius * 1.3, "am Napf sitzen sie nicht aufeinander (%.2f)" % least)
	_fill(a)
	a.needs.set_value(&"hunger", 99.0)
	b.needs.set_value(&"hunger", 30.0)
	a.feeding.clear_food()
	_check(a.care.feed(food), "ist eins satt, darf man trotzdem das hungrige fuettern")


func _sleep(a: Enclosure, b: Enclosure) -> void:
	for home: PetHome in [a, b]:
		_fill(home)
		home.needs.set_value(&"energy", 30.0)
	a.care.send_to_bed()
	b.care.send_to_bed()
	var ok := await _until(70.0, func() -> bool: return a.pet.life.posture == &"sleep" and b.pet.life.posture == &"sleep")
	await _until(3.0, func() -> bool: return false)
	_check(ok and _gap(a, b) > a.animal.walk_radius * 1.4, "beide schlafen, jedes fuer sich (%.2f; Betten: %s, %s)" % [_gap(a, b), _in_bed(a), _in_bed(b)])
	for home: PetHome in [a, b]:
		_fill(home)
		home.care.wake()
	await _until(20.0, func() -> bool: return a.pet.life.posture != &"sleep" and b.pet.life.posture != &"sleep")


func _in_bed(home: PetHome) -> bool:
	return home.furnishing.with_role(&"bed").any(func(bed: Furnishing.Placed) -> bool: return bed.spot.distance_to(home.pet.spot()) < 0.6)


func _wheel(a: Enclosure, b: Enclosure) -> void:
	_fill(a)
	_fill(b)
	await _until(60.0, func() -> bool: return not a.brain.is_doing(^"RunWheel") and not b.brain.is_doing(^"RunWheel"))
	b.brain.find(^"RunWheel")._quiet_until = 1e6
	a.care.run_wheel()
	await _until(40.0, func() -> bool: return a.pet.walker.treadmill)
	var said: Array[String] = []
	b.care.said.connect(func(text: String) -> void: said.append(text))
	b.care.run_wheel()
	_check(a.pet.walker.treadmill and "Im Laufrad ist gerade jemand." in said and not b.pet.walker.treadmill and [] != ["Im Laufrad ist gerade jemand."], "im Laufrad laeuft immer nur eins %s" % [said])
	_check(await _until(40.0, func() -> bool: return not a.pet.walker.treadmill), "dann ist es wieder frei")


func _fly(room: LivingRoom, a: Aviary, b: Aviary) -> void:
	for home: PetHome in [a, b]:
		_fill(home)
	room.visit(b)
	b.let_out()
	var cage := a.furnishing.global_transform
	_check(await _until(60.0, func() -> bool: return b.is_out) and not a.is_out, "der zweite fliegt allein hinaus")
	_check(a.furnishing.global_transform.is_equal_approx(cage), "die Voliere bleibt dabei stehen")
	a.let_out()
	_check(await _until(60.0, func() -> bool: return a.is_out and b.is_out), "der erste fliegt hinterher")
	var same := 0
	for i in 30 * 60:
		await process_frame
		same += int(a.flyer.seat != null and b.flyer.seat != null and _gap(a, b) < 0.5)
	_check(same == 0 and a.furnishing.global_transform.is_equal_approx(cage), "draussen sitzen sie nie aufeinander (%d)" % same)
	a.call_home()
	_check(await _until(70.0, func() -> bool: return not a.is_out) and a.transform.is_equal_approx(a.corner_frame()), "einer kommt heim")
	b.call_home()
	_check(await _until(70.0, func() -> bool: return not b.is_out) and a.transform.is_equal_approx(b.transform), "der andere auch")
	_check(await _until(10.0, func() -> bool: return not a.is_door_open() and not b.is_door_open()), "die Tuer ist wieder zu")


func _warm(a: Terrarium, b: Terrarium) -> void:
	for home: PetHome in [a, b]:
		_fill(home)
		home.needs.set_value(&"warmth", 35.0)
	b.turn_heat(32.0 - roundf(b.heat))
	await process_frame
	await process_frame
	_check(absf(a.heat - 32.0) < 0.5 and is_equal_approx(a.heat, b.heat), "eine Lampe fuer beide (%.0f)" % a.heat)
	_check(await _until(200.0, func() -> bool: return a.needs.value(&"warmth") > 60.0 and b.needs.value(&"warmth") > 60.0), "beide waermen sich auf (%.0f, %.0f)" % [a.needs.value(&"warmth"), b.needs.value(&"warmth")])
	var lamps := a.furnishing.with_role(&"heat")[0].node.get_children().filter(func(part: Node) -> bool: return part is MeshInstance3D and part.material_override is ShaderMaterial)
	_check(lamps.size() == 1, "nur ein Lichtkegel")


## Wer schon zwei Terrarien hat, behaelt beide; eine dritte Schlange zieht bei einer davon ein.
func _test_old_save() -> void:
	print("Alter Spielstand mit zwei Terrarien")
	_clean()
	var room := await _open_room()
	room.state.inventory.earn(9000)
	_buy(room, &"snake")
	var habitat := room.home_of(&"snake").animal.habitat
	habitat.places = 1
	_check(_buy(room, &"snake") and room.furnishing.count(&"terrarium") == 2, "zwei Terrarien wie bisher")
	habitat.places = 2
	await _close_room(room)
	room = await _open_room()
	var all := _both(room, &"snake")
	_check(all.size() == 2 and all[1].host() == all[1] and all[1].piece_in_room() != all[0].piece_in_room() and all[1].furnishing.placed.size() == 7, "jede wohnt weiter in ihrem")
	_check(_buy(room, &"snake") and _buy(room, &"snake") and not _buy(room, &"snake"), "eine dritte und vierte passen dazu, eine fuenfte nicht")
	all = _both(room, &"snake")
	_check(all[2].host() == all[0] and all[3].host() == all[1] and room.furnishing.count(&"terrarium") == 2, "ohne neues Terrarium")
	await _close_room(room)
