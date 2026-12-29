extends SceneTree
## Prueft, dass ein neues Tier fluessig einzieht: Der Shop laedt keine Modelle, das Fenster baut sich nur einmal neu auf,
## Laden geschieht hinter der Anzeige, danach kommt die Frage nach dem Namen.
##   godot --headless --path . --script res://tests/test_loading.gd

const ROOM := "res://game/room/living_room.tscn"

var _failed := 0
var _save := "user://test_l%d.json" % OS.get_process_id()


func _initialize() -> void:
	var room: LivingRoom = load(ROOM).instantiate()
	room.get_node(^"State").save_path = _save
	root.add_child(room)
	await _frames(4)
	room.hud.names.accept_all()
	room.state.inventory.earn(9000)
	var panel := room.hud.panel
	print("Shop")
	var pets := Catalog.in_category(ItemData.Category.PET, ItemPanel.PETS).filter(func(item: PetItemData) -> bool: return item.for_sale)
	var start := Time.get_ticks_msec()
	panel.open(true, ItemData.Category.PET, ItemPanel.PETS)
	print("  geoeffnet in %d ms" % (Time.get_ticks_msec() - start))
	_check(pets.size() == 13, "dreizehn Tiere zu kaufen")
	_check(pets.all(func(item: PetItemData) -> bool: return not ResourceLoader.has_cached(item.animal().scene_path)), "der Shop laedt kein einziges Tiermodell")
	var before := panel._grid.get_child(0)
	room.state.inventory.earn(1)
	room.state.inventory.earn(1)
	_check(is_instance_valid(before) and before.is_inside_tree(), "das Fenster baut sich nicht bei jeder Muenze neu auf")
	await _frames(2)
	_check(panel._coins.text == str(room.state.inventory.coins), "ist aber gleich darauf auf dem neuesten Stand")
	print("Einzug")
	var sold: Array[StringName] = []
	room.state.shop.bought.connect(func(item: ItemData) -> void: sold.append(item.id))
	for id: StringName in [&"pet_guinea_pig", &"pet_goldfish", &"pet_neon"]:
		var item: PetItemData = Catalog.find(id)
		panel.open(true, ItemData.Category.PET, ItemPanel.PETS)
		panel._buy(item)
		_check(room.hud.moving_in.visible and not panel.visible, "%s: Anzeige statt Stillstand" % id)
		_check(room.home_of(item.animal().id) == null and not id in sold, "  bezahlt wird erst, wenn alles geladen ist")
		# Ungeduldiges Tippen kauft nicht doppelt
		panel._buy(item)
		await _until(20.0, func() -> bool: return not room.hud.moving_in.visible)
		_check(room.home_of(item.animal().id) != null and room.current.animal == item.animal(), "  es ist da und im Bild")
		_check(room.state.inventory.count(id) == 1 and sold.count(id) == 1, "  genau einmal gekauft")
		_check(room.hud.names.visible, "  dann kommt die Frage nach dem Namen")
		room.hud.names.accept_all()
		_check(room.loader.get_child_count() == 0 and room.loader._kept.is_empty(), "  nichts bleibt vom Laden uebrig")
	print("Zweites Tier derselben Art")
	panel._buy(Catalog.find(&"pet_neon"))
	await _until(10.0, func() -> bool: return room.state.inventory.count(&"pet_neon") == 2 and not room.hud.moving_in.visible)
	_check(room.homes.filter(func(home: PetHome) -> bool: return home.animal.id == &"neon").size() == 2, "zieht ohne Umwege ein")
	room.queue_free()
	await _frames(2)
	for ending: String in ["", ".bak", ".new"]:
		if FileAccess.file_exists(_save + ending):
			DirAccess.remove_absolute(_save + ending)
	print("ERGEBNIS: %s" % ("OK" if _failed == 0 else "%d Fehler" % _failed))
	quit(mini(_failed, 1))


func _check(ok: bool, what: String) -> void:
	print("  [%s] %s" % ["ok" if ok else "FEHLER", what])
	_failed += int(not ok)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _until(seconds: float, done: Callable) -> bool:
	var end := Time.get_ticks_msec() + seconds * 1000.0
	while Time.get_ticks_msec() < end:
		await process_frame
		if done.call():
			return true
	return false
