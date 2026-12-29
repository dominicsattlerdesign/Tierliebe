extends SceneTree
## Prueft die weiteren Fischarten: Modelle, Kauf, Namen, Platz im Becken, Zusammenleben, Futter, Speichern und das eigene
## Becken des Kampffischs.
##   godot --headless --fixed-fps 30 --path . --script res://tests/test_tank_mates.gd [-- teil]

const KINDS: Array[StringName] = [&"guppy", &"betta", &"neon", &"platy", &"cory"]

var _failed := 0
var _save := "user://test_m%d.json" % OS.get_process_id()


func _initialize() -> void:
	seed(11)
	var part := OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else ""
	if part in ["", "1"]:
		await _test_models()
		await _test_rules()
		_clean_up()
	if part in ["", "2"]:
		await _test_life()
		_clean_up()
	if part in ["", "3"]:
		await _test_save()
		await _test_betta()
	_clean_up()
	print("ERGEBNIS: %s" % ("OK" if _failed == 0 else "%d Fehler" % _failed))
	quit(mini(_failed, 1))


func _clean_up() -> void:
	for ending: String in ["", ".bak", ".new"]:
		if FileAccess.file_exists(_save + ending):
			DirAccess.remove_absolute(_save + ending)


func _check(ok: bool, what: String) -> void:
	print("  [%s] %s" % ["ok" if ok else "FEHLER", what])
	if not ok:
		_failed += 1


func _open_room() -> LivingRoom:
	var room: LivingRoom = load("res://game/room/living_room.tscn").instantiate()
	room.get_node("State").save_path = _save
	room.asks_names = false
	root.add_child(room)
	await process_frame
	await process_frame
	room.friends._next_in = 1e6
	return room


func _close_room(room: LivingRoom) -> void:
	room.state.save_now()
	room.queue_free()
	await process_frame
	await process_frame


func _buy(room: LivingRoom, id: StringName) -> Shop.Result:
	room.state.inventory.earn(2000)
	return room.state.shop.buy(Catalog.find(id))


func _test_models() -> void:
	print("Fischarten")
	var looks := {}
	for kind in KINDS:
		var item: PetItemData = Catalog.find("pet_%s" % kind)
		var animal := item.animal()
		_check(item.for_sale and item.price > 0 and item.description.length() > 20 and item.icon != null, "%s: Preis %d, Beschreibung, Bild" % [item.title, item.price])
		_check(animal.id == kind and animal.name_ideas.size() >= 6 and animal.habits != null, "  Namensideen und eigenes Verhalten")
		var fish: Node3D = animal.scene.instantiate()
		root.add_child(fish)
		await process_frame
		var life: IdleLife = fish.get_node(animal.life_path)
		var goldfish: Node3D = load("res://animals/goldfish/goldfish.tscn").instantiate()
		var needed: PackedStringArray = goldfish.get_node(^"Model/AnimationPlayer").get_animation_list()
		var missing := Array(needed).filter(func(clip: String) -> bool: return not life.player.has_animation(clip))
		goldfish.free()
		_check(missing.is_empty(), "  alle Animationen des Goldfischs %s" % [missing])
		var walk := life.player.get_animation(&"walk").length
		var joy := life.player.get_animation(&"joy").length
		_check(not looks.values().has([walk, joy]), "  schwimmt und freut sich auf seine Art (%.2f s, %.1f s)" % [walk, joy])
		looks[kind] = [walk, joy]
		var skeleton: Skeleton3D = fish.get_node(animal.skeleton_path)
		_check(animal.touch_zones.keys().all(func(bone: StringName) -> bool: return skeleton.find_bone(bone) >= 0), "  laesst sich ueberall streicheln")
		var tris := 0
		for mesh: MeshInstance3D in fish.find_children("*", "MeshInstance3D", true, false):
			for i in mesh.mesh.get_surface_count():
				tris += mesh.mesh.surface_get_array_index_len(i) / 3
		_check(tris < 24000, "  %d Dreiecke" % tris)
		fish.free()


