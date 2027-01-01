extends SceneTree
## Prueft das Zusammenspiel: alle Tiere zugleich, so viele wie erlaubt, dazu Shop und Spielstand.
##   godot --headless --fixed-fps 30 --path . --script res://tests/test_everything.gd [-- 1|2|3|4|5]

const ROOM := "res://game/room/living_room.tscn"
const OLD_SAVE := "res://tests/data/spielstand_v1.json"
const MOST := 40

var _failed := 0
var _save := "user://test_all%d.json" % OS.get_process_id()


func _initialize() -> void:
	var parts: Array[Callable] = [_test_moving_in, _test_day.bind(11), _test_day.bind(12), _test_shop, _test_saves]
	var wanted := OS.get_cmdline_user_args()
	for i in parts.size():
		if wanted.is_empty() or str(i + 1) in wanted:
			await parts[i].call()
	_forget()
	print("ERGEBNIS: %s" % ("OK" if _failed == 0 else "%d Fehler" % _failed))
	quit(mini(_failed, 1))


func _check(ok: bool, what: String) -> void:
	print("  [%s] %s" % ["ok" if ok else "FEHLER", what])
	_failed += int(not ok)


func _forget() -> void:
	for ending: String in ["", ".bak", ".new"]:
		if FileAccess.file_exists(_save + ending):
			DirAccess.remove_absolute(_save + ending)


func _open_room() -> LivingRoom:
	var room: LivingRoom = load(ROOM).instantiate()
	room.get_node("State").save_path = _save
	room.asks_names = false
	root.add_child(room)
	for i in 3:
		await process_frame
	return room


func _close_room(room: LivingRoom) -> void:
	room.state.save_now()
	room.queue_free()
	await process_frame
	await process_frame


## Kauft von jedem Tier so viele, wie der Shop erlaubt (Fische hoechstens drei je Art).
func _buy_all(room: LivingRoom) -> void:
	room.state.inventory.earn(90000)
	# Der Goldfisch bringt das Becken der anderen mit
	var pets := Catalog.all().filter(func(item: ItemData) -> bool: return item is PetItemData and item.for_sale)
	pets.sort_custom(func(a: PetItemData, b: PetItemData) -> bool: return a.animal().joins == &"" and b.animal().joins != &"")
	for i in 3:
		for item: PetItemData in pets:
			if room._hindrance(item) != "" or room.state.shop.buy(item) != Shop.Result.OK:
				continue
			await process_frame
			if item.id == &"pet_goldfish" and i == 0:
				# Erst im grossen Becken haben alle Fische Platz
				room.state.shop.buy(Catalog.find(&"tank_large"))
				await process_frame


## Auch mit so vielen Tieren laeuft auf dem Bildschirm nichts ineinander, und kein Gehege verdeckt ein anderes.
func _test_screen(room: LivingRoom) -> void:
	var hud := room.hud
	var covered := []
	var hides := false
	for home in room.homes:
		if home is Enclosure and home.host() == home and not (home as Enclosure).is_away() and not home.is_outside():
			room.visit(home)
			for i in 90:
				await process_frame
			var in_front := room.see_through._covering()
			hides = hides or not in_front.is_empty()
			if (home as Enclosure).steps_aside or in_front.any(func(piece: Furnishing.Placed) -> bool: return not room.see_through.is_faded(piece)):
				covered.append(home.id)
	_check(covered.is_empty() and hides, "kein Gehege verdeckt das besuchte %s" % [covered])
	room.visit(room.home_of(&"goldfish"))
	for i in 3:
		await process_frame
	hud.say("Das ist ein etwas laengerer Satz, damit man sieht, wohin die Sprechblase geht, wenn viele Tiere da sind.", 60.0)
	for i in 3:
		await process_frame
	var side := (hud._buttons[&"bag"] as Control).get_global_rect()
	var hint := hud._hint_box.get_global_rect()
	var row := hud._pets_row.get_global_rect()
	_check(row.end.x <= side.position.x and hint.end.x <= side.position.x and hint.position.x >= 0.0 and not hint.intersects(row), "Tierleiste, Hinweis und Knoepfe kommen sich nicht in die Quere (%s, %s, %s)" % [row, hint, side])
	hud._toggle_decorating()
	hud._toggle_decorating()
	_check(not hud._hint_box.visible, "nach dem Einrichten ist der Hinweis weg")
	var wide := []
	for selling: bool in [true, false]:
		hud._open_panel(selling)
		for i in 3:
			await process_frame
		wide.append(hud.panel._panel.size)
		hud.panel.close()
	_check(wide[0] == wide[1] and wide[0].x <= root.get_visible_rect().size.x and wide[0].y <= root.get_visible_rect().size.y, "Shop und Meine Sachen sind gleich gross und passen auf den Schirm %s" % [wide])
	room.visit(room.home)
	for i in 60:
		await process_frame
	_check(room.homes.all(func(home: PetHome) -> bool: return not home is Enclosure or not (home as Enclosure).steps_aside and (home.visible or home.outing != null)), "und danach ist jedes Gehege wieder ganz da")


