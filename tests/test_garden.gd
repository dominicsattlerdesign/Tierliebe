extends SceneTree
## Prueft den Garten: Einrichtung, Weg durch die Tuer, Fuchs und Katze draussen, Futter, Spielzeug, Begegnungen, Speichern.
##   godot --headless --fixed-fps 30 --path . --script res://tests/test_garden.gd [-- 1|2|3|4|5]

const ROOM := "res://game/room/living_room.tscn"

var _failed := 0
var _save := "user://test_g%d.json" % OS.get_process_id()


func _initialize() -> void:
	var parts: Array[Callable] = [_test_ground, _test_ways, _test_life, _test_play, _test_save]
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


func _open_room(cat := true) -> LivingRoom:
	var room: LivingRoom = load(ROOM).instantiate()
	room.get_node("State").save_path = _save
	room.asks_names = false
	root.add_child(room)
	await _wait(0.1)
	room.friends._next_in = 1e6
	if cat and room.home_of(&"cat") == null:
		room.state.inventory.earn(9000)
		room.state.shop.buy(Catalog.find(&"pet_cat"))
	for home in room.homes:
		home.world.hour = func() -> float: return 12.0
		for need in home.needs.list:
			home.needs.set_value(need.id, 80.0)
	await _wait(0.5)
	return room


func _close(room: LivingRoom) -> void:
	room.queue_free()
	await _wait(0.1)


func _place(room: LivingRoom, id: StringName, x: float, z: float, turn := 0.0) -> Furnishing.Placed:
	if not room.state.inventory.owns(id):
		room.state.inventory.add(id)
	return room.outdoors.garden.furnishing.place(Catalog.find(id) as FurnitureData, Vector2(x, z), deg_to_rad(turn))


## Was ein Tier gerade tut, fuer die Fehlersuche.
func _state(room: LivingRoom, home: PetHome) -> String:
	return " (%s: %s %s, draussen %s, will %s, Ansicht %s, Schale %s, danach %s, Muedigkeit %.0f)" % [home.pet_name, home.brain.current.name, home.pet.life.posture, home.is_outside(), home.outing.wants_out, room.outdoors.is_shown, room.hud.tray.visible, room.hud._after_home, home.needs.value(&"energy")]


func _ask(home: PetHome, what: NodePath) -> void:
	var activity := home.brain.find(what)
	if activity.has_method(&"ask"):
		activity.call(&"ask")
	home.brain.request(what)


func _at(home: PetHome) -> Vector2:
	var at := home.pet.model.global_position
	return Vector2(at.x, at.z)


# --- 1: Einrichtung, Boden, Shop -------------------------------------------------------------------------------------