func _test_rules() -> void:
	print("Kaufen und Platz")
	var room := await _open_room()
	_check(_buy(room, &"pet_guppy") == Shop.Result.NOT_NOW, "ohne Aquarium kein Guppy")
	_check("Goldfisch" in room.state.shop.hindrance.call(Catalog.find(&"pet_guppy")), "das Spiel sagt, was fehlt")
	_buy(room, &"pet_goldfish")
	var tank := room.home_of(&"goldfish") as Aquarium
	_check(tank.inmates().size() == 1 and tank.space_used() == 3, "der Goldfisch wohnt allein")
	_check(_buy(room, &"pet_guppy") == Shop.Result.OK and room.homes.size() == 3, "jetzt zieht der Guppy ein")
	var guppy := room.current as TankMate
	_check(guppy != null and guppy.host() == tank and tank.inmates().size() == 2, "er lebt im selben Becken und wird gleich besucht")
	_check(_buy(room, &"pet_guppy") == Shop.Result.OK, "ein zweiter Guppy darf dazu")
	var second := room.current
	_check(second.id == &"guppy_2" and second.pet_name != guppy.pet_name and second.pet_name != "", "mit eigener ID und eigenem Namen (%s, %s)" % [guppy.pet_name, second.pet_name])
	var coins := room.state.inventory.coins
	_check(_buy(room, &"pet_neon") == Shop.Result.NOT_NOW and room.state.inventory.coins == coins + 2000, "dann ist das kleine Aquarium voll, nichts wird bezahlt")
	_check("voll" in room.state.shop.hindrance.call(Catalog.find(&"pet_neon")), "das Spiel sagt es")
	_check(_buy(room, &"tank_large") == Shop.Result.OK and tank.tank.id == &"tank_large", "ein groesseres Becken")
	_check((guppy.map as WaterMap).size == (tank.map as WaterMap).size, "die Mitbewohner kennen es auch")
	for i in 3:
		_check(_buy(room, &"pet_neon") == Shop.Result.OK, "Neonfisch %d" % (i + 1))
	_check(is_equal_approx(room.current.needs.steady_pace.get(&"joy", 1.0), 0.6), "zu dritt fuehlt sich der Schwarm wohl")
	_check(_buy(room, &"tank_medium") == Shop.Result.NOT_NOW, "ein zu kleines Becken wird nicht verkauft")
	room.state.inventory.equip(Catalog.find(&"tank_small"))
	_check(tank.tank.id == &"tank_large" and room.state.inventory.is_equipped(Catalog.find(&"tank_large")), "und das alte kleine laesst sich nicht mehr aufstellen")
	_check(tank.objection(Catalog.find(&"pet_betta").animal()) != "", "ein Kampffisch kaeme hier nie hinein")
	print("Oberflaeche")
	_check(room.hud._pets_row.get_child_count() == 3 and room.hud._mates_row.get_child_count() == 6, "zwei Zuhause, Zurueck, und darunter sechs Fische")
	var before := room.current
	room.state.book.rename(guppy.profile, "Zappel")
	room.hud.panel.open(false, ItemData.Category.PET, ItemPanel.PETS)
	_check(room.hud.panel._grid.get_child_count() == 7, "in Meine Sachen hat jedes Tier seine Karte (%d)" % room.hud.panel._grid.get_child_count())
	room.hud.panel.visit_wanted.emit(guppy.profile)
	_check(room.current == guppy and before != guppy and room.hud.home.pet_name == "Zappel", "Besuchen fuehrt genau zu diesem Fisch")
	room.hud._open_friends()
	_check(room.hud.friends._chooser.get_child_count() == 7 and room.hud.friends._cards.get_child_count() == 6, "das Freunde-Fenster zeigt alle")
	room.hud.friends.close()
	# Ein Tipp auf einen anderen Fisch
	guppy.pet.place(Vector2(-1.5, 0.0), 0.0)
	tank.pet.place(Vector2(1.5, 0.0), 0.0)
	await process_frame
	var at := tank.pet.model.position
	guppy.tapped(at + Vector3(0, 0, 6), Vector3(0, 0, -1))
	_check(room.current == tank, "antippen wechselt zu dem anderen Fisch")
	print("Gemeinsames Wasser")
	tank.needs.set_value(&"water", 30.0)
	_check(is_equal_approx(guppy.needs.value(&"water"), 30.0) and is_equal_approx(second.needs.value(&"water"), 30.0), "truebes Wasser spueren alle")
	room.visit(guppy)
	room.care.freshen_water() if false else guppy.care.freshen_water()
	_check(tank.needs.value(&"water") > 70.0 and second.needs.value(&"water") > 70.0, "frisches Wasser auch")
	guppy.care.next_light()
	guppy.care.change_bedding(Catalog.find(&"gravel_white"))
	guppy.needs.set_value(&"hunger", 10.0)
	_check(tank.needs.value(&"hunger") > 20.0, "Hunger hat jeder fuer sich")
	await _close_room(room)


