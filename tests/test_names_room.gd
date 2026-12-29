extends SceneTree
## Prueft das grosse Wohnzimmer, die Namen aller Tiere und den Umzug alter Spielstaende.
##   godot --headless --fixed-fps 30 --path . --script res://tests/test_names_room.gd

const ROOM := "res://game/room/living_room.tscn"
## Mit Prototyp 27 gespielt und gespeichert: vier Tiere, umgestellte Moebel, Freundschaften.
const OLD_SAVE := "res://tests/data/spielstand_v1.json"

var _failed := 0
var _save := "user://test_n%d.json" % OS.get_process_id()


func _initialize() -> void:
	seed(4)
	_test_book()
	await _test_old_save()
	_clean()
	await _test_new_game()
	await _test_restart()
	_clean()
	await _test_big_room()
	_clean()
	print("ERGEBNIS: ", "OK" if _failed == 0 else "%d Fehler" % _failed)
	quit(mini(_failed, 1))


func _check(ok: bool, what: String) -> void:
	print("  [%s] %s" % ["ok" if ok else "FEHLER", what])
	_failed += int(not ok)


func _clean() -> void:
	for ending: String in ["", ".bak", ".new", ".v1"]:
		if FileAccess.file_exists(_save + ending):
			DirAccess.remove_absolute(_save + ending)


func _open_room(asks := true) -> LivingRoom:
	var room: LivingRoom = load(ROOM).instantiate()
	room.get_node("State").save_path = _save
	room.asks_names = asks
	root.add_child(room)
	await process_frame
	await process_frame
	return room


func _close_room(room: LivingRoom) -> void:
	room.state.save_now()
	room.queue_free()
	await process_frame


func _test_book() -> void:
	print("Tierbuch")
	var book := PetBook.new()
	var one := book.add(&"guppy", "Pip")
	var two := book.add(&"guppy", "Pip")
	var three := book.add(&"guppy", "Pip")
	var bird := book.add(&"parrot", "Coco")
	_check([one.id, two.id, three.id, bird.id] == [&"guppy", &"guppy_2", &"guppy_3", &"parrot"], "jedes Tier hat seine eigene ID, auch drei derselben Art")
	_check(book.of_species(&"guppy").size() == 3 and two.species == &"guppy", "Tierart und ID stehen getrennt")
	_check(book.rename(two, "  Kiki   Blau \n") and two.name == "Kiki Blau" and one.name == "Pip" and three.name == "Pip", "umbenennen trifft nur dieses eine")
	_check(two.id == &"guppy_2" and two.named and not one.named, "die ID bleibt, und das Buch weiss, wer schon benannt ist")
	for bad: String in ["", "   ", "!?", "%", "\t\n"]:
		_check(not book.rename(two, bad) and two.name == "Kiki Blau", "kein Name: %s" % bad.c_escape())
	for good: String in ["Ä", "Nr 7", "Éloïse", "Мишка", "O'Malley"]:
		_check(PetBook.tidy(good) == good, "erlaubt: %s" % good)
	_check(PetBook.tidy("Donaudampfschifffahrt").length() == PetBook.LONGEST, "zu lange Namen werden gekuerzt")
	var copy := PetBook.new()
	copy.from_save(JSON.parse_string(JSON.stringify(book.to_save())))
	_check(copy.all().size() == 4 and copy.find(&"guppy_2").name == "Kiki Blau" and copy.find(&"guppy_2").named and not copy.find(&"guppy").named, "gespeichert und geladen")
	_check(copy.add(&"guppy", "Neu").id == &"guppy_4", "neue IDs gehen danach weiter")
	copy.from_save({"pets": [1, {}, {"id": "a"}, {"id": "a", "species": "b"}, {"id": "a", "species": "c"}]})
	_check(copy.all().size() == 1, "ein beschaedigter Spielstand stuerzt nicht ab")