func _test_ground() -> void:
	print("Einrichtung, Boden und Shop")
	var room := await _open_room()
	var garden := room.outdoors.garden
	var stuff := Catalog.all().filter(func(item: ItemData) -> bool: return item.habitat == Garden.HABITAT.id)
	_check(stuff.size() >= 21 and stuff.all(func(item: ItemData) -> bool: return item.icon != null and item.model != null and item.price > 0 and item.description != ""), "%d Sachen fuer den Garten, alle mit Bild, Modell und Preis" % stuff.size())
	var free := true
	for item: ItemData in stuff:
		if item is FurnitureData:
			var spot := garden.furnishing.find_space(item, Vector2.ZERO)
			free = free and not is_nan(spot.x)
	_check(free, "jedes findet auf der Wiese Platz")
	_check(room.state.shop.hindrance.call(Catalog.find(&"garden_bench")) == "", "Gartensachen brauchen kein bestimmtes Tier")
	var buys := room.state.inventory.count(&"garden_roses")
	room.state.shop.buy(Catalog.find(&"garden_roses"))
	room.state.shop.buy(Catalog.find(&"garden_roses"))
	_check(room.state.inventory.count(&"garden_roses") == buys + 2, "Pflanzen gibt es mehrfach")
	_check(garden.furnishing.count(&"garden_bench") == 1 and room.state.inventory.owns(&"garden_ball"), "Bank und Ball sind von Anfang an da")
	_check(not garden.furnishing.fits(Catalog.find(&"garden_bench"), Garden.THERE - Vector2(0, Garden.CENTER.z) - Vector2(0, 0.5), 0.0), "vor der Tuer laesst sich nichts abstellen")
	_check(not garden.furnishing.fits(Catalog.find(&"garden_bench"), GardenLayout.BLOCKS[0][0], 0.0), "im Beet auch nicht")
	_check(not room.furnishing.fits(Catalog.find(&"plant"), Garden.HERE, 0.0), "und auch drinnen bleibt die Tuer frei")
	var top := GardenLayout.HILL + Vector2(Garden.CENTER.x, Garden.CENTER.z)
	_check(absf(Garden.height_at(top) - GardenLayout.HILL_HEIGHT) < 0.001 and Garden.height_at(Vector2(0, -15)) == 0.0, "der Huegel hat eine Hoehe, die Wiese ist flach")
	for home: PetHome in [room.home, room.home_of(&"cat")]:
		var map := home.outing.map
		var reachable := true
		for entry: Array in GardenLayout.FLOWERS + GardenLayout.SHORE.map(func(shore: Array) -> Array: return [shore[0] - (shore[1] as Vector2).normalized() * 0.5]):
			reachable = reachable and map.connects(Garden.THERE / home.outing.zoom, map.nearest_free((entry[0] + Vector2(0, Garden.CENTER.z)) / home.outing.zoom))
		for spot: Vector2 in GardenLayout.SUN + GardenLayout.SHADE:
			reachable = reachable and map.connects(Garden.THERE / home.outing.zoom, map.nearest_free((spot + Vector2(0, Garden.CENTER.z)) / home.outing.zoom))
		_check(reachable, "%s kommt zu Blumen, Teich, Sonne und Schatten" % home.pet_name)
	# Oberflaeche und Einrichten
	room.visit(room.home)
	room.hud._change_place()
	_check(room.outdoors.is_shown and room.hud.habitat().id == &"garden" and room.hud.decorator.furnishing == garden.furnishing, "im Garten gelten Shop und Einrichten fuer den Garten")
	await _wait(3.0)
	_check(garden.visible and not room.shell.visible and not room.furnishing.visible, "gezeichnet wird nur der Garten")
	room.hud._toggle_decorating()
	var before := garden.furnishing.count(&"garden_roses")
	room.hud._pick(Catalog.find(&"garden_roses"))
	_check(garden.furnishing.count(&"garden_roses") == before + 1 and room.hud.decorator.selected != null, "eine Rose laesst sich pflanzen")
	room.hud.decorator.store_selected()
	room.hud._toggle_decorating()
	_check(garden.furnishing.count(&"garden_roses") == before, "und wieder wegraeumen")
	room.hud._change_place()
	await _wait(3.0)
	_check(room.shell.visible and room.furnishing.visible and not garden.visible and room.hud.decorator.furnishing == room.home.furnishing, "zurueck im Haus ist alles wie vorher")
	await _close(room)


# --- 2: Durch die Tuer ------------------------------------------------------------------------------------------------