## Was von einem Tier gespeichert bleiben muss.
func _print_of(room: LivingRoom) -> Dictionary:
	var out := {}
	for home in room.homes:
		out[home.id] = [home.animal.id, home.pet_name, home.profile.look.duplicate(), home.bond.points, home.furnishing.placed.size()]
	return out


func _test_moving_in() -> void:
	print("Alle ziehen ein")
	_forget()
	var room := await _open_room()
	await _buy_all(room)
	var kinds := {}
	for home in room.homes:
		kinds[home.animal.id] = kinds.get(home.animal.id, 0) + 1
	print("    %s" % kinds)
	_check(kinds.size() == 14, "jede Tierart ist da (%d Tiere, %d Arten)" % [room.homes.size(), kinds.size()])
	_check(kinds.get(&"aussie") == 3 and kinds.get(&"pony") == 3 and kinds.get(&"snake") >= 3 and [&"hamster", &"guinea_pig", &"parrot"].all(func(id: StringName) -> bool: return kinds.get(id) == 2), "drei Hunde, drei Ponys, mehrere Schlangen, zwei je Kaefig")
	var ids := {}
	var names := {}
	for home in room.homes:
		ids[home.id] = true
		names[home.pet_name] = true
	_check(ids.size() == room.homes.size() and names.size() == room.homes.size(), "keins doppelt, jedes mit eigenem Namen")
	var placed := room.furnishing.placed
	_check(placed.all(func(p: Furnishing.Placed) -> bool: return room.furnishing.fits(p.data, p.spot, p.yaw, p)), "im Zimmer steht nichts ineinander (%d Moebel)" % placed.size())
	_check(placed.filter(func(p: Furnishing.Placed) -> bool: return p.data.role in [&"cage", &"tank", &"aviary"]).size() >= 6, "sechs Gehege, Becken und Volieren und mehr")
	var garden := room.outdoors.garden.furnishing
	_check(garden.placed.all(func(p: Furnishing.Placed) -> bool: return garden.fits(p.data, p.spot, p.yaw, p)), "im Garten auch nicht (%d)" % garden.placed.size())
	var fox := room.home
	var reached := 0
	for at: Vector2 in [Vector2(-6.4, -4.2), Vector2(6.4, 4.8), Vector2(0.0, 0.0), Vector2(-4.0, 4.6)]:
		var goal := fox.map.nearest_free(at)
		var path := fox.map.find_path(fox.map.nearest_free(Vector2(3.0, -2.2)), goal)
		reached += int(path.size() > 1 or fox.map.is_free((fox.map.nearest_free(Vector2(3.0, -2.2)) + goal) / 2.0))
	_check(reached >= 3, "der Fuchs kommt noch ueberall hin (%d von 4)" % reached)
	await _test_screen(room)
	room.outdoors.go(true)
	for i in 120:
		await process_frame
	_check(room.outdoors._drawn and not room.shell.visible and not room.furnishing.is_visible_in_tree() and room.homes.all(func(home: PetHome) -> bool: return not home is Aquarium or not home.visible), "im Garten ist vom Zimmer nichts mehr zu sehen")
	var unseen := room.homes.filter(func(home: PetHome) -> bool: return not home.pet.is_in_view())
	_check(unseen.size() >= 6 and unseen.all(func(home: PetHome) -> bool: return home.pet.skeleton.get_children().all(func(layer: Node) -> bool: return not layer is SkeletonModifier3D or not layer.active)), "wen man nicht sieht, der kostet weniger (%d Tiere)" % unseen.size())
	room.outdoors.go(false)
	for i in 120:
		await process_frame
	_check(room.furnishing.is_visible_in_tree() and room.shell.visible, "und zurueck im Zimmer ist alles wieder da")
	for home in room.homes:
		home.bond.points = 5.0 + home.get_index()
	var before := _print_of(room)
	var coins := room.state.inventory.coins
	var spots := placed.map(func(p: Furnishing.Placed) -> Array: return [p.data.id, p.owner, p.spot.snappedf(0.01)])
	await _close_room(room)
	_check(FileAccess.get_file_as_bytes(_save).size() < 200000, "Spielstand %d KB" % (FileAccess.get_file_as_bytes(_save).size() / 1024))
	for i in 2:
		var began := Time.get_ticks_msec()
		room = await _open_room()
		var after := _print_of(room)
		var changed := before.keys().filter(func(id: StringName) -> bool: return str(after.get(id)) != str(before[id]))
		_check(after.size() == before.size() and changed.is_empty(), "%d. Laden: alle wieder da, unveraendert (%.1f s) %s" % [i + 1, (Time.get_ticks_msec() - began) / 1000.0, changed.map(func(id: StringName) -> Array: return [before[id], after.get(id)])])
		_check(room.furnishing.placed.map(func(p: Furnishing.Placed) -> Array: return [p.data.id, p.owner, p.spot.snappedf(0.01)]) == spots and room.state.inventory.coins == coins, "Zimmer und Muenzen unveraendert")
		await _close_room(room)


