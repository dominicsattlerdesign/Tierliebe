extends SceneTree
## Prueft, dass jedes Tier an Napf, Bett und Co. herankommt und nie in der Wand sitzt, dass die Pfeile beim Einrichten
## stimmen, und dass die Test-App genug Geld hat.
##   godot --headless --fixed-fps 30 --path . --script res://tests/test_use_side.gd

var _failed := 0
var _save := "user://test_u%d.json" % OS.get_process_id()


func _initialize() -> void:
	seed(4)
	var room: LivingRoom = load("res://game/room/living_room.tscn").instantiate()
	room.get_node("State").save_path = _save
	room.asks_names = false
	root.add_child(room)
	await process_frame
	await process_frame
	room.friends._next_in = 1e6
	await _test_feeding(room)
	_test_marks(room)
	_test_cage(room)
	_test_money(room)
	for ending: String in ["", ".bak", ".new"]:
		if FileAccess.file_exists(_save + ending):
			DirAccess.remove_absolute(_save + ending)
	print("ERGEBNIS: %s" % ("OK" if _failed == 0 else "%d Fehler" % _failed))
	quit(mini(_failed, 1))


func _check(ok: bool, what: String) -> void:
	print("  [%s] %s" % ["ok" if ok else "FEHLER", what])
	if not ok:
		_failed += 1


## Der Futterplatz an jeder Wand, in jeder Drehung.
func _test_feeding(room: LivingRoom) -> void:
	print("Futterplatz an der Wand")
	var mat := room.furnishing.find_role(&"feeding")
	var home := [mat.spot, mat.yaw]
	var tried := 0
	var stuck := 0
	for wall: Vector2 in [Vector2(7.5, 1.2), Vector2(-7.5, 2.5), Vector2(3.6, 5.5), Vector2(4.0, -5.5)]:
		for k in 8:
			var yaw := k * PI / 4
			if not room.furnishing.move(mat, room.furnishing.clamp_to_room(mat.data, wall, yaw), yaw):
				continue
			tried += 1
			for spot: Dictionary in [room.feeding.food_spot(0.47), room.feeding.water_spot(0.47)]:
				var tail: Vector2 = spot.spot - Vector2(sin(spot.yaw), cos(spot.yaw)) * 0.2
				for at: Vector2 in [spot.spot, tail]:
					stuck += int(absf(at.x) > 7.5 - 0.36 or absf(at.y) > 5.5 - 0.36)
	_check(tried >= 24, "%d Stellungen probiert" % tried)
	_check(stuck == 0, "nie steht der Fuchs dabei in der Wand (%d)" % stuck)
	# Der gemeldete Fall: Die Naepfe schauen zur rechten Wand
	_check(room.furnishing.move(mat, room.furnishing.clamp_to_room(mat.data, Vector2(6.95, 0.35), PI / 2), PI / 2), "Futterplatz verkehrt herum an der Wand")
	room.pet.place(Vector2(4.5, 0.5), PI / 2)
	room.home.needs.set_value(&"hunger", 20.0)
	room.state.inventory.add(&"food_dry", 3)
	room.care.feed(Catalog.find(&"food_dry"))
	var farthest := 0.0
	for i in 900:
		await process_frame
		farthest = maxf(farthest, room.pet.model.position.x)
		if room.home.needs.value(&"hunger") > 40.0 and not room.feeding.has_food():
			break
	_check(room.home.needs.value(&"hunger") > 25.0, "der Fuchs frisst trotzdem (%.0f)" % room.home.needs.value(&"hunger"))
	_check(farthest < 6.7, "und bleibt im Zimmer (%.2f)" % farthest)
	room.furnishing.move(mat, home[0], home[1])


func _test_marks(room: LivingRoom) -> void:
	print("Pfeile beim Einrichten")
	var decorator := room.decorator()
	_check(decorator.marks().shown().is_empty(), "ohne Einrichten keine Pfeile")
	decorator.active = true
	decorator._process(0.0)
	var marks := decorator.marks().shown()
	_check(marks.size() == 1, "im leeren Zimmer hat der Futterplatz einen Pfeil (%d)" % marks.size())
	var mat := room.furnishing.find_role(&"feeding")
	var to_mat := Vector2(mat.spot.x - marks[0].position.x, mat.spot.y - marks[0].position.z)
	var points := -marks[0].global_basis.z
	_check(Vector2(points.x, points.z).normalized().dot(to_mat.normalized()) > 0.9, "der Pfeil zeigt auf den Futterplatz")
	var spot := room.feeding.food_spot(0.47)
	_check(Vector2(marks[0].position.x, marks[0].position.z).distance_to(spot.spot) < 0.45, "und liegt dort, wo der Fuchs frisst")
	decorator.active = false
	decorator._process(0.0)
	_check(decorator.marks().shown().is_empty(), "danach sind sie wieder weg")


func _test_cage(room: LivingRoom) -> void:
	print("Hamsterkaefig")
	room.state.inventory.earn(9000)
	room.state.shop.buy(Catalog.find(&"pet_hamster"))
	var cage := room.home_of(&"hamster")
	_check(cage.furnishing.placed.all(cage.furnishing.can_use), "in der Grundausstattung kommt er ueberall heran")
	var house := cage.furnishing.find_role(&"bed")
	_check(not cage.world.bed().is_empty(), "er findet sein Bett")
	var said := []
	var decorator := room.decorator()
	decorator.active = true
	decorator.said.connect(func(text: String) -> void: said.append(text))
	decorator.select(house)
	for i in 4:
		decorator.rotate_selected()
	_check(not cage.furnishing.can_use(house), "die Tuer zeigt jetzt zur Scheibe")
	_check(said.any(func(text: String) -> bool: return "Kleines Holzhaus" in text), "das Spiel sagt es")
	_check(cage.world.bed().is_empty(), "er versucht nicht, hineinzulaufen")
	for i in 4:
		decorator.rotate_selected()
	_check(cage.furnishing.can_use(house), "zurueckgedreht geht es wieder")
	decorator.active = false
	var wheels := cage.furnishing.with_role(&"wheel")
	_check(wheels.is_empty() or cage.furnishing.usable(&"wheel").size() == wheels.size(), "das Laufrad ist erreichbar")


func _test_money(room: LivingRoom) -> void:
	print("Geld in der Test-App")
	_check(not OS.has_feature(GameState.TEST_MONEY), "im normalen Spiel gibt es das nicht")
	var file := ConfigFile.new()
	file.load("res://export_presets.cfg")
	_check(GameState.TEST_MONEY in str(file.get_value("preset.0", "custom_features")), "die Test-App ist damit gebaut")
	room.state.inventory.pay(room.state.inventory.coins)
	room.state.fill_purse()
	var everything := 0
	for item in Catalog.all():
		everything += item.price if item.for_sale else 0
	_check(room.state.inventory.coins >= everything, "%d Muenzen reichen fuer alles (%d)" % [room.state.inventory.coins, everything])
	var before := room.state.inventory.coins
	room.state.fill_purse()
	_check(room.state.inventory.coins == before, "mehr wird es beim zweiten Mal nicht")
