extends SceneTree
## Prueft die Schlange im Spiel: Shop, Kauf, Terrarium, Waerme, Klettern, zwei Tiere, Nachbarn, Spielstand.
##   godot --headless --fixed-fps 30 --path . --script res://tests/test_snake_home.gd [-- 1|2|3|4|5]

const ROOM := "res://game/room/living_room.tscn"
const HOME := &"terrarium"
const SNAKE := &"snake"

var _failed := 0
var _save := "user://test_sn%d.json" % OS.get_process_id()


func _initialize() -> void:
	var parts: Array[Callable] = [_test_buying, _test_warmth, _test_climbing, _test_two, _test_neighbours]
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


## Raum mit gekaufter Schlange.
func _open_with_snake(also: Array[StringName] = []) -> LivingRoom:
	for ending: String in ["", ".bak", ".new"]:
		if FileAccess.file_exists(_save + ending):
			DirAccess.remove_absolute(_save + ending)
	var room := await _open_room()
	room.state.inventory.earn(9000)
	for other in also:
		room.state.shop.buy(Catalog.find(other))
	room.state.shop.buy(Catalog.find(&"pet_snake"))
	for home in room.homes:
		home.world.hour = func() -> float: return 12.0
	room.friends._next_in = 1e6
	return room


func _fill(home: PetHome, value := 95.0) -> void:
	for need in home.needs.list:
		home.needs.set_value(need.id, value)


## Kopf und ganzer Koerper hinter der Scheibe?
func _is_inside(home: Enclosure) -> bool:
	var body: SnakeBody = (home.pet.walker as PetSlither).snake
	var all := Array(body.spots()) + [home.pet.head_position()]
	return all.all(func(p: Vector3) -> bool: return absf(p.x) < home.size.x / 2.0 and absf(p.z) < home.size.y / 2.0 and p.y > -0.02)


