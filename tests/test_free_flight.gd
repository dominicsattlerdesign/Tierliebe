extends SceneTree
## Prueft den Freiflug: Vogelplaetze im Shop, Haengen an Wand und Decke, heraus durch die Tuer, Fliegen im Zimmer,
## Heimrufen, Pflege von draussen, Zusammenleben und Spielstand.
##   godot --headless --fixed-fps 30 --path . --script res://tests/test_free_flight.gd [-- 1|2|3|4]
## 1 bis 4 sind Teile, die gleichzeitig laufen koennen.

const ROOM := "res://game/room/living_room.tscn"
const BIRD := &"parrot"
const GOODS: Array[StringName] = [&"bird_tree", &"branch_small", &"branch_medium", &"branch_large", &"wall_perch", &"wall_branch", &"wall_step", &"hang_perch", &"room_swing", &"room_rope", &"bird_platform", &"bird_playground"]

var _failed := 0
var _save := "user://test_v%d.json" % Time.get_ticks_usec()


func _initialize() -> void:
	seed(5)
	var part := OS.get_cmdline_user_args()
	var all := part.is_empty()
	if all or "1" in part:
		await _test_goods()
		await _test_placing()
	if all or "2" in part:
		await _test_flying()
	if all or "3" in part:
		await _test_everyday()
	if all or "4" in part:
		await _test_care()
		await _test_changes()
	_clean()
	print("ERGEBNIS: %s" % ("OK" if _failed == 0 else "%d Fehler" % _failed))
	quit(mini(_failed, 1))


func _clean() -> void:
	for ending: String in ["", ".bak", ".new"]:
		if FileAccess.file_exists(_save + ending):
			DirAccess.remove_absolute(_save + ending)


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


func _open_with_bird(goods := GOODS) -> LivingRoom:
	_clean()
	var room := await _open_room()
	room.state.inventory.earn(9000)
	room.state.shop.buy(Catalog.find(&"pet_parrot"))
	room.friends._next_in = 1e6
	var home := room.home_of(BIRD)
	home.world.hour = func() -> float: return 12.0
	for id in goods:
		room.state.shop.buy(Catalog.find(id))
		room.hud.decorator.use_home(room.home)
		room.hud.decorator.bring(Catalog.find(id), Vector2(1.0, 0.5))
	room.hud.decorator.use_home(room.current)
	_fresh(home)
	return room


func _fresh(home: PetHome) -> void:
	for need in home.needs.list:
		home.needs.set_value(need.id, 80.0)


func _calm(home: PetHome) -> void:
	home.brain.process_mode = Node.PROCESS_MODE_DISABLED


## Steckt der Rumpf in einem festen Teil? Tiefe in Metern des Zimmers; die Voliere hat ihr eigenes Gitter.
func _depth_in_furniture(room: LivingRoom, home: Aviary) -> float:
	var at := home.pet.model.global_position + Vector3.UP * 0.14
	var worst := 0.0
	for piece in room.furnishing.placed:
		if piece.data.flat:
			continue
		var local := piece.node.global_transform.affine_inverse() * at
		if piece.data.role == &"aviary":
			# Hinein und hinaus geht es nur durch den Tuerbogen
			var front := piece.bounds.end.z
			var through_door := absf(local.x) < 0.16 and local.y > 0.44 and local.y < 1.0
			if local.y < 1.75 and piece.bounds.grow(-0.08).has_point(local) and absf(local.z - front) < 0.14 and not through_door:
				worst = maxf(worst, 1.0)
			continue
		for part in piece.data.solid_parts(piece.bounds):
			if part.has_point(local):
				var gap := (local - part.position).min(part.end - local)
				worst = maxf(worst, minf(gap.x, minf(gap.y, gap.z)))
	return worst