## Ist das Tier dort, wo es sein darf? Leer = ja, sonst wo es ist.
func _astray(room: LivingRoom, home: PetHome) -> String:
	var at := home.pet.model.global_position
	if not at.is_finite():
		return "nirgends"
	var housing := home.host() as Enclosure
	if housing != null and not housing.is_away():
		var here := housing.to_local(at)
		var size := housing.size
		return "" if absf(here.x) <= size.x / 2.0 and absf(here.z) <= size.y / 2.0 else "ausserhalb des Geheges %s" % here
	var flat := Vector2(at.x, at.z)
	var middle := Vector2(Garden.CENTER.x, Garden.CENTER.z)
	var paddock := Rect2(GardenLayout.PADDOCK.position + middle, GardenLayout.PADDOCK.size)
	if home.outing != null and home.outing.is_fenced and not home.outing.is_led:
		return "" if paddock.has_point(flat) else "nicht auf der Weide %s" % flat
	if Rect2(-room.furnishing.room_size / 2.0, room.furnishing.room_size).has_point(flat):
		if home.animal.flies or home.animal.climbs:
			return ""
		for piece in room.furnishing.placed:
			if piece.data.role in [&"cage", &"tank"] and RoomMap._distance_to_box(flat, piece.spot, piece.data.footprint - Vector2.ONE * 0.3, piece.yaw) <= 0.0:
				return "in %s" % piece.data.id
		return ""
	if Rect2(middle - GardenLayout.SIZE / 2.0, GardenLayout.SIZE).has_point(flat):
		return ""
	return "" if flat.y > -6.6 and flat.y < -5.0 and absf(flat.x - 2.75) < 0.8 else "in der Wand %s" % flat


func _test_day(number: int) -> void:
	print("Ein Tag mit allen (%d)" % number)
	seed(number)
	_forget()
	var room := await _open_room()
	await _buy_all(room)
	for home in room.homes:
		home.world.hour = func() -> float: return 11.0
		for need in home.needs.list:
			home.needs.set_value(need.id, randf_range(45.0, 95.0))
	room.outdoors.garden.furnishing.changed.emit()
	var astray := {}
	var jumps := {}
	var still := {}
	var stuck := {}
	var did := {}
	var before := {}
	var meetings := 0
	var in_meeting := false
	var frames := 0
	var began := Time.get_ticks_msec()
	while frames < 30 * 180 and Time.get_ticks_msec() - began < 200000:
		await process_frame
		frames += 1
		if frames % 900 == 0:
			# Man schaut mal hierhin, mal dorthin
			room.visit(room.homes.pick_random())
		if frames % 1500 == 0:
			room.outdoors.go(frames % 3000 == 1500)
		if (room.friends.current != null) != in_meeting:
			in_meeting = not in_meeting
			meetings += int(in_meeting)
		for home in room.homes:
			var away := _astray(room, home)
			if away != "":
				astray[home.id] = away
			var at := home.pet.model.global_position
			# Wohin man gerade nicht schaut, geht der Weg zur Tuer schneller
			if home.pet.visible and before.has(home.id) and at.distance_to(before[home.id][0]) > 0.35 and before[home.id][1] == home.is_enclosure():
				jumps[home.id] = "%.1f m bei %.1f s: %s -> %s, %s" % [at.distance_to(before[home.id][0]), frames / 30.0, before[home.id][0], at, home.brain.current.name]
			var wanders: bool = home.pet.walker.is_busy() and home.brain.current != null
			still[home.id] = still.get(home.id, 0.0) + 1.0 / 30.0 if wanders and before.has(home.id) and at.distance_to(before[home.id][0]) < 0.0005 and not home.pet.life.is_acting() else 0.0
			if still[home.id] > 12.0:
				stuck[home.id] = "%s %s" % [home.brain.current.name, at.snappedf(0.1)]
			before[home.id] = [at, home.is_enclosure()]
			if home.brain.current != null:
				if not did.has(home.id):
					did[home.id] = {}
				did[home.id][home.brain.current.name] = true
	print("    %.0f s Spielzeit in %.0f s, %.1f ms je Bild, %d Begegnungen" % [frames / 30.0, (Time.get_ticks_msec() - began) / 1000.0, float(Time.get_ticks_msec() - began) / frames, meetings])
	_check(astray.is_empty(), "alle bleiben, wo sie hingehoeren %s" % astray)
	_check(jumps.is_empty(), "niemand springt durch den Raum %s" % jumps)
	_check(stuck.is_empty(), "niemand bleibt haengen %s" % stuck)
	# Wer im Schwarm mitschwimmt, tut oft minutenlang nichts anderes
	var idle := did.keys().filter(func(id: StringName) -> bool: return did[id].size() < 2 and not did[id].has(&"School"))
	_check(idle.is_empty(), "jeder beschaeftigt sich %s" % [idle])
	_check(meetings >= 1, "Freunde begegnen sich (%d Mal)" % meetings)
	await _close_room(room)