func _test_buying() -> void:
	print("Shop")
	for wanted: Array in [[ItemData.Category.BED, 2], [ItemData.Category.CLIMB, 2], [ItemData.Category.TECH, 1], [ItemData.Category.BOWL, 2], [ItemData.Category.BEDDING, 3], [ItemData.Category.FOOD, 3], [ItemData.Category.DECOR, 3], [ItemData.Category.PLANT, 3]]:
		var sold := Catalog.in_category(wanted[0], HOME).filter(func(item: ItemData) -> bool: return item.for_sale and item.price > 0)
		_check(sold.size() == wanted[1] and sold.all(func(item: ItemData) -> bool: return item.icon != null), "%s: %d" % [ItemData.CATEGORY_NAMES[wanted[0]], sold.size()])
	var room := await _open_room()
	room.state.inventory.earn(9000)
	print("Kaufen")
	var shop := room.state.shop
	var worn: Dictionary[StringName, StringName] = {&"skin": &"orange", &"pattern": &"spots", &"marks": &"white"}
	room._wanted_look.assign(worn)
	_check(shop.buy(Catalog.find(&"pet_snake")) == Shop.Result.OK, "gekauft")
	room._wanted_look = {} as Dictionary[StringName, StringName]
	var home := room.home_of(SNAKE) as Terrarium
	_check(home != null and room.current == home, "sie ist da, und man ist gleich dort")
	_check(worn.keys().all(func(part: StringName) -> bool: return home.profile.look.get(part) == worn[part]), "im ausgesuchten Aussehen")
	var piece := home.piece_in_room()
	_check(piece != null and piece.owner == home.id and room.furnishing.fits(piece.data, piece.spot, piece.yaw, piece), "ihr Terrarium steht frei (%s)" % piece.spot)
	_check(not room.furnishing.can_remove(piece), "und laesst sich nicht unter ihr wegraeumen")
	for role: StringName in [&"bed", &"heat", &"climb", &"food_bowl", &"water"]:
		_check(home.furnishing.find_role(role) != null and (role in [&"food_bowl", &"water", &"climb"] or not home.furnishing.usable(role).is_empty()), "Grundausstattung, erreichbar: %s" % role)
	_check(home.furnishing.placed.size() == 7 and home.furnishing.placed.all(func(p: Furnishing.Placed) -> bool: return home.furnishing.fits(p.data, p.spot, p.yaw, p)), "nichts ueberschneidet sich")
	_check(home.bedding() != null and home.bedding().id == &"ter_litter_sand" and home.posts.size() >= 4, "Bodengrund und Pfosten")
	for need: StringName in [&"hunger", &"thirst", &"energy", &"joy", &"cleanliness", &"warmth"]:
		_check(home.needs.data(need) != null, "Beduerfnis %s" % need)
	print("Einrichten")
	for item in Catalog.all():
		if item.habitat != HOME or not item is FurnitureData or not item.for_sale:
			continue
		if not room.state.inventory.owns(item.id):
			_check(shop.buy(item) == Shop.Result.OK, "gekauft: %s" % item.title)
		var spot := home.furnishing.find_space(item, Vector2(0, 0.3))
		if is_nan(spot.x):
			for other in home.furnishing.placed.duplicate():
				home.furnishing.remove(other)
			spot = home.furnishing.find_space(item, Vector2(0, 0.3))
		_check(home.furnishing.place(item, spot) != null, "aufgestellt: %s" % item.title)
	_check([&"water", &"food_bowl", &"heat"].all(func(role: StringName) -> bool: return home.furnishing.find_role(role) != null), "Wasser, Futter und Waermelampe bleiben immer")
	for id: StringName in [&"ter_litter_bark", &"ter_litter_moss"]:
		shop.buy(Catalog.find(id))
		_check(home.bedding().id == id, "Bodengrund gewechselt: %s" % id)
	home.profile.set(&"name", "Smaragd")
	home.needs.set_value(&"warmth", 44.0)
	home.heat = 29.0
	home._drift_to = 29.0
	var pieces := home.furnishing.placed.size()
	var stands := piece.spot
	var coins := room.state.inventory.coins
	await _close_room(room)
	print("Laden")
	room = await _open_room()
	home = room.home_of(SNAKE)
	_check(home != null and home.pet_name == "Smaragd" and worn.keys().all(func(part: StringName) -> bool: return home.profile.look.get(part) == worn[part]), "Name und Aussehen bleiben")
	_check(home.furnishing.placed.size() == pieces and home.bedding().id == &"ter_litter_moss" and room.state.inventory.coins == coins, "Einrichtung, Boden und Muenzen bleiben")
	_check(absf(home.needs.value(&"warmth") - 44.0) < 1.5 and absf(home.heat - 29.0) < 0.5, "Waerme und Lampe bleiben (%.0f, %.1f)" % [home.needs.value(&"warmth"), home.heat])
	_check(room.furnishing.placed.filter(func(p: Furnishing.Placed) -> bool: return p.data.id == HOME).size() == 1 and home.piece_in_room().spot.distance_to(stands) < 0.01, "ein Terrarium, am selben Platz")
	await _close_room(room)