func _test_goods() -> void:
	print("Vogelplätze im Shop")
	var goods := GOODS.map(func(id: StringName) -> ItemData: return Catalog.find(id))
	_check(goods.all(func(item: ItemData) -> bool: return item is FurnitureData and item.price > 0 and item.model != null and item.icon != null and item.title != "" and item.description != "" and not item.perches.is_empty()), "zwölf Dinge mit Modell, Bild, Name, Beschreibung, Preis und Sitzplätzen")
	_check(goods.all(func(item: ItemData) -> bool: return item.icon.get_image().get_used_rect().size.x > 60), "auf jedem Bild ist etwas zu sehen")
	var models := {}
	for item: ItemData in goods:
		models[item.model.resource_path] = true
	_check(models.size() == GOODS.size(), "jedes mit eigenem Modell")
	for habitat: StringName in [&"living_room", &"aviary"]:
		_check(Catalog.in_category(ItemData.Category.BIRD, habitat).size() == GOODS.size(), "sie stehen in der Abteilung %s" % habitat)
	_check(Catalog.in_category(ItemData.Category.BIRD, &"hamster_cage").is_empty(), "beim Hamster nicht")
	for item: FurnitureData in goods:
		var node := PropLook.create(item.model)
		var box := PropLook.bounds(node)
		var fine := true
		for perch in item.perches:
			# Unter jedem Sitzplatz ist wirklich etwas
			var below := false
			for mesh in PropLook.meshes(node):
				var hit := mesh.mesh.generate_triangle_mesh().intersect_ray(perch + Vector3.UP * 0.06, Vector3.DOWN)
				below = below or not hit.is_empty() and absf((hit.position as Vector3).y - perch.y) < 0.02
			fine = fine and below
		_check(fine and box.size.x <= item.footprint.x + 0.35 and box.size.z <= item.footprint.y + 0.1, "%s: Sitzplätze liegen auf dem Modell, Stellfläche passt (%.2f × %.2f)" % [item.title, box.size.x, box.size.z])
		node.free()
	for id: StringName in [&"sofa", &"armchair", &"dresser", &"shelf", &"aviary_small"]:
		_check(not (Catalog.find(id) as FurnitureData).perches.is_empty(), "auch hier darf er sitzen: %s" % id)
	_clean()
	var room := await _open_room()
	room.state.inventory.earn(5000)
	_check(room.state.shop.buy(Catalog.find(&"bird_tree")) == Shop.Result.NOT_NOW, "ohne Papagei gibt es keinen Vogelbaum")
	await _close_room(room)


func _test_placing() -> void:
	print("Aufstellen, an die Wand, an die Decke")
	var room := await _open_with_bird()
	var there := room.furnishing
	_check(GOODS.all(func(id: StringName) -> bool: return there.count(id) == 1), "alle zwölf passen zugleich ins Zimmer")
	for id: StringName in [&"wall_perch", &"wall_branch", &"wall_step"]:
		var piece := there.find(id)
		var gaps := {0.0: piece.spot.y + 5.5, 90.0: piece.spot.x + 7.5, -90.0: 7.5 - piece.spot.x}
		var gap: float = gaps.get(snappedf(rad_to_deg(piece.yaw), 1.0), 9.0) - piece.data.footprint.y / 2.0
		_check(gap >= 0.0 and gap < 0.05, "%s hängt mit dem Rücken an einer Wand (%.2f)" % [id, gap])
		_check(there.fits(piece.data, piece.spot, 0.0, piece), "  und verdeckt weder Fenster noch Bild")
	var perch := there.find(&"wall_perch")
	_check(not there.fits(perch.data, Vector2(-3.0, -5.5), 0.0, perch) and not there.fits(perch.data, Vector2(2.75, -5.5), 0.0, perch), "vor Fenster und Tür geht es nicht")
	for side: Array in [[Vector2(-7.0, 2.5), PI / 2], [Vector2(7.0, 1.0), -PI / 2], [Vector2(-5.0, -5.0), 0.0]]:
		var spot := there.find_space(perch.data, side[0], 0.0, perch)
		_check(there.move(perch, spot, 0.0) and absf(perch.yaw - side[1]) < 0.01 and spot.distance_to(side[0]) < 1.6, "an die Wand bei %s gehängt" % side[0])
	for id: StringName in [&"hang_perch", &"room_swing", &"room_rope"]:
		var piece := there.find(id)
		_check(is_equal_approx((piece.node as HangingPiece).ceiling, there.ceiling) and there.ceiling > 3.5, "%s hängt an der Zimmerdecke" % id)
		_check(room.home.map.is_free(piece.spot) or there.placed.any(func(other: Furnishing.Placed) -> bool: return other != piece and other.spot.distance_to(piece.spot) < 2.0), "  der Fuchs läuft darunter durch")
	var decorator := room.hud.decorator
	room.visit(room.home)
	room.hud._toggle_decorating()
	decorator.select(perch)
	var said := []
	decorator.said.connect(func(text: String) -> void: said.append(text))
	decorator.rotate_selected()
	_check(said.size() == 1 and "Wand" in said[0], "Drehen an der Wand wird erklärt")
	decorator.store_selected()
	_check(there.find(&"wall_perch") == null and decorator.in_storage(Catalog.find(&"wall_perch")) == 1, "abhängen geht")
	_check(decorator.bring(Catalog.find(&"wall_perch"), Vector2(0, -5)), "wieder aufhängen auch")
	room.hud._toggle_decorating()
	var layout := there.to_save()
	await _close_room(room)
	room = await _open_room()
	_check(room.furnishing.to_save() == layout, "nach dem Neustart hängt und steht alles am selben Platz")
	await _close_room(room)