func _test_ways() -> void:
	print("Durch die Tuer")
	var room := await _open_room()
	for home: PetHome in [room.home, room.home_of(&"cat")]:
		room.visit(home)
		await _wait(0.5)
		for watched: bool in [true, false]:
			for out: bool in [true, false]:
				if watched:
					# Zuschauen, wie es den ganzen Weg laeuft: Die Ansicht bleibt, wo es ist
					home.outing.send(out)
				else:
					room.outdoors.go(out)
				var step := 0.0
				var in_wall := false
				var wide := 0.0
				var before := _at(home)
				var frames := 0
				while frames < 1500 and not (home.is_outside() == out and (out or not home.is_away())):
					await process_frame
					frames += 1
					var at := _at(home)
					if home.outing.is_unseen.call():
						before = at
					step = maxf(step, at.distance_to(before))
					before = at
					if at.y < -5.3 and at.y > -6.3:
						in_wall = in_wall or absf(at.x - Garden.HERE.x) > 0.55
					wide = maxf(wide, absf(home.pet.model.global_basis.get_scale().x - (home as Enclosure).scale_in_room) if home is Enclosure else 0.0)
				_check(home.is_outside() == out and frames < (1500 if watched else 600 if out or home == room.home else 1100), "%s ist %s, nach %.0f s%s" % [home.pet_name, "draussen" if out else "zu Hause", frames / 30.0, "" if watched else " (ohne Zuschauer)"])
				_check(step < 0.16 and not in_wall and wide < 0.01, "  durch die Tuer, ohne Sprung (%.2f m), gleich gross" % step)
				await _wait(1.0)
				_check(room.outdoors.is_shown == out and home.pet.visible, "  die Ansicht ist mitgekommen")
		_check(home.map.keep_inside(home.pet.spot()) == home.pet.spot() and not home.is_away(), "  am Ende steht es richtig in seinem Zuhause")
		_check(await _until(4.0, room.shell.door.is_shut), "  die Tuer ist wieder zu")
	# Zugestellt: Es bleibt da und sagt es
	var cat := room.home_of(&"cat")
	var heard := [""]
	cat.outing.said.connect(func(text: String) -> void: heard[0] = text)
	var piece := (cat as Enclosure).piece_in_room()
	var wall := []
	for x: float in [-0.6, 0.6]:
		wall.append([Garden.HERE + Vector2(x, 0.4), Vector2(1.4, 1.2), 0.0, 1.0])
	room.furnishing.reserved.append_array(wall)
	cat.outing.send(true)
	await _until(30.0, func() -> bool: return heard[0] != "")
	_check(heard[0] != "" and not cat.is_outside() and not cat.outing.wants_out, "ist die Tuer zugestellt, bleibt sie drinnen: %s" % heard[0])
	for block: Array in wall:
		room.furnishing.reserved.erase(block)
	await _until(30.0, func() -> bool: return not cat.is_away())
	_check(not cat.is_away() and piece != null, "und ist wieder in ihrer Ecke")
	await _close(room)


# --- 3: Leben draussen ------------------------------------------------------------------------------------------------