func _test_life() -> void:
	print("Leben im Becken")
	var room := await _open_room()
	_buy(room, &"pet_goldfish")
	_buy(room, &"tank_premium")
	for kind: StringName in [&"pet_guppy", &"pet_platy", &"pet_cory", &"pet_neon", &"pet_neon", &"pet_neon"]:
		_buy(room, kind)
	var tank := room.home_of(&"goldfish") as Aquarium
	_check(tank.inmates().size() == 7, "sieben Fische")
	var done := {}
	for fish in tank.inmates():
		fish.brain.activity_changed.connect(func(what: PetActivity) -> void:
			if not done.has(fish.animal.id):
				done[fish.animal.id] = {}
			done[fish.animal.id][String(what.name)] = true)
		for need: StringName in [&"energy", &"joy", &"hunger"]:
			fish.needs.set_value(need, 95.0)
	var half := tank.size / 2.0
	var worst := 0.0
	var close_calls := 0
	var frames := 0
	var heights := {}
	var spreads: Array[float] = []
	for i in 3600:
		await process_frame
		if i % 5 != 0:
			continue
		frames += 1
		var schools: Array[Vector3] = []
		for fish in tank.inmates():
			var body := fish.pet.model
			for bone: String in ["head", "fin_03", "dorsal", "pelvic_02_L"]:
				var at := tank.to_local(fish.pet.skeleton.global_transform * fish.pet.skeleton.get_bone_global_pose(fish.pet.skeleton.find_bone(bone)).origin)
				worst = maxf(worst, maxf(maxf(absf(at.x) - half.x, absf(at.z) - half.y), maxf(-at.y, at.y - tank.water.depth)))
			heights[fish.animal.id] = heights.get(fish.animal.id, 0.0) + body.position.y / tank.water.depth
			if fish.animal.id == &"neon":
				schools.append(body.position)
			for other in tank.inmates():
				if other != fish and body.position.distance_to(other.pet.model.position) < (fish.animal.walk_radius + other.animal.walk_radius) * 0.35:
					close_calls += 1
		spreads.append((schools[0].distance_to(schools[1]) + schools[0].distance_to(schools[2])) / 2.0)
	_check(worst < 0.03, "keiner ragt durch Glas, Boden oder Oberflaeche (%.2f)" % worst)
	_check(close_calls < frames * 0.15, "sie schwimmen nicht ineinander (%d von %d Bildern)" % [close_calls, frames])
	_check(heights[&"cory"] / frames < 0.2, "der Panzerwels lebt am Boden (%.2f)" % (heights[&"cory"] / frames))
	# Manchmal versteckt er sich laenger unten in der Deko; das senkt den Schnitt
	_check(heights[&"guppy"] / frames > heights[&"cory"] / frames + 0.12, "der Guppy weit darueber (%.2f)" % (heights[&"guppy"] / frames))
	spreads.sort()
	_check(spreads[frames / 2] < 2.0, "die Neonfische bleiben meist beisammen (%.2f)" % spreads[frames / 2])
	for wanted: Array in [[&"guppy", ["Dart", "Dance", "Greet", "Nibble"]], [&"neon", ["School"]], [&"platy", ["Nibble", "Greet"]], [&"cory", ["Forage"]]]:
		_check(wanted[1].any(func(what: String) -> bool: return done[wanted[0]].has(what)), "%s tut, was nur er tut (%s)" % [wanted[0], ", ".join(done[wanted[0]].keys())])
	print("Fuettern")
	for fish in tank.inmates():
		fish.needs.set_value(&"hunger", 30.0)
	room.visit(tank)
	tank.care.feed(Catalog.find(&"fish_food_simple"))
	_check(tank.feeding_place().bits.size() == tank.feeding_place().portion() and tank.feeding_place().portion() == 24, "mehr Fische, mehr Futter (%d)" % tank.feeding_place().bits.size())
	for i in 3000:
		await process_frame
		if not tank.feeding.has_food():
			break
	_check(not tank.feeding.has_food(), "alles ist aufgefressen")
	var fed := tank.inmates().filter(func(fish: PetHome) -> bool: return fish.needs.value(&"hunger") > 30.0)
	_check(fed.size() >= 6, "fast alle haben etwas abbekommen (%d von 7)" % fed.size())
	print("Begegnung im Becken")
	var cory := room.home_of(&"cory")
	var platy := room.home_of(&"platy")
	for fish: PetHome in [cory, platy]:
		fish.needs.set_value(&"energy", 95.0)
		fish.needs.set_value(&"hunger", 95.0)
	room._bring_together(cory.id, platy.id)
	_check(room.current in [cory, platy], "die Kamera geht ins Aquarium")
	var good := [false, false]
	room.friends.finished.connect(func(_meeting: Meeting, went_well: bool) -> void: good.assign([true, went_well]))
	for i in 2400:
		await process_frame
		if good[0]:
			break
	_check(good[1] and room.friends.relationships.between(cory.id, platy.id).value > 0.0, "sie freunden sich an")
	room.friends.bring_together(&"arctic_fox", platy.id)
	good.assign([false, false])
	for i in 2400:
		await process_frame
		if good[0]:
			break
	_check(good[1], "auch der Fuchs lernt den Platy kennen")
	_check(absf(room.pet.model.position.x) < 7.2 and absf(room.pet.model.position.z) < 5.2 and room.home.map.is_free(room.pet.spot()), "und bleibt dabei vor dem Aquarium")
	await _close_room(room)