func _test_flying() -> void:
	print("Hinaus und durchs Zimmer")
	var room := await _open_with_bird()
	var home := room.home_of(BIRD) as Aviary
	_check(not home.is_out and not home.wants_out and home._door_turn == 0.0, "am Anfang ist die Tür zu")
	var before := home.furnishing.placed.map(func(piece: Furnishing.Placed) -> Vector3: return piece.node.global_position)
	var worst := [0.0, 0.0, -9.0, 0.0]
	var last := [home.pet.model.global_position]
	var where := [""]
	var watch := func() -> void:
		var at := home.pet.model.global_position
		worst[0] = maxf(worst[0], at.distance_to(last[0]))
		last[0] = at
		if home.is_out:
			var deep := _depth_in_furniture(room, home)
			if deep > worst[1]:
				worst[1] = deep
				where[0] = "%s nach %s" % [at, home.flyer._way]
			worst[2] = maxf(worst[2], maxf(absf(at.x) - 7.5, absf(at.z) - 5.5))
			worst[3] = maxf(worst[3], at.y)
	process_frame.connect(watch)
	home.toggle_flight()
	_check(home.wants_out and room.hud._buttons[&"fly"].text == "Heimrufen", "der Knopf lässt ihn heraus")
	_check(await _until(25.0, func() -> bool: return home.is_out), "er fliegt zur Tür und hinaus")
	_check(home._door_turn > 1.0, "die Tür steht offen")
	_check(await _until(25.0, func() -> bool: return home.flyer.seat != null), "er setzt sich draussen hin")
	var moved := 0.0
	for i in before.size():
		moved = maxf(moved, home.furnishing.placed[i].node.global_position.distance_to(before[i]))
	_check(moved < 0.001, "die Einrichtung der Voliere bleibt stehen")
	_check(absf(home.pet.model.global_basis.x.length() - home.scale_in_room) < 0.001, "er ist draussen so gross wie drinnen")
	_check(room.rig.view == Aviary.ROOM_VIEW and root.get_visible_rect().has_point(room.rig.camera.unproject_position(home.pet.model.global_position)), "die Kamera begleitet ihn")
	_calm(home)
	await _until(10.0, func() -> bool: return not home.flyer.is_airborne() and not home.pet.life.is_acting())
	var seats := home.seats()
	_check(seats.size() >= 32, "%d Sitzplätze im Zimmer" % seats.size())
	seats.shuffle()
	var good := 0
	var longest := 0.0
	for seat in seats:
		home.flyer.fly_to(seat)
		var began := Engine.get_process_frames()
		if await _until(20.0, func() -> bool: return not home.flyer.is_busy()) and home.flyer.seat == seat and home.pet.model.global_position.distance_to(room.furnishing.to_global(seat.pose().origin / seat.zoom)) < 0.02:
			good += 1
		else:
			print("    nicht erreicht: %s %d, sitzt auf %s" % [seat.piece.data.id, seat.index, home.flyer.seat.piece.data.id if home.flyer.seat != null else &"-"])
		longest = maxf(longest, (Engine.get_process_frames() - began) / 30.0)
	_check(good == seats.size(), "alle erreicht (%d), der längste Flug dauert %.1f s" % [good, longest])
	for spot: Vector2 in [Vector2(3, 10), Vector2(-12, 2)]:
		var to := home.world.map.nearest_free(spot)
		home.flyer.go(to, NAN, true)
		_check(await _until(20.0, func() -> bool: return not home.flyer.is_busy()) and home.pet.model.global_position.y < 0.02 and home.pet.spot().distance_to(to) < 0.1, "auch auf dem Boden landet er")
	_check(worst[0] < 0.085, "keine Sprünge (%.3f m je Bild)" % worst[0])
	_check(worst[1] < 0.03, "nie durch Möbel oder Gitter (%.3f m) %s" % [worst[1], where[0] if worst[1] >= 0.03 else ""])
	_check(worst[2] < -0.1 and worst[3] < 3.7, "immer im Zimmer (höchstens %.1f m hoch, %.2f m bis zur Wand)" % [worst[3], -worst[2]])
	print("Heim")
	home.brain.process_mode = Node.PROCESS_MODE_INHERIT
	_fresh(home)
	home.toggle_flight()
	_check(not home.wants_out and room.hud._buttons[&"fly"].text == "Freiflug", "der Knopf ruft ihn zurück")
	_check(await _until(30.0, func() -> bool: return not home.is_out), "er kommt nach Hause")
	_check(absf(home.pet.model.position.y) < 0.05 and home.map.nearest_free(home.pet.spot()).distance_to(home.pet.spot()) < 0.4 and home.world.map == home.map, "und steht am Boden der Voliere %s" % home.pet.model.position)
	_check(await _until(5.0, func() -> bool: return home._door_turn == 0.0), "die Tür geht wieder zu")
	_check(room.rig.view != Aviary.ROOM_VIEW, "die Kamera zeigt wieder die Voliere")
	_check(worst[0] < 0.085 and worst[1] < 0.03, "auch dabei kein Sprung und nicht durchs Gitter (%.3f, %.3f)" % [worst[0], worst[1]])
	process_frame.disconnect(watch)
	await _close_room(room)