func _test_old_save() -> void:
	print("Alter Spielstand")
	_clean()
	DirAccess.copy_absolute(OLD_SAVE, _save)
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OLD_SAVE))
	var room := await _open_room()
	var names := room.hud.names
	_check(room.homes.size() == 4 and not room.state.is_new_game, "alle vier Tiere sind da")
	_check(room.state.inventory.coins == int(old.inventory.coins) and room.state.bond.points == old.bond, "Muenzen und Freundschaft mit dem Fuchs")
	_check(old.inventory.items.keys().all(func(id: String) -> bool: return room.state.inventory.count(StringName(id)) >= int(old.inventory.items[id])), "alles, was gekauft war")
	_check(room.home_of(&"hamster").bond.points == old.pets.hamster.bond, "die Freundschaft mit dem Hamster")
	_check(room.friends.relationships.between(&"parrot", &"arctic_fox").value == 31.0 and room.friends.relationships.between(&"goldfish", &"hamster").value == 7.0, "die Freundschaften der Tiere")
	_check(room.home_of(&"parrot").furnishing.placed.size() == old.pets.parrot.furniture.placed.size() and room.home_of(&"parrot").housing.id == &"aviary_large", "die Voliere samt Einrichtung")
	_check(room.furnishing.placed.size() == old.furniture.placed.size(), "kein Moebel fehlt (%d)" % room.furnishing.placed.size())
	for piece in room.furnishing.placed:
		_check(room.furnishing.fits(piece.data, piece.spot, piece.yaw, piece), "%s steht frei bei %s" % [piece.data.title, piece.spot.snappedf(0.1)])
	var sofa := room.furnishing.find(&"sofa")
	_check(sofa.spot.y < -4.6, "das Sofa steht wieder an der Wand")
	var corner: Array = room.furnishing.placed.filter(func(piece: Furnishing.Placed) -> bool: return piece.data.id == &"plant" and piece.spot.y > 0.0)
	_check(corner.size() == 1 and corner[0].spot.distance_to(Vector2(7.0, 5.0)) < 0.1, "die Pflanze aus der Ecke steht in der neuen Ecke")
	_check(FileAccess.get_file_as_string(_save + ".v1") == FileAccess.get_file_as_string(OLD_SAVE), "der alte Stand liegt unveraendert daneben")
	# Namen nachtragen
	_check(names.visible and names._queue.size() == 4, "fragt der Reihe nach fuer alle vier")
	for wanted: Array in [[&"arctic_fox", "Schneeflocke"], [&"hamster", "Nuss"], [&"goldfish", "Blub"], [&"parrot", "Kiki"]]:
		_check(names._queue[0][0].species == wanted[0] and names._field.text == names._queue[0][0].name, "Frage nach %s mit Vorschlag %s" % [wanted[0], names._field.text])
		names._field.text = wanted[1]
		names._confirm()
	_check(not names.visible, "danach geht es los")
	await _close_room(room)
	room = await _open_room()
	_check(not room.hud.names.visible, "beim naechsten Mal fragt es nicht wieder")
	_check(room.homes.map(func(home: PetHome) -> String: return home.pet_name) == ["Schneeflocke", "Nuss", "Blub", "Kiki"], "die Namen sind noch da")
	_check(room.furnishing.find(&"sofa").spot.distance_to(sofa_spot(room)) < 0.01, "ein zweites Mal wird nichts verschoben")
	_check(int(SaveFile.read(_save).version) == 2, "der Spielstand ist auf dem neuen Stand")
	await _close_room(room)


func sofa_spot(_room: LivingRoom) -> Vector2:
	return Vector2(LivingRoom.START_ROOM[0][1], LivingRoom.START_ROOM[0][2])