func _test_save() -> void:
	print("Speichern")
	var room := await _open_room()
	_buy(room, &"pet_goldfish")
	_buy(room, &"tank_large")
	for kind: StringName in [&"pet_platy", &"pet_neon", &"pet_neon"]:
		_buy(room, kind)
	var last := room.current
	room.state.book.rename(last.profile, "Funkelchen")
	last.needs.set_value(&"hunger", 61.0)
	last.bond.points = 33.0
	var names := room.homes.map(func(home: PetHome) -> String: return "%s=%s" % [home.id, home.pet_name])
	var tank := room.home_of(&"goldfish") as Aquarium
	tank.needs.set_value(&"water", 52.0)
	await _close_room(room)
	room = await _open_room()
	var after := room.homes.map(func(home: PetHome) -> String: return "%s=%s" % [home.id, home.pet_name])
	names.sort()
	after.sort()
	_check(names == after, "alle Tiere sind wieder da, mit ihren Namen (%s)" % ", ".join(after))
	var again: PetHome = room.homes.filter(func(home: PetHome) -> bool: return home.id == &"neon_2")[0]
	_check(again.pet_name == "Funkelchen" and absf(again.needs.value(&"hunger") - 61.0) < 0.5 and is_equal_approx(again.bond.points, 33.0), "mit Hunger und Freundschaft")
	_check(absf(again.needs.value(&"water") - 52.0) < 0.5 and absf(room.home_of(&"goldfish").needs.value(&"water") - 52.0) < 0.5, "das Wasser ist, wie es war")
	_check(room.home_of(&"goldfish").inmates().size() == 4, "alle im selben Becken")
	await _close_room(room)