func _test_everyday() -> void:
	print("Alltag draussen")
	var room := await _open_with_bird()
	var home := room.home_of(BIRD) as Aviary
	var done := {}
	home.brain.activity_changed.connect(func(activity: PetActivity) -> void: done[activity.name] = done.get(activity.name, 0) + 1)
	home.let_out()
	await _until(25.0, func() -> bool: return home.is_out)
	var places := {}
	var worst := 0.0
	for i in 240 * 30:
		await process_frame
		if i % 300 == 0:
			_fresh(home)
		if home.flyer.seat != null and home.is_out:
			places[[home.flyer.seat.piece.data.id, home.flyer.seat.index]] = true
		if home.is_out:
			worst = maxf(worst, _depth_in_furniture(room, home))
	_check(places.size() >= 6, "in vier Minuten sitzt er von selbst an %d Plätzen" % places.size())
	_check(home.is_out and done.size() >= 5, "er bleibt draussen und tut Verschiedenes: %s" % [done])
	_check(worst < 0.03, "nie durch Möbel (%.3f)" % worst)
	home.needs.set_value(&"energy", 90.0)
	home.brain.find(^"RideSwing").ask()
	home.brain.request(^"RideSwing")
	_check(await _until(25.0, func() -> bool: return home.flyer.seat != null and home.flyer.seat.piece.data.id == &"room_swing"), "er schaukelt auf der Ringschaukel im Zimmer")
	print("Von selbst nach Hause")
	home.needs.set_value(&"hunger", 20.0)
	home.feeding.fill_food(Catalog.find(&"bird_food_seeds"))
	_check(await _until(60.0, func() -> bool: return not home.is_out), "mit Hunger fliegt er zum Futter in die Voliere")
	_check(await _until(40.0, func() -> bool: return home.needs.value(&"hunger") > 25.0), "und frisst")
	_fresh(home)
	_check(home.wants_out and await _until(120.0, func() -> bool: return home.is_out), "danach darf er wieder hinaus")
	home.needs.set_value(&"energy", 12.0)
	_check(await _until(90.0, func() -> bool: return not home.is_out and home.pet.life.posture == &"sleep"), "müde schläft er im Nest")
	print("Mit den anderen Tieren")
	home.needs.set_value(&"energy", 95.0)
	_fresh(home)
	home.brain.interrupt()
	await _until(120.0, func() -> bool: return home.is_out and home.flyer.seat != null)
	_fresh(room.home)
	room.brain.interrupt()
	await _wait(3.0)
	var hindered := room.friends.bring_together(&"arctic_fox", BIRD)
	var good := []
	if hindered == "":
		room.friends.current.ended.connect(func(ok: bool) -> void: good.append(ok), CONNECT_ONE_SHOT)
	var near := [99.0]
	await _until(75.0, func() -> bool:
		near[0] = minf(near[0], Vector2(room.pet.model.global_position.x - home.pet.model.global_position.x, room.pet.model.global_position.z - home.pet.model.global_position.z).length())
		return not good.is_empty())
	_check(good == [true] and home.is_out, "Fuchs und Papagei treffen sich im Zimmer (%s, %.1f m)" % [hindered, near[0]])
	_check(near[0] < 3.0, "sie kommen sich nahe")
	await _close_room(room)