func _test_new_game() -> void:
	print("Neues Spiel")
	var room := await _open_room()
	var names := room.hud.names
	_check(names.get_index() == names.get_parent().get_child_count() - 1, "nichts verdeckt die Namensfrage")
	_check(names.visible and names._queue.size() == 1, "der Fuchs bekommt gleich zu Anfang einen Namen")
	names._suggest()
	_check(names._field.text != "Flocke" and names._field.text != "", "Vorschlag: %s" % names._field.text)
	names._field.text = "   "
	names._confirm()
	_check(names.visible, "ohne Namen geht es nicht weiter")
	names._field.text = "Nuri"
	names._confirm()
	_check(not names.visible and room.pet.profile.name == "Nuri" and "Nuri" in room.hud._hint.text, "die Begruessung nennt ihn beim Namen")
	room.state.inventory.earn(3000)
	room.hud.panel.open(true, ItemData.Category.PET, ItemPanel.PETS)
	await room.hud.panel._buy(Catalog.find(&"pet_hamster"))
	while room.hud.moving_in.visible:
		await process_frame
	_check(names.visible and names._kind.text == "Hamster" and not names._close.visible, "beim Kauf erscheint die Namensfrage")
	names._field.text = "Krümel"
	names._confirm()
	var home := room.home_of(&"hamster")
	_check(home.pet_name == "Krümel" and "Krümel" in room.hud._hint.text and home.id == &"hamster", "der Hamster heisst Krümel")
	# Umbenennen, ueberall sichtbar
	room.hud.rename(home)
	_check(names.visible and names._close.visible, "spaeter umbenennen, mit Abbrechen")
	names._next()
	_check(home.pet_name == "Krümel" and not names.visible, "Abbrechen aendert nichts")
	room.hud.panel.open(false, ItemData.Category.PET, ItemPanel.PETS)
	room.hud.rename(home)
	names._field.text = "Mochi"
	names._confirm()
	_check(room.hud.panel._grid.find_children("*", "Label", true, false).any(func(label: Label) -> bool: return label.text == "Mochi"), "der Name steht im Inventar")
	room.hud.panel.close()
	room.hud.friends.open(&"arctic_fox")
	_check(room.hud.friends.find_children("*", "Label", true, false).any(func(label: Label) -> bool: return label.text == "Mochi"), "und in der Tieruebersicht")
	room.hud.friends.close()
	_check(room.hud._pets_row.get_children().any(func(button: Button) -> bool: return button.tooltip_text == "Mochi"), "und an den Tierknoepfen")
	home.care.said.connect(func(text: String) -> void: room.set_meta("said", text))
	home.needs.set_value(&"hunger", 99.0)
	home.care.feed(Catalog.find(&"ham_food_mix"))
	_check("Mochi" in str(room.get_meta("said", "")), "und in den Saetzen (%s)" % room.get_meta("said", ""))
	# Schilder ueber den Tieren
	room.visit(room.home)
	room.rig.snap()
	for i in 40:
		await process_frame
	var tags := room.hud.tags
	_check(room.homes.all(func(other: PetHome) -> bool: return not tags.tag_of(other).visible), "von allein erscheint kein Schild")
	for other in room.homes:
		var head := room.rig.camera.unproject_position(other.pet.to_global(other.pet.head_position()))
		if not root.get_visible_rect().has_point(head):
			continue
		tags._tap(head)
		for i in 10:
			await process_frame
		var tag := tags.tag_of(other)
		_check(tag.visible and (tag.get_child(0) as Label).text == other.pet_name, "antippen zeigt %s" % other.pet_name)
		_check(tag.get_global_rect().get_center().distance_to(room.rig.camera.unproject_position(other.pet.to_global(other.pet.head_position()))) < 190.0, "  ueber dem Kopf")
		_check(room.homes.all(func(one: PetHome) -> bool: return one == other or tags.tag_of(one).modulate.a < 0.5), "  und nur dieses")
	for i in 120:
		await process_frame
	_check(room.homes.all(func(other: PetHome) -> bool: return not tags.tag_of(other).visible), "nach ein paar Sekunden ist es wieder weg")
	var mouse := InputEventMouseMotion.new()
	for i in 12:
		mouse.position = room.rig.camera.unproject_position(room.home.pet.to_global(room.home.pet.head_position()))
		tags._unhandled_input(mouse)
		await process_frame
	_check(tags.tag_of(room.home).visible, "die Maus darauf zeigt es auch")
	room.decorator().active = true
	for i in 20:
		await process_frame
	_check(not room.hud.tags.tag_of(room.home).visible, "beim Einrichten stoeren keine Schilder")
	room.decorator().active = false
	await _close_room(room)


func _test_restart() -> void:
	print("Neustart")
	var room := await _open_room()
	_check(not room.hud.names.visible and room.pet.profile.name == "Nuri" and room.home_of(&"hamster").pet_name == "Mochi", "Nuri und Mochi heissen noch so")
	var saved: Dictionary = SaveFile.read(_save).names
	_check(saved.pets.size() == 2 and saved.pets[1].id == "hamster" and saved.pets[1].species == "hamster" and saved.pets[1].name == "Mochi", "ID, Art und Name stehen getrennt im Spielstand")
	await _close_room(room)