func _test_warmth() -> void:
	print("Waerme")
	var room := await _open_with_snake()
	var home := room.home_of(SNAKE) as Terrarium
	var needs := home.needs
	_fill(home, 70.0)
	await _until(30.0, func() -> bool: return not home.brain.is_doing(^"Drink"))
	home.heat = 26.0
	home.turn_heat(0.0)
	_check(home.is_too_cold() and home.comfort() < 0.5 and needs.steady_pace[&"warmth"] > 1.5, "bei 26 Grad ist es zu kuehl, sie kuehlt schneller aus")
	needs.set_value(&"warmth", 20.0)
	_check(home.brain.find(^"Beg").wish() > 0.0, "sie bittet um Waerme")
	_check(home.pet._mood_from_needs() == &"sad", "und schaut traurig")
	needs.set_value(&"warmth", 40.0)
	home.brain.request(^"Rest")
	for i in 3:
		home.care.turn_heat(2.0)
	_check(not home.is_too_cold() and not home.is_too_hot() and home.comfort() == 1.0, "drei Mal waermer: genau richtig (%.0f Grad)" % home.heat)
	_check(await _until(40.0, func() -> bool: return home.pet.life.posture == &"sit" and home.brain.is_doing(^"Bask")), "sie legt sich unter die Lampe")
	_check(home.pet.spot().distance_to(home.sun().spot) < 0.35, "genau auf die Sonnenplatte")
	_check(await _until(30.0, func() -> bool: return needs.value(&"warmth") > 55.0), "und waermt sich auf (%.0f)" % needs.value(&"warmth"))
	home.turn_heat(20.0)
	_check(home.heat == Terrarium.HOTTEST and home.is_too_hot() and home.comfort() == 0.0, "zu heiss geht auch, hoechstens %.0f Grad" % home.heat)
	_check(needs.steady_pace[&"thirst"] > 1.5 and home.shade_degrees() < 27.0, "dann wird sie durstiger, im Schatten bleibt es kuehl")
	home.turn_heat(-8.0)
	await _until(40.0, func() -> bool: return not home.brain.is_doing(^"Bask"))
	print("Alltag")
	_fill(home, 60.0)
	_check(home.care.feed(Catalog.find(&"ter_food_eggs")), "Schale fuellen")
	_check(await _until(50.0, func() -> bool: return needs.value(&"hunger") > 85.0), "sie frisst (%.0f)" % needs.value(&"hunger"))
	needs.set_value(&"thirst", 40.0)
	home.care.give_water()
	_check(await _until(50.0, func() -> bool: return needs.value(&"thirst") > 70.0), "sie trinkt (%.0f)" % needs.value(&"thirst"))
	await _until(15.0, func() -> bool: return not home.brain.is_doing(^"Drink"))
	needs.set_value(&"joy", 50.0)
	home.care.watch()
	_check(await _until(40.0, func() -> bool: return home.pet.life.current_act() == &"peek"), "beim Zuschauen kommt sie an die Scheibe und richtet sich auf")
	await _wait(3.0)
	_check(home.pet.spot().y > 0.5 and needs.value(&"joy") > 50.0, "vorn beim Kind, und es freut sie (%s)" % home.pet.spot())
	needs.set_value(&"cleanliness", 10.0)
	home.care.change_bedding(Catalog.find(&"ter_litter_sand"))
	_check(needs.value(&"cleanliness") > 45.0, "frischer Bodengrund macht sauber (%.0f)" % needs.value(&"cleanliness"))
	needs.set_value(&"energy", 40.0)
	home.care.send_to_bed()
	_check(await _until(50.0, func() -> bool: return home.care.is_asleep()) and home.pet.spot().distance_to(home.furnishing.find_role(&"bed").spot) < 0.6, "sie schlaeft in der Hoehle")
	_check(_is_inside(home), "ganz im Terrarium")
	await _close_room(room)