func _test_life() -> void:
	print("Leben im Garten")
	var room := await _open_room()
	var cat := room.home_of(&"cat")
	_place(room, &"garden_climb_tower", 1.0, 4.0)
	_place(room, &"garden_doghouse", -1.0, 1.0)
	room.visit(room.home)
	room.outdoors.go(true)
	cat.outing.send(true)
	_check(await _until(40.0, func() -> bool: return room.home.is_outside() and cat.is_outside()), "beide sind draussen")
	# Von selbst geht hier erst einmal niemand wieder hinein
	var stay := func() -> void:
		for home: PetHome in [room.home, cat]:
			home.brain.find(^"Stroll").process_mode = Node.PROCESS_MODE_DISABLED
			home.brain.find(^"Stroll")._quiet_until = 1e6
	stay.call()
	for home: PetHome in [room.home, cat]:
		for what: String in ["SmellFlowers", "LieInMeadow", "WatchButterflies", "Romp"]:
			var joy := home.needs.value(&"joy") - 20.0
			home.needs.set_value(&"joy", joy)
			home.needs.set_value(&"energy", 80.0)
			for need: StringName in [&"hunger", &"thirst"]:
				home.needs.set_value(need, 90.0)
			_ask(home, NodePath(what))
			var began := await _until(3.0, func() -> bool: return home.brain.is_doing(NodePath(what)))
			var strays := [0]
			var done := await _until(110.0, func() -> bool:
				strays[0] += int(home.outing.map.keep_inside(home.pet.spot()) != home.pet.spot())
				return not home.brain.is_doing(NodePath(what)))
			_check(began and done and home.needs.value(&"joy") > joy and strays[0] == 0, "%s: %s, und es macht Freude%s" % [home.pet_name, what, "" if began and done else " (begonnen %s, fertig %s, jetzt %s)" % [began, done, home.brain.current.name]])
			home.needs.set_value(&"joy", 70.0)
	var fed := func(home: PetHome) -> bool:
		home.needs.set_value(&"hunger", 40.0)
		home.care.feed(Catalog.find(&"food_dry") if home == room.home else Catalog.find(room.home_of(&"cat").animal.habitat.start_items.keys().filter(func(id: StringName) -> bool: return Catalog.find(id).category == ItemData.Category.FOOD)[0]))
		return await _until(60.0, func() -> bool: return home.needs.value(&"hunger") > 45.0)
	# Tief schlafend bleibt es liegen, und die Ansicht bei ihm
	room.visit(room.home)
	room.home.brain.request(^"Sleep")
	await _until(40.0, room.home.care.is_asleep)
	room.home.needs.set_value(&"energy", 30.0)
	room.hud._care_pressed(&"feed")
	_check(room.outdoors.is_shown and room.home.is_outside() and room.hud._after_home == &"", "wer tief schlaeft, wird zum Fressen nicht ins Haus gescheucht")
	room.home.needs.set_value(&"energy", 80.0)
	# Ohne Futterstelle kommt es zum Fressen ins Haus
	room.visit(room.home)
	await _wait(0.2)
	room.hud._care_pressed(&"feed")
	_check(await _until(45.0, func() -> bool: return not room.home.is_outside() and room.hud.tray.visible), "ohne Futterstelle geht es zum Fressen ins Haus%s" % _state(room, room.home))
	room.hud._close_tray()
	_place(room, &"garden_station", -3.0, -1.0)
	room.outdoors.go(true)
	await _until(40.0, room.home.is_outside)
	stay.call()
	for home: PetHome in [room.home, cat]:
		_check(await fed.call(home) and home.is_outside(), "%s frisst an der Futterstelle" % home.pet_name)
		home.needs.set_value(&"thirst", 40.0)
		home.care.give_water()
		_check(await _until(50.0, func() -> bool: return home.needs.value(&"thirst") > 45.0) and home.is_outside(), "%s trinkt am Teich" % home.pet_name)
	_ask(cat, ^"Climb")
	_check(await _until(40.0, cat.pet.walker.is_perched) and _at(cat).distance_to(Vector2(1.0, 4.0 + Garden.CENTER.z)) < 1.2, "Mimi springt auf die Kletterstaemme")
	_check((cat.pet.walker as PetClimber).is_using(room.outdoors.garden.furnishing.placed.filter(func(piece: Furnishing.Placed) -> bool: return piece.data.id == &"garden_climb_tower")[0]), "und das echte Moebel weiss davon")
	for home: PetHome in [room.home, cat]:
		home.needs.set_value(&"energy", 30.0)
	room.home.care.send_to_bed()
	_check(await _until(90.0, func() -> bool: return room.home.care.is_asleep() and room.home.brain.is_doing(^"Sleep")) and _at(room.home).distance_to(Vector2(-1.0, 1.0 + Garden.CENTER.z)) < 1.0, "Flocke schlaeft in der Hundehuette (%s %s %s)" % [room.home.brain.current.name, room.home.pet.life.posture, _at(room.home)])
	# Treffen auf der Wiese
	for home: PetHome in [room.home, cat]:
		for need in home.needs.list:
			home.needs.set_value(need.id, 90.0)
	room.home.care.wake()
	await _until(12.0, func() -> bool: return room.home.pet.life.posture == &"stand")
	room._bring_together(room.home.id, cat.id)
	var meeting := room.friends.current
	_check(meeting != null and meeting.outdoors, "sie verabreden sich draussen%s%s" % [_state(room, room.home), _state(room, cat)])
	if meeting != null:
		var near := [INF]
		_check(await _until(80.0, func() -> bool:
			near[0] = _at(room.home).distance_to(_at(cat))
			return meeting.is_over), "und treffen sich")
		_check(near[0] < 1.9 and near[0] > 0.35, "  nebeneinander, nicht ineinander (%.2f m)" % near[0])
	# Von selbst hinaus und hinein, aber selten
	var stroll := room.home.brain.find(^"Stroll")
	_check(stroll.wish() == 0.0, "gerade erst gerufen, bleibt es dort")
	stroll._quiet_until = 0.0
	_check(stroll.wish() > 0.0, "nach einer Weile will es wieder ins Haus")
	room.home.world.hour = func() -> float: return 23.0
	room.home.outing.is_outside = false
	room.home.outing.wants_out = false
	_check(stroll.wish() == 0.0, "nachts geht niemand hinaus")
	await _close(room)


# --- 4: Spielzeug ----------------------------------------------------------------------------------------------------