func _test_big_room() -> void:
	print("Grosses Zimmer")
	var room := await _open_room(false)
	room.state.inventory.earn(9000)
	for item in Catalog.in_category(ItemData.Category.PET, ItemPanel.PETS):
		room.state.shop.buy(item)
	room.friends._next_in = 1e6
	_check(room.shell.size.x * room.shell.size.y > 2.5 * 8.8 * 7.0, "mehr als zweieinhalbmal so viel Flaeche (%d m²)" % (room.shell.size.x * room.shell.size.y))
	for piece in room.furnishing.placed:
		_check(room.furnishing.fits(piece.data, piece.spot, piece.yaw, piece), "%s steht frei" % piece.data.title)
	var fox := room.home
	for home in room.homes:
		if home is Enclosure:
			var spot: Vector2 = fox.world.beside((home as Enclosure).piece_in_room(), 0.95).spot
			_check(fox.map.is_free(spot) and not fox.map.find_path(fox.map.nearest_free(Vector2.ZERO), spot).is_empty(), "der Fuchs kommt zu %s" % home.pet_name)
	# Es bleibt Platz fuer weitere grosse Bereiche: Meerschweinchen, Katze, Maus, Eichhoernchen, Hund, Schimpanse, Pferd
	var area := Furnishing.new()
	area.room_size = room.shell.size
	area.placed = room.furnishing.placed.duplicate()
	var fitted := 0
	for i in 12:
		var data := FurnitureData.new()
		data.footprint = Vector2(2.4, 1.8)
		var spot := area.find_space(data, Vector2(-6.0, 4.0))
		if is_nan(spot.x):
			break
		var piece := Furnishing.Placed.new()
		piece.data = data
		piece.spot = spot
		area.placed.append(piece)
		fitted += 1
	area.free()
	_check(fitted >= 7, "Platz fuer mindestens sieben weitere Tierbereiche (%d)" % fitted)
	# Kamera
	var rig := room.rig
	room.visit(room.home)
	rig.reset_view()
	rig.set_view(20.0, 40.0, 100.0)
	rig.snap()
	var seen := 0
	var places: Array = room.furnishing.placed.filter(func(piece: Furnishing.Placed) -> bool: return piece.data.role in [&"cage", &"tank", &"aviary", &"bed", &"feeding"] or piece.data.id == &"sofa")
	for piece: Furnishing.Placed in places:
		var visible := root.get_visible_rect().has_point(rig.camera.unproject_position(piece.node.global_position))
		seen += int(visible)
		if not visible:
			print("    nicht im Bild: %s %s %s" % [piece.data.id, piece.spot, rig.camera.unproject_position(piece.node.global_position)])
	_check(places.size() == 9 and seen == 9, "ganz herausgezoomt sind alle Bereiche zugleich zu sehen (%d von 9)" % seen)
	for i in 400:
		rig.pan(Vector2(60, -60))
	_check(absf(rig._focus.x) <= room.shell.size.x / 2.0 and absf(rig._focus.z) <= room.shell.size.y / 2.0, "umsehen endet im Zimmer")
	rig.reset_view()
	for home in room.homes:
		room.visit(home)
		await _seconds(1.6)
		# In den Garten und zurueck faehrt die Kamera laenger
		while rig.is_gliding():
			await process_frame
		await _seconds(0.5)
		var at := rig.camera.unproject_position(home.pet.model.global_position)
		_check(root.get_visible_rect().has_point(at), "%s ist beim Besuch im Bild" % home.pet_name)
	room.visit(room.home)
	# Der Fuchs laeuft durch das ganze Zimmer
	var reached := 0
	fox.brain.interrupt()
	fox.brain.process_mode = Node.PROCESS_MODE_DISABLED
	for goal: Vector2 in [Vector2(-6.0, 4.6), Vector2(6.0, 4.4), Vector2(4.0, -4.0)]:
		fox.pet.walker.go(fox.map.nearest_free(goal))
		for i in 900:
			await process_frame
			if fox.pet.spot().distance_to(goal) < 0.8:
				reached += 1
				break
			if not fox.pet.walker.is_busy():
				fox.pet.walker.go(fox.map.nearest_free(goal))
	fox.brain.process_mode = Node.PROCESS_MODE_INHERIT
	_check(reached == 3, "der Fuchs erreicht die fernen Ecken (%d von 3)" % reached)
	await _close_room(room)


func _seconds(seconds: float) -> void:
	for i in int(seconds * 30.0):
		await process_frame