func _test_climbing() -> void:
	print("Klettern")
	var room := await _open_with_snake()
	var home := room.home_of(SNAKE) as Terrarium
	var walker := home.pet.walker as PetSlither
	_fill(home)
	home.needs.set_value(&"joy", 60.0)
	_check(walker.branches().size() == 1, "ein Ast, der an beiden Enden frei ist")
	home.care.climb()
	var branch := home.furnishing.find_role(&"climb")
	_check(await _until(40.0, func() -> bool: return walker.is_perched() and home.pet.life.posture == &"sit"), "sie ist oben")
	_check(home.pet.model.position.y > 0.35 and walker.is_using(branch) and home.needs.value(&"joy") > 63.0, "liegt auf dem Ast (%.2f m) und freut sich" % home.pet.model.position.y)
	var low := INF
	for p in walker.snake.spots().slice(0, 5):
		low = minf(low, p.y)
	_check(low > 0.2, "der vordere Koerper liegt auf dem Holz (%.2f m)" % low)
	home.needs.set_value(&"thirst", 60.0)
	home.care.give_water()
	var jump := 0.0
	var before := home.pet.model.position
	for i in 1500:
		await process_frame
		jump = maxf(jump, home.pet.model.position.distance_to(before))
		before = home.pet.model.position
		if not walker.is_perched() and home.pet.life.is_drinking():
			break
	_check(home.pet.life.is_drinking() and absf(home.pet.model.position.y) < 0.12, "zum Trinken gleitet sie herunter")
	_check(jump < 0.08, "ohne Spruenge (%.0f mm)" % (jump * 1000.0))
	await _until(20.0, func() -> bool: return not home.brain.is_doing(^"Drink"))
	home.care.climb()
	await _until(40.0, func() -> bool: return walker.is_perched() and home.pet.life.posture == &"sit")
	home.furnishing.remove(branch)
	await _wait(0.5)
	_check(not walker.is_perched() and home.pet.model.position.y < 0.05 and home.map.is_free(home.pet.spot()), "wird der Ast weggeraeumt, liegt sie am Boden")
	_check(not home.brain.find(^"Climb").is_possible(), "ohne Ast kein Klettern")
	home.furnishing.place(Catalog.find(&"ter_branch_big"), Vector2(0.0, 1.1))
	_check(walker.branches().size() == 1, "die grosse Wurzel hat Platz")
	home.care.climb()
	_check(await _until(50.0, func() -> bool: return walker.is_perched() and home.pet.life.posture == &"sit") and home.pet.model.position.y > 0.7, "hoch hinaus (%.2f m)" % home.pet.model.position.y)
	print("Fuer sich")
	_fill(home, 75.0)
	var inside := true
	var still := 0.0
	var longest := 0.0
	var doing := {}
	for i in 30 * 240:
		await process_frame
		inside = inside and _is_inside(home)
		if home.brain.current != null:
			doing[String(home.brain.current.name)] = true
		still = still + 1.0 / 30.0 if walker.is_busy() and not home.pet.life.is_moving() and not home.pet.life.is_acting() else 0.0
		longest = maxf(longest, still)
	_check(inside, "vier Minuten fuer sich: Kopf und Koerper bleiben hinter dem Glas")
	_check(longest < 4.0, "sie bleibt nirgends haengen (%.1f s)" % longest)
	_check(doing.size() >= 4, "und macht Verschiedenes: %s" % ", ".join(doing.keys()))
	await _close_room(room)