func _test_betta() -> void:
	print("Kampffisch")
	for ending: String in ["", ".bak", ".new"]:
		if FileAccess.file_exists(_save + ending):
			DirAccess.remove_absolute(_save + ending)
	var room := await _open_room()
	_check(_buy(room, &"pet_betta") == Shop.Result.OK, "er braucht keinen Goldfisch")
	var betta := room.home_of(&"betta") as Aquarium
	_check(betta != null and betta.tank.id == &"tank_betta" and betta.stands_in == room.furnishing, "und bringt sein eigenes Aquarium mit")
	_check(betta.furnishing.placed.size() == 4, "eingerichtet (%d Stuecke)" % betta.furnishing.placed.size())
	for piece in betta.furnishing.placed:
		_check(betta.furnishing.fits(piece.data, piece.spot, piece.yaw, piece), "  %s steht frei" % piece.data.title)
	_check(_buy(room, &"pet_betta") == Shop.Result.ALREADY_OWNED, "nur einer")
	_check(_buy(room, &"pet_neon") == Shop.Result.NOT_NOW and betta.objection(Catalog.find(&"pet_neon").animal()) != "", "zu ihm zieht niemand")
	_check(_buy(room, &"tank_large") == Shop.Result.NOT_NOW, "ohne Goldfisch auch kein grosses Aquarium")
	_check(_buy(room, &"pet_goldfish") == Shop.Result.OK, "der Goldfisch bekommt ein zweites Aquarium")
	var tank := room.home_of(&"goldfish") as Aquarium
	_check(tank.piece_in_room() != betta.piece_in_room() and tank.furnishing.placed.size() == 4, "getrennte Becken, beide eingerichtet")
	_check(_buy(room, &"tank_large") == Shop.Result.OK and tank.tank.id == &"tank_large" and betta.tank.id == &"tank_betta", "ein groesseres bekommt nur der Goldfisch")
	_buy(room, &"gravel_dark")
	_check(room.decorator().in_storage(Catalog.find(&"plant_large")) == 0, "keine Pflanze doppelt gezaehlt")
	_buy(room, &"plant_large")
	_check(room.decorator().in_storage(Catalog.find(&"plant_large")) == 1, "eine neue liegt bereit")
	var seen := {}
	betta.brain.activity_changed.connect(func(what: PetActivity) -> void: seen[String(what.name)] = true)
	betta.needs.set_value(&"energy", 95.0)
	betta.needs.set_value(&"joy", 95.0)
	var worst := -INF
	for i in 2400:
		await process_frame
		var at := betta.pet.model.position
		worst = maxf(worst, maxf(absf(at.x) - betta.size.x / 2.0, absf(at.z) - betta.size.y / 2.0))
	_check(seen.has("Flare") or seen.has("Nest"), "er zeigt seine Flossen oder baut am Schaumnest (%s)" % ", ".join(seen.keys()))
	_check(worst < 0.0, "und bleibt in seinem Becken")
	betta.needs.set_value(&"hunger", 30.0)
	room.visit(betta)
	betta.care.feed(Catalog.find(&"fish_food_simple"))
	for i in 2400:
		await process_frame
		if not betta.feeding.has_food():
			break
	_check(betta.needs.value(&"hunger") > 45.0 and not tank.feeding.has_food(), "sein Futter faellt nur in sein Becken (%.0f)" % betta.needs.value(&"hunger"))
	await _close_room(room)
	room = await _open_room()
	_check(room.home_of(&"betta") != null and room.home_of(&"goldfish") != null and room.homes.size() == 3, "nach dem Laden sind beide Aquarien wieder da")
	await _close_room(room)