func _test_shop() -> void:
	print("Alles aus dem Shop")
	_forget()
	var room := await _open_room()
	await _buy_all(room)
	var bad := []
	var bought := 0
	for item in Catalog.all():
		if item.title == "" or item.icon == null or item.description == "" and item.for_sale:
			bad.append("%s ohne Angaben" % item.id)
		if not item.for_sale or item is PetItemData:
			continue
		# Neue Einstreu macht gleich sauber, dafuer gibt es Muenzen
		var many := item.is_consumable() or item is BeddingData
		var before := room.state.inventory.count(item.id)
		var coins := room.state.inventory.coins
		var why := room._hindrance(item)
		var result := room.state.shop.buy(item)
		if result == Shop.Result.OK:
			bought += 1
			if room.state.inventory.count(item.id) <= before or room.state.inventory.coins != coins - room.state.shop.price_of(item) and not (many or item is HousingData):
				bad.append("%s: Anzahl oder Preis" % item.id)
		elif before == 0 and why == "":
			bad.append("%s nicht zu haben (%d)" % [item.id, result])
	_check(bad.is_empty(), "%d Dinge gekauft, jedes stimmt %s" % [bought, bad])
	_check(room.state.inventory.coins > 0, "Muenzen bleiben im Plus (%d)" % room.state.inventory.coins)
	var owned := Catalog.all().filter(func(item: ItemData) -> bool: return room.state.inventory.owns(item.id)).size()
	await _close_room(room)
	room = await _open_room()
	_check(Catalog.all().filter(func(item: ItemData) -> bool: return room.state.inventory.owns(item.id)).size() == owned, "nach dem Laden gehoert einem noch alles (%d)" % owned)
	for selling: bool in [true, false]:
		for habitat in room.hud.panel.habitats:
			for category in habitat.categories:
				room.hud.panel.open(selling, category, habitat.id)
		await process_frame
	_check(room.hud.panel.visible, "jede Seite im Shop und in den Sachen laesst sich oeffnen")
	await _close_room(room)


func _test_saves() -> void:
	print("Alte und beschaedigte Spielstaende")
	_forget()
	var old := FileAccess.get_file_as_string(OLD_SAVE)
	var file := FileAccess.open(_save, FileAccess.WRITE)
	file.store_string(old)
	file.close()
	var room := await _open_room()
	var first := _print_of(room)
	_check(first.size() >= 2, "der alte Spielstand bringt seine %d Tiere mit" % first.size())
	await _buy_all(room)
	for id: StringName in first:
		var now := _print_of(room)
		_check(now.has(id) and now[id][1] == first[id][1], "%s ist nach dem Einzug der Neuen noch %s" % [id, first[id][1]])
	var all := _print_of(room)
	await _close_room(room)
	# Mitten im Schreiben unterbrochen: Die Sicherung springt ein
	room = await _open_room()
	await _close_room(room)
	var text := FileAccess.get_file_as_string(_save)
	file = FileAccess.open(_save, FileAccess.WRITE)
	file.store_string(text.left(text.length() / 2))
	file.close()
	room = await _open_room()
	_check(_print_of(room).size() == all.size(), "aus einem halben Spielstand rettet die Sicherung alle %d Tiere" % all.size())
	await _close_room(room)
	# Ein Tier aus einer spaeteren Fassung oder Unsinn darf nichts zerstoeren
	var data: Dictionary = JSON.parse_string(text)
	(data.furniture.placed as Array).append({"id": "gibt_es_nicht", "x": "quatsch", "z": null})
	(data.furniture.placed as Array).append({"id": "terrarium", "x": 900.0, "z": -900.0, "yaw": 33.0, "owner": "niemand"})
	file = FileAccess.open(_save, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	room = await _open_room()
	_check(_print_of(room).size() == all.size(), "Unbekanntes im Spielstand stoert nicht")
	await _close_room(room)