func _test_two() -> void:
	print("Zwei Schlangen")
	var room := await _open_with_snake()
	room._wanted_look.assign({&"skin": &"red", &"pattern": &"stripes"} as Dictionary[StringName, StringName])
	_check(room.state.shop.buy(Catalog.find(&"pet_snake")) == Shop.Result.OK, "eine zweite einziehen lassen")
	room._wanted_look = {} as Dictionary[StringName, StringName]
	var both := room.homes.filter(func(home: PetHome) -> bool: return home.animal.id == SNAKE)
	_check(both.size() == 2 and both[0].id != both[1].id and both[0].pet_name != both[1].pet_name, "zwei eigene Tiere (%s)" % [both.map(func(home: PetHome) -> String: return home.pet_name)])
	var a: Terrarium = both[0]
	var b: Terrarium = both[1]
	_check(a.profile.look.get(&"skin") != b.profile.look.get(&"skin"), "verschieden gefaerbt")
	var spots := [a.piece_in_room().spot, b.piece_in_room().spot]
	_check(a.piece_in_room() != b.piece_in_room() and absf(spots[0].x - spots[1].x) > 2.6, "jede im eigenen Terrarium, nebeneinander (%s)" % [spots])
	_check(b.furnishing.placed.size() == 7 and a.furnishing.placed.size() == 7, "beide eingerichtet")
	_check(room.state.shop.check(Catalog.find(&"pet_snake")) != Shop.Result.OK or room._hindrance(Catalog.find(&"pet_snake")) != "", "mehr als zwei werden zu viel")
	var log_cave := Catalog.find(&"ter_cave_log")
	_check(room.state.shop.buy(log_cave) == Shop.Result.OK and room.state.shop.buy(log_cave) == Shop.Result.OK and room.state.shop.buy(log_cave) == Shop.Result.ALREADY_OWNED, "Hoehlen gibt es fuer jedes Terrarium einmal")
	a.turn_heat(-20.0)
	_check(a.heat == Terrarium.COOLEST and b.heat > 27.0, "jedes hat seine eigene Lampe")
	b.needs.set_value(&"hunger", 33.0)
	var ids := [a.id, b.id]
	var looks := [a.profile.look.duplicate(), b.profile.look.duplicate()]
	await _close_room(room)
	room = await _open_room()
	a = room.homes.filter(func(home: PetHome) -> bool: return home.id == ids[0])[0]
	b = room.homes.filter(func(home: PetHome) -> bool: return home.id == ids[1])[0]
	_check(a.piece_in_room().spot.distance_to(spots[0]) < 0.01 and b.piece_in_room().spot.distance_to(spots[1]) < 0.01, "nach dem Laden wohnt jede wieder in ihrem")
	_check(a.profile.look == looks[0] and b.profile.look == looks[1] and absf(b.needs.value(&"hunger") - 33.0) < 1.0 and a.heat < 26.0, "Aussehen, Beduerfnisse und Lampen sind nicht vertauscht")
	_fill(a)
	_fill(b)
	var pair := room.friends.relationships.between(a.id, b.id)
	var value := pair.value
	_check(room.friends.bring_together(a.id, b.id) == "", "sie begegnen sich")
	_check(await _until(80.0, func() -> bool: return room.friends.current == null) and pair.value > value and _is_inside(a) and _is_inside(b), "durchs Glas, jede bei sich (%.1f)" % pair.value)
	await _close_room(room)


func _test_neighbours() -> void:
	print("Nachbarn")
	var room := await _open_with_snake([&"pet_cat"])
	var home := room.home_of(SNAKE) as Terrarium
	for other in room.homes:
		_fill(other)
	for other: StringName in [&"arctic_fox", &"cat", &"aussie", &"parrot"]:
		_check(MeetingData.for_pair(SNAKE, other, 0.0).any(func(data: MeetingData) -> bool: return data.suits(SNAKE, other) == 3), "eigene Begegnung mit %s" % other)
	var watch := home.brain.find(^"WatchNeighbour")
	watch._quiet_until = 0.0
	watch._clock = 60.0
	_check(watch.wish() > 0.0, "sie interessiert sich fuer die anderen (%.2f)" % watch.wish())
	home.brain.request(^"WatchNeighbour")
	var clips := {}
	await _until(3.0, func() -> bool: return home.brain.is_doing(^"WatchNeighbour"))
	for i in 1500:
		await process_frame
		if not home.brain.is_doing(^"WatchNeighbour"):
			break
		clips[home.pet.life.current_act()] = true
	_check(clips.has(&"peek"), "reckt sich und schaut nach draussen (%s)" % [clips.keys()])
	for other: StringName in [&"arctic_fox", &"cat"]:
		_fill(home)
		_fill(room.home_of(other))
		var pair := room.friends.relationships.between(home.id, other)
		var value := pair.value
		_check(room.friends.bring_together(home.id, other) == "", "Begegnung mit %s beginnt" % other)
		var parted := true
		for i in 2700:
			await process_frame
			parted = parted and _is_inside(home) and _outside(home, room.home_of(other))
			if room.friends.current == null:
				break
		_check(room.friends.current == null and pair.value > value, "sie werden vertrauter (%.1f)" % pair.value)
		_check(parted, "die Scheibe bleibt dazwischen")
	await _close_room(room)


## Steht das andere Tier ausserhalb des Terrariums?
func _outside(home: Terrarium, other: PetHome) -> bool:
	var piece := home.piece_in_room()
	var at := piece.node.global_transform.affine_inverse() * other.pet.model.global_position
	return absf(at.x) > piece.data.footprint.x / 2.0 or absf(at.z) > piece.data.footprint.y / 2.0 or at.y > 0.9