func _test_play() -> void:
	print("Spielen im Garten")
	var room := await _open_room()
	var cat := room.home_of(&"cat")
	var ball: ToyData = Catalog.find(&"garden_ball")
	room.visit(room.home)
	room.outdoors.go(true)
	cat.outing.send(true)
	await _until(40.0, func() -> bool: return room.home.is_outside() and cat.is_outside())
	var struck := {}
	room.play.round_done.connect(func(home: PetHome, _toy: ToyData, _caught: bool) -> void: struck[home.animal.id] = true)
	room.hand().hold(ball)
	_check(room.guide.is_holding() and room.guide.toy.ground == room.toys.garden, "der Gartenball rollt ueber die Wiese")
	var inside := 0
	for i in 60 * 30:
		var t := i / 30.0
		if fmod(t, 7.0) < 4.0:
			room.guide._goal = room.toys.garden.nearest_free(Vector2(cos(t * 0.7) * 2.5, -12.0 + sin(t * 0.9) * 2.0), 0.2)
		await process_frame
		for home: PetHome in [room.home, cat]:
			inside += int(home.outing.map.keep_inside(home.pet.spot()) != home.pet.spot())
		if struck.size() == 2:
			break
	_check(struck.size() == 2 and inside == 0, "Fuchs und Katze spielen beide mit %s" % [struck.keys()])
	# Auf den Huegel
	var top := GardenLayout.HILL + Vector2(Garden.CENTER.x, Garden.CENTER.z)
	room.guide._goal = top
	await _until(12.0, func() -> bool: return room.guide.toy.held_by == null and room.guide.toy.spot().distance_to(top) < 0.3)
	_check(room.guide.toy.position.y > GardenLayout.HILL_HEIGHT, "auf dem Huegel liegt er hoeher (%.2f)" % room.guide.toy.position.y)
	room.guide.lay_down()
	room.outdoors.go(false)
	await _wait(3.0)
	var toy := room.toys.find(ball)
	_check(toy != null and not toy.visible and toy.ground == room.toys.garden, "im Haus sieht man ihn nicht, er bleibt aber draussen")
	await _until(30.0, func() -> bool: return not room.home.is_outside())
	_check(not room.play.can_reach(room.home, toy), "und von drinnen kommt niemand heran")
	room.hand().hold(Catalog.find(&"toy_ball"))
	_check(room.guide.toy.ground == room.toys.ground, "der Spielball bleibt im Zimmer")
	room.hand().hold(null)
	await _close(room)


# --- 5: Speichern ----------------------------------------------------------------------------------------------------

func _test_save() -> void:
	print("Speichern")
	var room := await _open_room()
	_place(room, &"garden_doghouse", -2.0, 1.0, 90.0)
	_place(room, &"garden_station", 2.0, 1.0)
	room.toys.bring(Catalog.find(&"garden_ball"), Vector3(1.0, 0.2, -14.0))
	room.outdoors.go(true)
	await _until(20.0, room.home.is_outside)
	room.home.outing.feeding.fill_food(Catalog.find(&"food_dry"))
	var pieces := room.outdoors.garden.furnishing.placed.size()
	var coins := room.state.inventory.coins
	room.state.save_now()
	await _close(room)
	room = await _open_room()
	var garden := room.outdoors.garden
	_check(garden.furnishing.placed.size() == pieces and garden.furnishing.count(&"garden_doghouse") == 1, "alle %d Sachen stehen noch da" % pieces)
	_check(room.state.inventory.coins == coins, "die Muenzen stimmen")
	var toy := room.toys.find(Catalog.find(&"garden_ball"))
	_check(toy != null and toy.ground == room.toys.garden and toy.spot().distance_to(Vector2(1, -14)) < 0.5, "der Ball liegt noch auf der Wiese")
	_check(room.home.outing.feeding.has_food() and not room.home.feeding == room.home.outing.feeding, "in der Futterstelle ist noch Futter")
	_check(room.homes.size() == 2 and not room.home.is_outside(), "beide Tiere sind da, jedes einmal")
	for piece: Furnishing.Placed in garden.furnishing.placed.duplicate():
		garden.furnishing.remove(piece)
	room.state.save_now()
	await _close(room)
	room = await _open_room()
	_check(room.outdoors.garden.furnishing.placed.is_empty(), "ein leer geraeumter Garten bleibt leer")
	await _close(room)
	# Ein Spielstand von frueher kennt noch keinen Garten
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_save))
	saved.erase("garden")
	var file := FileAccess.open(_save, FileAccess.WRITE)
	file.store_string(JSON.stringify(saved))
	file.close()
	room = await _open_room()
	_check(room.outdoors.garden.furnishing.count(&"garden_bench") == 1 and room.homes.size() == 2 and room.state.inventory.coins == coins, "alte Spielstaende bekommen den Garten dazu")
	await _close(room)