func _test_care() -> void:
	print("Pflege von draussen")
	var room := await _open_with_bird()
	var home := room.home_of(BIRD) as Aviary
	home.let_out()
	await _until(40.0, func() -> bool: return home.is_out and home.flyer.seat != null)
	await _wait(1.0)
	_calm(home)
	await _until(10.0, func() -> bool: return not home.flyer.is_airborne() and not home.pet.life.is_acting())
	home.brain.process_mode = Node.PROCESS_MODE_INHERIT
	var from := home.to_local(room.rig.camera.global_position)
	var hit := home.pet.touch(from, (home.pet.head_position() - from).normalized())
	var love := home.needs.value(&"affection")
	for i in 20:
		home.care.stroke(null, 0.1, 0.1, hit)
	_check(not hit.is_empty() and home.needs.value(&"affection") > love and home.is_out, "streicheln geht, wo er gerade sitzt")
	var tree := room.furnishing.find(&"bird_tree")
	var at := home.to_local(tree.node.to_global(tree.data.perches[2]))
	home.brain.interrupt()
	_check(home.tapped(at + Vector3(0, 0.5, 2.5), Vector3(0, 0, -1)), "einen Ast antippen")
	_check(await _until(25.0, func() -> bool: return home.flyer.seat != null and home.flyer.seat.piece == tree), "schickt ihn auf den Vogelbaum")
	room.visit(room.home)
	_check(home.is_out, "man kann derweil den Fuchs besuchen")
	room.visit(home)
	_check(room.rig.view == Aviary.ROOM_VIEW, "zurück beim Papagei folgt die Kamera ihm")
	home.needs.set_value(&"hunger", 40.0)
	room.hud._care_pressed(&"feed")
	_check(not home.wants_out and room.hud._after_home == &"feed" and not room.hud.tray.visible, "füttern: Er kommt erst heim")
	_check(await _until(40.0, func() -> bool: return not home.is_out) and room.hud.tray.visible, "dann liegt das Futter bereit")
	room.hud._care_pressed(&"fly")
	await _until(40.0, func() -> bool: return home.is_out and home.flyer.seat != null)
	room.hud._toggle_decorating()
	_check(room.current == room.home and room.hud.decorator.active and room.hud.decorator.furnishing == room.furnishing, "einrichten, während er fliegt: Das Zimmer ist dran")
	room.hud._toggle_decorating()
	home.needs.set_value(&"energy", 10.0)
	home.wants_out = false
	home.toggle_flight()
	_check(not home.wants_out, "todmüde darf er nicht hinaus")
	await _close_room(room)


func _test_changes() -> void:
	print("Umräumen, während er fliegt")
	var room := await _open_with_bird()
	var home := room.home_of(BIRD) as Aviary
	home.let_out()
	await _until(40.0, func() -> bool: return home.is_out and home.flyer.seat != null)
	var piece := home.flyer.seat.piece
	if piece.data.is_essential():
		home.brain.find(^"Flutter").ask(PetFlyer.Seat.of(room.furnishing.find(&"bird_tree"), 0, 1.0 / home.scale_in_room))
		home.brain.request(^"Flutter")
		await _until(25.0, func() -> bool: return home.flyer.seat != null and home.flyer.seat.piece.data.id == &"bird_tree")
		piece = home.flyer.seat.piece
	room.furnishing.remove(piece)
	_check(await _until(12.0, func() -> bool: return not home.flyer.is_airborne() and (home.flyer.seat != null or home.pet.model.global_position.y < 0.05)), "Sitzplatz weggeräumt: Er landet sicher")
	var cage := home.piece_in_room()
	home.call_home()
	await _until(12.0, func() -> bool: return home.flyer.is_airborne())
	var spot := room.furnishing.find_space(cage.data, Vector2(4.0, 3.8), 0.0, cage)
	room.furnishing.move(cage, spot, 0.0)
	_check(await _until(60.0, func() -> bool: return not home.is_out) and home.to_global(Vector3.ZERO).distance_to(cage.node.global_position + Vector3.UP * home.floor_height) < 0.01, "Voliere unterwegs verschoben: Er findet trotzdem heim")
	home.let_out()
	await _until(40.0, func() -> bool: return home.is_out)
	_check(room.state.shop.buy(Catalog.find(&"aviary_large")) == Shop.Result.OK, "grössere Voliere gekauft, während er draussen ist")
	_check(home.housing.id == &"aviary_large" and not home.is_out, "sie steht, und er ist zu Hause")
	_check(await _until(10.0, func() -> bool: return not home.flyer.is_airborne()) and home.pet.model.position.y < home.height, "und er sitzt gut darin")
	home.let_out()
	_check(await _until(40.0, func() -> bool: return home.is_out and home.flyer.seat != null), "auch von dort fliegt er hinaus")
	await _close_room(room)
	room = await _open_room()
	home = room.home_of(BIRD) as Aviary
	_check(not home.is_out and home.map.is_free(home.pet.spot()), "nach dem Neustart ist er sicher in der Voliere")
	await _close_room(room)
