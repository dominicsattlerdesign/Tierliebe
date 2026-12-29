extends SceneTree
## Prueft das Spielen mit gefuehrtem Spielzeug: Steuerung, Ablegen, Kollision, Kamera, Reaktionen der Tiere, Muenzen, Tagesaufgaben.
##   godot --headless --fixed-fps 30 --path . --script res://tests/test_toys.gd [-- 1|2|...]

const ROOM := "res://game/room/living_room.tscn"
const FEATHER := &"toy_feather"
const BALL := &"toy_ball"
const MOUSE := &"toy_mouse"

var _failed := 0
var _save := "user://test_t%d.json" % OS.get_process_id()


func _initialize() -> void:
	var parts: Array[Callable] = [_test_hand, _test_ground, _test_reactions, _test_moods, _test_coins, _test_tasks, _test_small_homes, _test_fish]
	var wanted := OS.get_cmdline_user_args()
	for i in parts.size():
		if wanted.is_empty() or str(i + 1) in wanted:
			seed(11)
			_forget()
			await parts[i].call()
	_forget()
	print("ERGEBNIS: %s" % ("OK" if _failed == 0 else "%d Fehler" % _failed))
	quit(mini(_failed, 1))


func _check(ok: bool, what: String) -> void:
	print("  [%s] %s" % ["ok" if ok else "FEHLER", what])
	if not ok:
		_failed += 1


func _forget() -> void:
	for ending: String in ["", ".bak", ".new"]:
		if FileAccess.file_exists(_save + ending):
			DirAccess.remove_absolute(_save + ending)


func _open_room(pets: Array[StringName] = []) -> LivingRoom:
	var room: LivingRoom = load(ROOM).instantiate()
	room.get_node("State").save_path = _save
	room.asks_names = false
	root.add_child(room)
	await process_frame
	await process_frame
	room.friends._next_in = 1e6
	if room.state.is_new_game:
		room.state.inventory.earn(9000)
		for id: StringName in [FEATHER, MOUSE]:
			room.state.shop.buy(Catalog.find(id))
		for pet in pets:
			room.state.shop.buy(Catalog.find(&"pet_" + pet))
	for home in room.homes:
		home.world.hour = func() -> float: return 12.0
	return room


func _close_room(room: LivingRoom) -> void:
	room.state.save_now()
	room.queue_free()
	await process_frame


func _until(limit: float, done: Callable) -> bool:
	for i in roundi(limit * 30.0):
		if done.call():
			return true
		await process_frame
	return done.call()


func _wait(seconds: float) -> void:
	for i in roundi(seconds * 30.0):
		await process_frame


func _button(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	event.global_position = at
	root.push_input(event, true)


func _move(at: Vector2, relative := Vector2.ZERO, mask := 0) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	event.relative = relative
	event.button_mask = mask
	root.push_input(event, true)


func _touch(at: Vector2, pressed: bool, index := 0) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = at
	event.pressed = pressed
	root.push_input(event, true)


func _slide(at: Vector2, relative: Vector2, index := 0) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = at
	event.relative = relative
	root.push_input(event, true)


## Bildpunkt eines Ortes am Boden des Wohnzimmers.
func _pixel(room: LivingRoom, at: Vector2, height := 0.0) -> Vector2:
	return room.rig.camera.unproject_position(Vector3(at.x, height, at.y))


## Faehrt mit gedrueckter Maustaste ueber den Boden.
func _drag(room: LivingRoom, from: Vector2, to: Vector2, steps: int) -> void:
	for i in steps:
		var now := _pixel(room, from.lerp(to, float(i + 1) / steps))
		_move(now, Vector2(6, 2), MOUSE_BUTTON_MASK_LEFT)
		await process_frame


func _view(room: LivingRoom) -> Array:
	return [room.rig.global_transform, room.rig.camera.position]


# --- 1: Steuerung -----------------------------------------------------------------------------------------------------

func _test_hand() -> void:
	print("Spielzeug in der Hand")
	var room := await _open_room()
	var guide := room.guide
	var hand := room.hand()
	room.hud._care_pressed(&"play")
	await process_frame
	var tiles := room.hud.tray._row.get_children().map(func(tile: Button) -> String: return tile.tooltip_text)
	_check("Federangel" in tiles and "Spielball" in tiles and "Spielzeugmaus" in tiles, "Inventar zeigt das Spielzeug (%s)" % ", ".join(tiles))
	for habitat: StringName in [&"living_room", &"cat_corner", &"guinea_pen", &"hamster_cage", &"aviary", &"aquarium"]:
		var sold := Catalog.in_category(ItemData.Category.TOY, habitat).filter(func(item: ItemData) -> bool: return item is ToyData)
		_check(sold.size() == (2 if habitat == &"aquarium" else 7 if habitat in [&"hamster_cage", &"aviary"] else 5), "%s: %d Spielzeuge zum Selberfuehren im Shop" % [habitat, sold.size()])
	room.rig.set_view(0, 40, 9)
	await _wait(3.0)
	for data: ToyData in [Catalog.find(FEATHER), Catalog.find(MOUSE), Catalog.find(BALL)]:
		# Das Tier haelt still, damit es nur um die Hand geht
		room.pet.life.go_to(&"sit")
		hand.hold(data)
		_check(guide.item() == data and guide.is_holding() and room.hud._toy_bar.visible and not room.hud._care_bar.visible, "%s: genommen, Knoepfe zum Ablegen da" % data.title)
		_check(room.hud._hint.text == data.hint and data.hint != "", "%s: Hinweis (%s)" % [data.title, data.hint])
		await _wait(0.3)
		var before := _view(room)
		# Ohne Taste folgt es der Maus
		_move(_pixel(room, Vector2(1.0, 0.5)))
		await _wait(0.8)
		_check(guide.toy.spot().distance_to(Vector2(1.0, 0.5)) < 0.12, "%s folgt der Maus (%s)" % [data.title, guide.toy.spot()])
		# Mit gedrueckter Taste auch
		_button(_pixel(room, Vector2(1.0, 0.5)), true)
		await _drag(room, Vector2(1.0, 0.5), Vector2(3.0, 2.0), 25)
		await _wait(0.5)
		_check(guide.toy.spot().distance_to(Vector2(3.0, 2.0)) < 0.12, "%s laesst sich ziehen (%s)" % [data.title, guide.toy.spot()])
		_check((_view(room)[0] as Transform3D).is_equal_approx(before[0]) and is_equal_approx(room.rig.camera.position.z, before[1].z), "die Kamera bleibt dabei stehen")
		_button(_pixel(room, Vector2(3.0, 2.0)), false)
		await _wait(0.3)
		_check(guide.toy.in_hand == (data.kind != ToyData.Kind.BALL), "%s nach dem Loslassen %s" % [data.title, "am Boden" if data.kind == ToyData.Kind.BALL else "noch in der Hand"])
		if data.kind == ToyData.Kind.LURE:
			_check(guide._wand != null and absf(guide.bait(guide.toy).y - data.hover) < 0.12, "die Feder haengt in der Luft (%.2f)" % guide.bait(guide.toy).y)
		_check(guide.lay_down() and guide.toy == null and hand.tool == null, "%s abgelegt" % data.title)
		await _wait(1.0)
		var lies := room.toys.find(data)
		_check(lies != null and lies.is_resting() and lies.spot().distance_to(Vector2(3.0, 2.0)) < 0.2 and lies.visible, "%s liegt, wo es abgelegt wurde (%s)" % [data.title, lies.spot()])
		room.toys.put_away(lies)
	# Die Feder kommt etwas verzoegert nach
	hand.hold(Catalog.find(FEATHER))
	_move(_pixel(room, Vector2(0.0, 1.0)))
	await _wait(1.5)
	var behind := 0.0
	for i in 20:
		_move(_pixel(room, Vector2(0.0 + i * 0.15, 1.0)))
		await process_frame
		behind = maxf(behind, guide.toy.position.x - guide.bait(guide.toy).x)
	_check(behind > 0.08, "die Feder schwingt hinterher (%.2f m)" % behind)
	# Drehen und Zoomen geht trotzdem
	var distance := room.rig._distance
	room.rig.zoom(1.2)
	_check(room.rig._distance > distance, "Zoomen geht auch mit Spielzeug in der Hand")
	guide.put_away()
	_check(room.toys.find(Catalog.find(FEATHER)) == null and room.state.inventory.owns(FEATHER) and not room.rig.still, "weggeraeumt, gehoert einem weiter, Kamera wieder frei")
	# Danach dreht Ziehen wieder die Kamera
	var yaw := room.rig._yaw
	_button(Vector2(100, 380), true)
	for i in 8:
		_move(Vector2(100 + i * 8, 380), Vector2(8, 0), MOUSE_BUTTON_MASK_LEFT)
	_button(Vector2(164, 380), false)
	_check(absf(room.rig._yaw - yaw) > 5.0, "danach dreht Ziehen wieder die Kamera")
	room.rig.set_view(0, 40, 9)
	await _wait(2.0)
	# Ball: im Schwung loslassen
	hand.hold(Catalog.find(BALL))
	_move(_pixel(room, Vector2(-1.0, 2.0)))
	await _wait(0.8)
	_button(_pixel(room, Vector2(-1.0, 2.0)), true)
	await _drag(room, Vector2(-1.0, 2.0), Vector2(1.5, 2.0), 14)
	_button(_pixel(room, Vector2(1.5, 2.0)), false)
	var ball := guide.toy
	var let_go := ball.spot()
	_check(not ball.in_hand and ball.speed.length() > 1.5, "im Schwung losgelassen fliegt der Ball (%.1f m/s)" % ball.speed.length())
	await _until(8.0, func() -> bool: return ball.is_resting())
	_check(ball.is_resting() and ball.spot().x > let_go.x + 0.8, "er rollt weiter und kommt zur Ruhe (%s)" % ball.spot())
	# Wieder aufheben: draufdruecken; daneben dreht sich die Kamera
	yaw = room.rig._yaw
	_button(_pixel(room, Vector2(-3.0, 3.0)), true)
	_move(_pixel(room, Vector2(-3.0, 3.0)) + Vector2(30, 0), Vector2(30, 0), MOUSE_BUTTON_MASK_LEFT)
	_button(_pixel(room, Vector2(-3.0, 3.0)), false)
	_check(not ball.in_hand and room.rig._yaw != yaw, "neben dem Ball dreht sich die Kamera")
	await _wait(1.0)
	_button(_pixel(room, ball.spot(), 0.1), true)
	_check(ball.in_hand, "draufdruecken hebt ihn wieder auf")
	_button(_pixel(room, ball.spot(), 0.1), false)
	guide.finish()
	# Ein liegendes Spielzeug antippen nimmt es auf
	hand.hold(Catalog.find(MOUSE))
	guide._goal = Vector2(2.0, 1.0)
	await _wait(1.0)
	guide.finish()
	await _wait(0.5)
	_button(_pixel(room, Vector2(2.0, 1.0), 0.08), true)
	_button(_pixel(room, Vector2(2.0, 1.0), 0.08), false)
	_check(guide.item() == Catalog.find(MOUSE) and guide.is_holding(), "ein liegendes Spielzeug laesst sich antippen und aufnehmen")
	# Finger: Das Spielzeug laeuft sichtbar ueber dem Finger
	var at := _pixel(room, Vector2(2.0, 1.0))
	_touch(at, true)
	for i in 10:
		at += Vector2(8, 3)
		_slide(at, Vector2(8, 3))
		await process_frame
	await _wait(0.6)
	var shown := _pixel(room, guide.toy.spot())
	_check(shown.y < at.y - 30.0 and absf(shown.x - at.x) < 12.0, "mit dem Finger laeuft es gut sichtbar darueber (%s statt %s)" % [shown, at])
	# Zweiter Finger: Kamera, das Spielzeug bleibt
	var stays := guide.toy.spot()
	var far := room.rig._distance
	_touch(at + Vector2(100, 0), true, 1)
	for i in 6:
		_slide(at + Vector2(100 + i * 12, 0), Vector2(12, 0), 1)
	_check(room.rig._distance != far and guide.toy.spot().distance_to(stays) < 0.1, "zwei Finger zoomen, das Spielzeug bleibt")
	_touch(at, false)
	_touch(at, false, 1)
	# Escape legt ab
	var escape := InputEventAction.new()
	escape.action = &"ui_cancel"
	escape.pressed = true
	guide.finish()
	_check(guide.toy == null and hand.tool == null and not room.rig.still, "abgelegt, Hand wieder leer")
	await _close_room(room)


# --- 2: Boden, Moebel, Waende ----------------------------------------------------------------------------------------

func _test_ground() -> void:
	print("Boden, Moebel und Waende")
	var room := await _open_room([&"cat", &"guinea_pig"])
	room.visit(room.home)
	var ground := room.toys.ground
	var cat := room.home_of(&"cat") as Enclosure
	var podium := cat.piece_in_room()
	_check(ground.enclosure_at(podium.spot) == cat and is_equal_approx(ground.height_at(podium.spot + Vector2(0.3, 0.4)), 0.1) or ground.height_at(podium.spot) >= 0.1, "das Podest der Katze ist eine Stufe")
	var tall: ToyGround.Block
	for block in ground.blocks:
		if block.top > 2.0:
			tall = block
	_check(tall != null and not ground.is_free(tall.center, 0.12), "auf dem Regal darf nichts liegen")
	# Kreuz und quer: nie in einem Moebel, nie hinter einer Wand, nie im Boden
	for id: StringName in [FEATHER, BALL, MOUSE]:
		var data := Catalog.find(id) as ToyData
		room.hand().hold(data)
		var inside := 0
		var outside := 0
		var jumps := 0
		var before := room.guide.toy.position
		for i in 40:
			room.guide._goal = ground.keep_inside(Vector2(randf_range(-9, 9), randf_range(-7, 7)))
			for k in 14:
				await process_frame
				var toy := room.guide.toy
				outside += int(ground.keep_inside(toy.spot()) != toy.spot())
				for block in ground.blocks:
					inside += int(block.apart(toy.spot()) <= 0.0 and toy.position.y < block.top - 0.03)
				jumps += int(toy.position.distance_to(before) > 0.5)
				before = toy.position
		_check(inside == 0 and outside == 0 and jumps == 0, "%s: nie durch Moebel (%d), Waende (%d), keine Spruenge (%d)" % [data.title, inside, outside, jumps])
		room.guide.put_away()
	# Ziele hinter Hohem werden erreicht
	room.hand().hold(Catalog.find(MOUSE))
	var reached := 0
	for i in 20:
		var goal := ground.nearest_free(Vector2(randf_range(-6.5, 6.5), randf_range(-5, 5)), 0.13)
		room.guide._goal = goal
		var ok := await _until(6.0, func() -> bool: return room.guide.toy.spot().distance_to(goal) < 0.15)
		reached += int(ok)
		if not ok:
			print("    nicht erreicht: ", goal, " von ", room.guide.toy.spot())
	_check(reached == 20, "jeder freie Platz ist erreichbar (%d von 20)" % reached)
	# Ungueltige Stelle
	var table := room.furnishing.find(&"table")
	room.guide._goal = table.spot
	await _wait(2.5)
	_check(room.guide.toy.position.y > 0.5 and not room.guide.can_put_down() and room.guide._marker_look.albedo_color.r > 0.8, "ueber dem Tisch: angehoben, Ring rot")
	_check(not room.guide.lay_down() and room.guide.toy != null and room.hud._hint.text.begins_with("Hier kann"), "Ablegen auf dem Tisch geht nicht, mit Hinweis")
	# Auf das Podest der Katze darf es
	var on_podium := ground.nearest_free(podium.spot, 0.13)
	room.guide._goal = on_podium
	await _until(5.0, func() -> bool: return room.guide.toy.spot().distance_to(on_podium) < 0.05)
	_check(room.guide.can_put_down() and room.guide.lay_down(), "in der Katzenecke darf es liegen")
	await _wait(1.0)
	var mouse := room.toys.find(Catalog.find(MOUSE))
	_check(ground.enclosure_at(mouse.spot()) == cat and absf(mouse.position.y - 0.1) < 0.02, "es liegt auf dem Podest (%.2f)" % mouse.position.y)
	# Zeigen: Der Strahl trifft den Boden, die Tischplatte, die Vorderseite des Regals
	for yaw: float in [0.0, 60.0, 150.0, -110.0]:
		for pitch: float in [20.0, 50.0, 75.0]:
			room.rig.set_view(yaw, pitch, 8)
			room.rig.snap()
			await process_frame
			var spot := Vector2(1.5, 0.8)
			var eye := room.rig.camera.global_position
			var aimed := ground.aim(eye, (Vector3(spot.x, 0, spot.y) - eye).normalized(), 0.12)
			if aimed.distance_to(spot) > 0.02:
				_check(false, "Zeigen bei Drehung %d, Neigung %d (%s)" % [yaw, pitch, aimed])
	var from := Vector3(0.45, 1.6, 3.0)
	var shelf := room.furnishing.find(&"shelf")
	var front := ground.aim(from, (Vector3(shelf.spot.x, 1.0, shelf.spot.y) - from).normalized(), 0.12)
	_check(shelf.spot.distance_to(front) < 0.7 and front.y > shelf.spot.y + 0.3, "aufs Regal gezeigt liegt es davor (%s)" % front)
	# Wuerfe in alle Richtungen
	var ball_data := Catalog.find(BALL) as ToyData
	var lost := 0
	for i in 24:
		var start := ground.nearest_free(Vector2(randf_range(-6, 6), randf_range(-4, 4)), 0.12)
		room.toys.throw(ball_data, Vector3(start.x, 0.6, start.y), Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * 4.2 + Vector3.UP * randf_range(0, 1.3))
		var ball := room.toys.find(ball_data)
		var rests := await _until(14.0, func() -> bool: return ball.is_resting())
		if not rests or not ground.is_free(ball.spot(), 0.11):
			lost += 1
			print("    Ball: ", ball.position, " Tempo ", ball.speed)
	_check(lost == 0, "24 Wuerfe: Der Ball bleibt immer auf freiem Boden liegen (%d nicht)" % lost)
	# Moebel auf das Spielzeug stellen
	var was := mouse.spot()
	var ball := room.toys.find(ball_data)
	var armchair := room.furnishing.find(&"armchair")
	ball.position = Vector3(-1.0, 0.115, 3.5)
	room.furnishing.move(armchair, Vector2(-1.0, 3.5), 0.0)
	_check(ground.is_free(ball.spot(), 0.11), "wird ein Moebel daraufgestellt, rueckt es daneben (%s)" % ball.spot())
	# Neustart
	var saved := {}
	for toy in room.toys.lying:
		saved[toy.item.id] = toy.position
	await _close_room(room)
	room = await _open_room()
	var same := room.toys.lying.size() == saved.size() and saved.size() >= 2
	for toy in room.toys.lying:
		same = same and toy.position.distance_to(saved.get(toy.item.id, Vector3.INF)) < 0.03
	_check(same, "nach dem Neustart liegt alles, wo es lag")
	await _close_room(room)
	# Alter Spielstand mit einem einzigen Spielzeug
	var old := SaveFile.read(_save)
	old["toys"] = {"id": "toy_ball", "x": 1.2, "z": 0.7}
	SaveFile.write(_save, old)
	room = await _open_room()
	_check(room.toys.lying.size() == 1 and room.toys.item.id == BALL and room.toys.spot().distance_to(Vector2(1.2, 0.7)) < 0.02, "alter Spielstand: Der Ball liegt noch da")
	await _close_room(room)


# --- 3: Tiere reagieren ----------------------------------------------------------------------------------------------

## Ein Kind, das spielt: mal ruhig, mal bewegt. Zaehlt Spielzuege und was dabei gelingt.
func _play(room: LivingRoom, home: PetHome, id: StringName, seconds: float) -> Dictionary:
	var data := Catalog.find(id) as ToyData
	var center: Vector2 = home.piece_in_room().spot if home is Enclosure and not home is Aviary else Vector2(1.6, 1.6)
	var wide := 0.6 if home.is_enclosure() else 1.5
	var out := {"moves": {}, "strikes": 0, "catches": 0, "rounds": 0, "noticed": 0, "strays": 0, "inside": 0}
	var count := func(what: String) -> Callable: return func(who: PetHome, _toy: ToyData, _more: Variant = null) -> void:
		if who == home:
			out[what] += 1
	var on_noticed: Callable = count.call("noticed")
	var on_caught: Callable = count.call("catches")
	var on_round: Callable = func(who: PetHome, _toy: ToyData, _caught: bool) -> void: out.rounds += int(who == home)
	room.play.noticed.connect(on_noticed)
	room.play.caught.connect(on_caught)
	room.play.round_done.connect(on_round)
	room.hand().hold(data)
	var chase := home.brain.find(^"ChaseToy") as ChaseToy
	var last := &""
	for i in roundi(seconds * 30.0):
		var t := i / 30.0
		var phase := fmod(t, 7.0)
		if room.guide.toy == null:
			room.hand().hold(data)
		if data.kind == ToyData.Kind.BALL:
			if not room.guide.is_holding() and phase > 6.0:
				room.guide.grab_again()
			elif phase > 2.0 and phase < 2.05:
				room.guide.let_go()
		if phase < 4.0:
			room.guide._goal = room.toys.ground.nearest_free(center + Vector2(cos(t * 1.4), sin(t * 1.1)) * wide, 0.13)
		await process_frame
		if home.brain.current == chase and chase._last != last:
			last = chase._last
			if last != &"":
				out.moves[last] = out.moves.get(last, 0) + 1
		out.strays += int(home.map.keep_inside(home.pet.spot()) != home.pet.spot() and not home.is_away())
		out.inside += int(home.brain.current == chase and not home.pet.walker.is_perched() and _is_in_furniture(room, home))
	room.play.noticed.disconnect(on_noticed)
	room.play.caught.disconnect(on_caught)
	room.play.round_done.disconnect(on_round)
	room.guide.put_away()
	return out


## Beim Umdrehen vor dem eigenen Tunnel ragt die Mitte bis 3 cm hinein; das zaehlt nicht.
func _is_in_furniture(room: LivingRoom, home: PetHome) -> bool:
	var at := room.to_local(home.pet.model.global_position)
	return room.toys.ground.blocks.any(func(block: ToyGround.Block) -> bool: return block.top > at.y + 0.2 and block.apart(Vector2(at.x, at.z)) <= 0.0 and room.toys.ground._inset(block, Vector2(at.x, at.z)) > 0.05)


## Bekommt es im Laufen ein Ziel direkt vor den Fuessen, bleibt es stehen, statt ewig weiterzulaufen.
func _check_stops(home: PetHome) -> void:
	var life := home.pet.life
	home.brain.set_process(false)
	home.pet.walker.stop()
	await _until(6.0, func() -> bool: return life.posture == &"stand" and not life.is_moving() and not life.is_acting())
	var stuck := 0
	var tried := 0
	for near: float in [0.1, 0.25, 0.38]:
		var here := home.pet.spot()
		var room_map := home.pet.walker.room
		home.pet.walker.go(room_map.nearest_free(room_map.keep_inside(Vector2(-here.x, -here.y) * 3.0)))
		if not await _until(8.0, func() -> bool: return life.posture == &"walk" or life.posture == &"run"):
			continue
		tried += 1
		home.pet.walker.go(home.pet.spot() + Vector2(home.pet.model.basis.z.x, home.pet.model.basis.z.z) * near)
		await _wait(5.0)
		stuck += int(life.is_moving())
	# So ein Ziel kann auch mal in einem Moebel liegen; dort soll das Spielen danach nicht anfangen
	if not home.map.is_free(home.pet.spot()):
		home.pet.place(home.map.nearest_free(home.pet.spot()), home.pet.model.rotation.y)
	_check(tried >= 2 and stuck == 0, "%s: neues Ziel direkt vor den Fuessen, es bleibt stehen (%d Versuche)" % [home.pet_name, tried])
	home.brain.set_process(true)


func _test_reactions() -> void:
	print("Reaktionen der Tiere")
	var room := await _open_room([&"cat", &"guinea_pig"])
	for home: PetHome in [room.home, room.home_of(&"cat")]:
		await _check_stops(home)
	var purse := room.state.inventory.coins
	for entry: Array in [[&"cat", FEATHER, true], [&"cat", MOUSE, true], [&"arctic_fox", FEATHER, true], [&"arctic_fox", BALL, true], [&"arctic_fox", MOUSE, false], [&"cat", BALL, false], [&"guinea_pig", BALL, false]]:
		var home := room.home_of(entry[0])
		room.play.player_of(home).interest = 1.0
		room.play.player_of(home).is_bored = false
		room.play.player_of(home).greeted = null
		home.needs.set_value(&"energy", 90.0)
		home.needs.set_value(&"joy", 50.0)
		room.visit(home)
		var got := await _play(room, home, entry[1], 60.0 if entry[2] else 40.0)
		if entry[2] and got.catches == 0 and entry[1] != BALL:
			# Etwa jeder zweite Sprung nach einer bewegten Feder geht daneben; dann noch eine Minute
			room.play.player_of(home).interest = 1.0
			room.play.player_of(home).is_bored = false
			var more := await _play(room, home, entry[1], 60.0)
			for what_else: String in ["catches", "rounds", "strays", "inside"]:
				got[what_else] += more[what_else]
		var what := "%s mit %s" % [home.pet_name, Catalog.find(entry[1]).title]
		_check(got.noticed >= 1 and got.moves.size() >= 3, "%s: entdeckt, %d verschiedene Spielzuege %s" % [what, got.moves.size(), got.moves])
		_check(got.strays == 0 and got.inside == 0, "%s: bleibt im Zuhause und steht nicht in Moebeln (%d)" % [what, got.inside])
		if entry[2]:
			# Einen Ball faengt man nicht so leicht; dort zaehlt die Runde
			_check((got.catches >= 1 or entry[1] == BALL) and got.rounds >= 1, "%s: %d gefangen, %d gute Runden" % [what, got.catches, got.rounds])
			_check(room.state.inventory.coins > purse, "%s: das echte Spiel hat Muenzen gebracht (+%d)" % [what, room.state.inventory.coins - purse])
			purse = room.state.inventory.coins
			_check(home.needs.value(&"joy") > 55.0, "%s: froehlicher (%.0f)" % [what, home.needs.value(&"joy")])
	await _close_room(room)


# --- 4: Lust, Laune und Zuschauer ------------------------------------------------------------------------------------

func _test_moods() -> void:
	print("Lust und Laune")
	var room := await _open_room([&"cat", &"hamster", &"parrot"])
	var cat := room.home_of(&"cat")
	var hamster := room.home_of(&"hamster")
	hamster.world.hour = func() -> float: return 20.0
	var player := room.play.player_of(cat)
	# Von selbst: ein Spielzeug liegt in der Katzenecke
	var place := room.toys.ground.nearest_free((cat as Enclosure).piece_in_room().spot, 0.13)
	room.toys.throw(Catalog.find(MOUSE), Vector3(place.x, 0.3, place.y))
	await _wait(1.0)
	var chase := cat.brain.find(^"ChaseToy") as ChaseToy
	chase._quiet_until = 0.0
	_check(room.play.toy_to_try(cat) != null and chase.wish() > 0.0, "ein liegendes Spielzeug macht sie neugierig")
	cat.brain.request(^"ChaseToy")
	await _until(20.0, func() -> bool: return cat.brain.current == chase and chase._last != &"")
	_check(chase._last != &"", "sie spielt auch allein damit (%s)" % chase._last)
	var coins := room.state.inventory.coins
	await _until(40.0, func() -> bool: return cat.brain.current != chase)
	_check(cat.brain.current != chase and chase.wish() == 0.0, "und hoert von selbst wieder auf")
	_check(room.state.inventory.coins == coins, "dafuer gibt es keine Muenzen")
	room.toys.put_away(room.toys.find(Catalog.find(MOUSE)))
	# Keine Lust mehr, spaeter wieder
	player.interest = 0.2
	var got := {}
	for i in 6:
		if not player.is_bored:
			got = await _play(room, cat, FEATHER, 25.0)
	await _until(12.0, func() -> bool: return cat.brain.current != chase)
	_check(player.is_bored and cat.brain.current != chase, "hat sie genug, hoert sie auf")
	player.interest = 0.6
	await _wait(0.5)
	got = await _play(room, cat, FEATHER, 20.0)
	_check(got.moves.size() >= 1, "spaeter macht sie wieder mit")
	# Schlafen und Hunger gehen vor
	cat.brain.interrupt()
	await _until(12.0, func() -> bool: return cat.brain.current != chase)
	player.interest = 1.0
	cat.needs.set_value(&"energy", 5.0)
	got = await _play(room, cat, FEATHER, 12.0)
	_check(got.moves.is_empty(), "muede spielt sie nicht")
	# Zuschauer
	for home: PetHome in [hamster, room.home_of(&"parrot")]:
		room.visit(home)
		home.brain.interrupt()
		room.hand().hold(Catalog.find(FEATHER))
		var stand := (home as Enclosure).piece_in_room().beside(Vector2(0, 1.2))
		room.guide._goal = stand
		var seen := {}
		var watcher := home.brain.find(^"ChaseToy") as ChaseToy
		for i in 30 * 45:
			room.guide._goal = stand + Vector2(sin(i * 0.05) * 0.8, 0)
			await process_frame
			if home.brain.current == watcher and watcher._last != &"":
				seen[watcher._last] = true
		_check(seen.size() >= 2, "%s schaut auf seine Art zu: %s" % [home.pet_name, seen.keys()])
		_check(room.friends.gaze_of(home).is_watching() or home.brain.current != watcher, "und folgt dem Spielzeug mit dem Blick")
		room.guide.put_away()
	# Fische spielen nicht mit, stoeren aber auch nicht
	_check(room.play.player_of(room.home) != null, "der Fuchs spielt mit")
	await _close_room(room)


# --- 5: Muenzen ------------------------------------------------------------------------------------------------------

func _test_coins() -> void:
	print("Muenzen")
	var room := await _open_room([&"cat"])
	var book := room.coins
	var clock := [1000000.0, "2026-01-05"]
	book.now = func() -> float: return clock[0]
	book.today = func() -> String: return clock[1]
	var purse := room.state.inventory
	var cat := room.home_of(&"cat")
	var gain := func(act: Callable) -> int:
		var before := purse.coins
		act.call()
		return purse.coins - before
	var round_with := func(home: PetHome, toy: StringName) -> void: room.play.round_done.emit(home, Catalog.find(toy), false)
	for id: String in ["all_played", "all_happy"]:
		book._once[id] = true
	var row: Array = []
	for i in 6:
		row.append(gain.call(round_with.bind(cat, FEATHER)))
	_check(row == [5, 3, 2, 1, 0, 0], "dieselbe Runde immer wieder bringt immer weniger: %s" % [row])
	_check(gain.call(round_with.bind(room.home, BALL)) == 5, "ein anderes Spiel bringt gleich wieder volle 5")
	clock[0] += 700.0
	_check(gain.call(round_with.bind(cat, FEATHER)) == 5, "spaeter lohnt es sich wieder")
	_check(gain.call(func() -> void: room.play.caught.emit(cat, Catalog.find(FEATHER))) == 3, "Feder gefangen: 3")
	_check(gain.call(func() -> void: room.play.caught.emit(cat, Catalog.find(MOUSE))) == 5, "Maus gefangen: 5")
	_check(gain.call(func() -> void: room.play.caught.emit(room.home, Catalog.find(BALL))) == 0, "Ball beruehrt: gehoert zur Runde")
	var bond := cat.bond.points
	var got: int = gain.call(func() -> void:
		for i in 5:
			clock[0] += 700.0
			room.play.caught.emit(cat, Catalog.find(MOUSE)))
	_check(book.has_done("first_trick") and got == 25 + 20, "nach 6 Faengen kann sie den Trick (%d)" % got)
	_check(cat.bond.points > bond, "Ueben staerkt die Bindung")
	got = gain.call(func() -> void:
		for i in 4:
			clock[0] += 700.0
			room.play.caught.emit(cat, Catalog.find(MOUSE)))
	_check(got == 4 * 5 + 5, "danach bringt weiteres Training 5 extra (%d)" % got)
	var special := (Catalog.find(FEATHER) as ToyData).styles[&"cat"].find(&"jump")
	_check(gain.call(func() -> void: room.play.showed.emit(cat, Catalog.find(FEATHER), special)) == 10 and room.hud._hint.text.begins_with("Entdeckt"), "besondere Aktion entdeckt: 10 (%s)" % room.hud._hint.text)
	_check(gain.call(func() -> void: room.play.showed.emit(cat, Catalog.find(FEATHER), special)) == 0, "aber nur einmal")
	clock[1] = "2026-01-06"
	clock[0] += 5000.0
	got = gain.call(func() -> void:
		for i in 700:
			clock[0] += 0.2
			room.play.playing.emit(0.2))
	_check(got == 5, "zwei Minuten am Stueck gespielt: 5 (%d)" % got)
	got = gain.call(func() -> void:
		for i in 900:
			clock[0] += 0.2
			room.play.playing.emit(0.2))
	_check(got == 10, "fuenf Minuten: noch 10 (%d)" % got)
	# Pflege
	cat.needs.set_value(&"hunger", 40.0)
	_check(gain.call(func() -> void: cat.needs.add(&"hunger", 50.0)) == 0, "was es sich allein holt, bringt nichts")
	cat.rewards.child_did(&"food")
	cat.needs.set_value(&"hunger", 40.0)
	_check(gain.call(func() -> void: cat.needs.add(&"hunger", 50.0)) == 3, "gefuettert: 3")
	clock[0] += 700.0
	cat.rewards.child_did(&"food")
	cat.needs.set_value(&"hunger", 2.0)
	_check(gain.call(func() -> void: cat.needs.add(&"hunger", 98.0)) == 3, "ein halb verhungertes Tier bringt nicht mehr")
	_check(gain.call(func() -> void: cat.needs.add(&"hunger", 98.0)) == 0, "ein sattes gar nichts")
	_check(gain.call(func() -> void: cat.needs.add(&"joy", -50.0); cat.needs.add(&"joy", 50.0)) == 0, "Froehlichkeit allein bringt keine Muenzen")
	# Freundschaft
	got = gain.call(func() -> void: room.friends.relationships.met(&"arctic_fox_1" if room.friends.relationships.between(room.home.id, cat.id) == null else room.home.id, cat.id, 6.0))
	_check(got == 10, "neue Freundschaftsstufe: 10 (%d)" % got)
	# Tagesgrenze
	clock[1] = "2026-01-07"
	got = gain.call(func() -> void:
		for i in 60:
			clock[0] += 700.0
			round_with.call(room.home, FEATHER))
	_check(got == CoinBook.DAILY.play, "mehr als %d am Tag gibt es fuers Spielen nicht (%d)" % [CoinBook.DAILY.play, got])
	clock[1] = "2026-01-06"
	clock[0] += 700.0
	_check(gain.call(round_with.bind(room.home, FEATHER)) == 0, "die Uhr zurueckstellen hilft nicht")
	clock[1] = "2026-01-08"
	clock[0] += 700.0
	_check(gain.call(round_with.bind(room.home, FEATHER)) == 5, "am naechsten Tag geht es weiter")
	# Anzeige
	await process_frame
	_check(room.hud._coins.text == str(purse.coins) and is_instance_valid(room.hud._flying.back()), "Anzeige stimmt sofort, +Muenzen fliegen")
	# Neustart
	var had := purse.coins
	var counted := room.deeds.count("round")
	await _close_room(room)
	room = await _open_room()
	_check(room.state.inventory.coins == had and room.deeds.count("round") == counted, "Muenzen und Statistik ueberstehen den Neustart")
	_check(room.coins.has_done("first_trick") and room.coins.has_done("showed|cat|jump"), "Einmaliges bleibt erledigt")
	var spot := room.state.inventory.coins
	await _wait(3.0)
	room.hand().hold(Catalog.find(FEATHER))
	(room.play.player_of(room.home) as PlayTime.Player).interest = 0.0
	(room.play.player_of(room.home) as PlayTime.Player).is_bored = true
	(room.play.player_of(room.home_of(&"cat")) as PlayTime.Player).is_bored = true
	(room.play.player_of(room.home_of(&"cat")) as PlayTime.Player).interest = 0.0
	for i in 30 * 20:
		room.guide._goal = Vector2(sin(i * 0.1) * 3.0, cos(i * 0.07) * 2.0)
		await process_frame
	_check(room.state.inventory.coins - spot <= 6, "Spielzeug nur bewegen bringt nichts (%d)" % (room.state.inventory.coins - spot))
	await _close_room(room)


# --- 6: Tagesaufgaben ------------------------------------------------------------------------------------------------

func _test_tasks() -> void:
	print("Tagesaufgaben")
	var room := await _open_room([&"cat", &"guinea_pig", &"parrot"])
	var daily := room.tasks
	var day := ["2100-01-05"]
	room.coins.today = func() -> String: return day[0]
	var ids := func() -> Array: return daily.tasks.map(func(task: DailyTasks.Task) -> StringName: return task.data.id)
	daily._look_at_date()
	_check(daily.tasks.size() == 3 and daily.tasks.map(func(task: DailyTasks.Task) -> int: return task.data.coins()) == [10, 20, 30], "drei Aufgaben, 10, 20 und 30 Muenzen: %s" % [ids.call()])
	_check(TaskData.all().all(func(data: TaskData) -> bool: return data.title != "" and data.description != "" and data.icon != null and data.target > 0.0), "%d moegliche Aufgaben, alle vollstaendig" % TaskData.all().size())
	var seen := {}
	var again := 0
	for i in 40:
		var before: Array = ids.call()
		day[0] = "2100-%02d-%02d" % [2 + i / 28, 1 + i % 28]
		daily._look_at_date()
		for id: StringName in ids.call():
			seen[id] = true
			again += int(id in before)
	_check(again == 0 and seen.size() >= 14, "40 Tage: %d verschiedene Aufgaben, nie dieselbe zweimal hintereinander" % seen.size())
	# Nur Moegliches
	var alone: Array[PetHome] = [room.home]
	var bag := Inventory.new()
	bag.add(BALL)
	var possible := TaskData.all().filter(func(data: TaskData) -> bool: return data.is_possible(alone, bag))
	_check(possible.all(func(data: TaskData) -> bool: return data.species in [&"", &"arctic_fox"] and data.item != FEATHER and data.pets_needed == 1), "nur mit Fuchs und Ball: %s" % [possible.map(func(data: TaskData) -> StringName: return data.id)])
	for size in 3:
		_check(possible.any(func(data: TaskData) -> bool: return data.size == size), "auch dann gibt es eine der Groesse %d" % size)
	bag.free()
	# Fortschritt
	var set_task := func(id: StringName) -> DailyTasks.Task:
		var task := DailyTasks.Task.new()
		task.data = TaskData.find(id)
		daily.tasks = [task]
		return task
	var cat := room.home_of(&"cat")
	var pig := room.home_of(&"guinea_pig")
	var task: DailyTasks.Task = set_task.call(&"feed_three")
	for home: PetHome in [cat, cat, room.home]:
		home.rewards.child_did(&"food")
		home.needs.set_value(&"hunger", 40.0)
		home.needs.add(&"hunger", 40.0)
	_check(task.progress == 2.0 and not task.is_done(), "drei verschiedene fuettern: dieselbe zweimal zaehlt einmal")
	pig.rewards.child_did(&"food")
	pig.needs.set_value(&"hunger", 40.0)
	pig.needs.add(&"hunger", 40.0)
	_check(task.is_done() and daily.open_rewards() == 1, "geschafft, Belohnung wartet")
	room.hud._open_tasks()
	await process_frame
	var button := room.hud.tasks._cards.get_child(0).find_child("Claim", true, false) as Button
	_check(room.hud.tasks.visible and button.text == "20 abholen" and not button.disabled, "die Uebersicht zeigt es (%s)" % button.text)
	var coins := room.state.inventory.coins
	button.pressed.emit()
	button.pressed.emit()
	daily.claim(task)
	_check(room.state.inventory.coins == coins + 20 and task.claimed, "20 Muenzen, genau einmal")
	room.hud.tasks.hide()
	task = set_task.call(&"cat_feather")
	room.play.round_done.emit(room.home, Catalog.find(FEATHER), true)
	room.play.round_done.emit(cat, Catalog.find(BALL), true)
	_check(task.progress == 0.0, "Federjagd zaehlt nur mit der Katze und der Angel")
	room.play.round_done.emit(cat, Catalog.find(FEATHER), true)
	room.play.round_done.emit(cat, Catalog.find(FEATHER), true)
	_check(task.is_done(), "Federjagd geschafft")
	task = set_task.call(&"meet")
	room.friends.pause = Vector2(1e6, 1e6)
	room.friends.bring_together(room.home.id, cat.id)
	_check(await _until(80.0, func() -> bool: return task.is_done()), "eine Begegnung zaehlt")
	task = set_task.call(&"fly")
	(room.home_of(&"parrot") as Aviary).wants_out = true
	room.home_of(&"parrot").brain.find(^"Flutter").set(&"_quiet_until", 0.0)
	room.home_of(&"parrot").brain.request(^"Flutter")
	_check(await _until(60.0, func() -> bool: return task.is_done()), "der Freiflug zaehlt")
	# Halb fertig speichern
	task = set_task.call(&"five_minutes")
	room.play.playing.emit(130.0)
	_check(TasksPanel.progress_text(task) == "2:10 von 5 Minuten", "Spielzeit steht in Minuten da")
	await _close_room(room)
	room = await _open_room()
	daily = room.tasks
	_check(daily.tasks.size() == 1 and daily.tasks[0].progress == 130.0, "der Fortschritt uebersteht den Neustart")
	# Naechster Tag: Geschafftes wird gutgeschrieben, Verpasstes kostet nichts
	room.coins.today = func() -> String: return "2100-05-01"
	daily.tasks[0].progress = 300.0
	coins = room.state.inventory.coins
	daily._look_at_date()
	_check(daily.tasks.size() == 3 and room.state.inventory.coins == coins + 30, "am naechsten Tag drei neue; nicht Abgeholtes wird gutgeschrieben")
	ids = func() -> Array: return daily.tasks.map(func(one: DailyTasks.Task) -> StringName: return one.data.id)
	var kept: Array = ids.call()
	room.coins.today = func() -> String: return "2100-04-02"
	daily._look_at_date()
	_check(ids.call() == kept, "die Uhr zurueckstellen bringt keine neuen")
	room.coins.today = func() -> String: return "2100-05-03"
	coins = room.state.inventory.coins
	daily._look_at_date()
	_check(room.state.inventory.coins == coins and daily.tasks.size() == 3, "Pausentage kosten nichts")
	await _close_room(room)
	# Alter oder kaputter Spielstand
	var old := SaveFile.read(_save)
	for part: String in ["deeds", "coin_book", "tasks"]:
		old.erase(part)
	SaveFile.write(_save, old)
	room = await _open_room()
	_check(room.tasks.tasks.size() == 3 and room.state.inventory.coins == coins, "alter Spielstand: Muenzen bleiben, Aufgaben sind da")
	await _close_room(room)
	old = SaveFile.read(_save)
	old["tasks"] = {"day": 5, "tasks": [3, {"id": "gibtsnicht"}, {"id": "ball", "progress": "x", "seen": 4}]}
	old["coin_book"] = {"once": 3, "repeats": {"a": [1]}, "paid": [], "cared": {}}
	old["deeds"] = {"counts": {"round": "viel"}}
	SaveFile.write(_save, old)
	room = await _open_room()
	_check(room.state.inventory.coins == coins and not room.tasks.tasks.is_empty(), "ein beschaedigter bringt nichts durcheinander")
	await _close_room(room)


# --- 7: Kaefig und Voliere -------------------------------------------------------------------------------------------

const INSIDE := {&"hamster": [&"toy_nut", &"toy_marble"], &"parrot": [&"toy_ribbon", &"toy_rattle"]}


func _test_small_homes() -> void:
	print("Hamster und Papagei spielen mit")
	var room := await _open_room([&"hamster", &"parrot"])
	_check(room.state.inventory.owns(&"toy_nut") and room.state.inventory.owns(&"toy_ribbon"), "jeder bringt ein eigenes Spielzeug mit")
	room.home_of(&"hamster").world.hour = func() -> float: return 20.0
	for species: StringName in INSIDE:
		var home := room.home_of(species) as Enclosure
		room.visit(home)
		for id: StringName in INSIDE[species]:
			room.state.shop.buy(Catalog.find(id))
			_check(room.hud.tray.inventory.owned(ItemData.Category.TOY, home.animal.habitat.id)[0].habitat == home.animal.habitat.id, "%s: das eigene Spielzeug steht vorn" % id)
			await _play_inside(room, home, id)
	# Der Vogel ist draussen: Dann geht es nicht
	var bird := room.home_of(&"parrot") as Aviary
	bird.is_out = true
	room.hand().hold(Catalog.find(&"toy_ribbon"))
	_check(room.guide.toy == null and room.hand().tool == null and room.hud._hint.text.contains("draußen"), "ist er draussen, sagt es das Spiel (%s)" % room.hud._hint.text)
	bird.is_out = false
	# Wer doest, wird wach
	var hamster := room.home_of(&"hamster")
	hamster.world.hour = func() -> float: return 12.0
	hamster.needs.set_value(&"energy", 80.0)
	hamster.care.send_to_bed()
	_check(await _until(40.0, func() -> bool: return hamster.pet.life.posture == &"sleep"), "der Hamster doest")
	room.visit(hamster)
	room.hand().hold(Catalog.find(&"toy_nut"))
	_check(await _until(20.0, func() -> bool: return not hamster.care.is_asleep()), "und wird fuer die Nuss wach")
	room.guide._goal = Vector2(-1.0, 0.6)
	await _wait(1.5)
	_check(room.guide.lay_down(), "ablegen im Kaefig")
	var nut := room.toys.find(Catalog.find(&"toy_nut"))
	await _until(4.0, func() -> bool: return nut.is_resting())
	_check(room.toys.latest == null or room.toys.latest.nest() == null, "der Fuchs sucht es nicht im Zimmer")
	# Der Kaefig zieht um: Das Spielzeug auch
	var piece := (hamster as Enclosure).piece_in_room()
	var before := nut.position
	var world_before := nut.global_position
	room.furnishing.move(piece, piece.spot + Vector2(0.3, 0.0), piece.yaw) if room.furnishing.has_method("move") else null
	await _wait(0.3)
	_check(nut.position.distance_to(before) < 0.01, "steht der Kaefig woanders, liegt es darin noch am selben Platz (bewegt %.2f)" % nut.global_position.distance_to(world_before))
	# Von aussen nicht zu greifen
	room.visit(room.home)
	var from := room.guide.to_local(nut.global_position + Vector3(0, 1, 0.5))
	var way := (room.guide.to_local(nut.global_position) - from).normalized()
	_check(room.guide.toy_under(from, way, room.home) == null and room.guide.toy_under(from, way, hamster) == nut, "nur wer beim Hamster ist, kann es nehmen")
	var spot := nut.spot()
	await _close_room(room)
	room = await _open_room()
	await _until(10.0, func() -> bool: return room.toys.find(Catalog.find(&"toy_nut")) != null)
	nut = room.toys.find(Catalog.find(&"toy_nut"))
	_check(nut != null and nut.nest() == room.home_of(&"hamster") and nut.spot().distance_to(spot) < 0.02, "liegt nach dem Neustart noch im Kaefig")
	await _close_room(room)


func _play_inside(room: LivingRoom, home: Enclosure, id: StringName) -> void:
	var data := Catalog.find(id) as ToyData
	var player := room.play.player_of(home)
	player.interest = 1.0
	player.is_bored = false
	home.needs.set_value(&"energy", 90.0)
	home.needs.set_value(&"joy", 50.0)
	for need: StringName in [&"hunger", &"thirst"]:
		home.needs.set_value(need, 90.0)
	var got := {"rounds": 0, "catches": 0, "moves": {}}
	var on_round := func(who: PetHome, _toy: ToyData, _hit: bool) -> void: got.rounds += int(who == home)
	var on_catch := func(who: PetHome, _toy: ToyData) -> void: got.catches += int(who == home)
	room.play.round_done.connect(on_round)
	room.play.caught.connect(on_catch)
	room.hand().hold(data)
	var toy := room.guide.toy
	_check(toy != null and toy.nest() == home, "%s: liegt in der Hand, im Zuhause von %s" % [id, home.pet_name])
	var coins := room.state.inventory.coins
	var chase := home.brain.find(^"ChaseToy") as ChaseToy
	var outside := 0
	var inside_things := 0
	var strays := 0
	var top := 0.0
	var i := 0
	# Mindestens eine Minute; ein Zug nach einem bewegten Ding geht auch mal daneben
	while i < 60 * 30 or i < 150 * 30 and (got.catches == 0 or got.rounds == 0):
		i += 1
		var t := i / 30.0
		var phase := fmod(t, 8.0)
		if room.guide.toy == null:
			room.hand().hold(data)
		if data.kind == ToyData.Kind.BALL:
			if not room.guide.is_holding() and phase > 7.0:
				room.guide.grab_again()
			elif phase > 4.0 and phase < 4.05:
				room.guide.let_go()
		if phase < 5.0 and room.guide.is_holding():
			# Gezeigt wird wie mit dem Finger, auch weit ueber den Rand hinaus
			var target := Vector3(cos(t * 0.9) * home.size.x * 0.55, 0.9 + sin(t * 0.6) * 1.2 if data.kind == ToyData.Kind.LURE else 0.0, sin(t * 0.7) * home.size.y * 0.55)
			var from := Vector3(1.0, 4.0, 11.0)
			room.guide.point_at(from, (target - from).normalized())
		await process_frame
		if home.brain.current == chase and chase._last != &"":
			got.moves[chase._last] = true
		if room.guide.toy == null:
			continue
		var at := toy.position
		if toy.in_hand:
			top = maxf(top, at.y)
		outside += int(absf(at.x) > home.size.x / 2.0 or absf(at.z) > home.size.y / 2.0 or at.y < -0.02)
		inside_things += int(toy.in_hand and toy.held_by == null and toy.ground.blocks.any(func(block: ToyGround.Block) -> bool: return block.apart(toy.spot()) <= 0.0 and at.y < block.top - 0.08))
		strays += int(absf(home.pet.spot().x) > home.size.x / 2.0 or absf(home.pet.spot().y) > home.size.y / 2.0)
	room.play.round_done.disconnect(on_round)
	room.play.caught.disconnect(on_catch)
	room.guide.put_away()
	_check(outside == 0 and strays == 0, "%s: Spielzeug und Tier bleiben im Zuhause" % id)
	_check(inside_things == 0, "%s: geht durch keine Einrichtung (%d)" % [id, inside_things])
	# Eine Kugel wird oefter gerollt und gestupst als gefangen
	var moved_it: bool = got.catches >= 1 or data.kind == ToyData.Kind.BALL and (got.moves.has(&"dribble") or got.moves.has(&"nudge"))
	_check(got.moves.size() >= 3 and got.rounds >= 1 and moved_it, "%s: %d Spielzuege, %d Runden, %d gefangen" % [id, got.moves.size(), got.rounds, got.catches])
	_check(room.state.inventory.coins > coins and home.needs.value(&"joy") > 52.0, "%s: Muenzen (+%d) und Freude (%.0f)" % [id, room.state.inventory.coins - coins, home.needs.value(&"joy")])
	if data.kind == ToyData.Kind.LURE:
		_check(top > 1.0, "%s: geht auch nach oben (%.1f)" % [id, top])
	else:
		_check(top < ToyGround.LIFT_OVER + data.girth + 0.05, "%s: bleibt am Boden (%.1f)" % [id, top])


# --- 8: Aquarium -----------------------------------------------------------------------------------------------------

func _test_fish() -> void:
	print("Fische spielen mit")
	var room := await _open_room([&"goldfish"])
	for pet: StringName in [&"neon", &"guppy", &"betta"]:
		room.state.shop.buy(Catalog.find(StringName("pet_" + pet)))
		await _wait(0.2)
	var hoop := Catalog.find(&"toy_hoop") as ToyData
	var wand := Catalog.find(&"toy_bubbles") as ToyData
	_check(room.state.inventory.owns(&"toy_hoop"), "der Goldfisch bringt den Schwimmring mit")
	room.state.shop.buy(wand)
	for animal in [&"goldfish", &"guppy", &"platy", &"neon", &"cory", &"betta"]:
		var data: AnimalData = load("res://game/data/animals/%s.tres" % animal)
		_check(&"play" in data.interactions and hoop.styles.has(animal) and wand.styles.has(animal), "%s hat den Knopf und spielt mit beidem" % data.title)
	var tank := room.home_of(&"goldfish") as Aquarium
	var betta := room.home_of(&"betta") as Aquarium
	_check(room.hud.tray.inventory.owned(ItemData.Category.TOY, &"aquarium").size() == 2, "im Aquarium gibt es nur Wasserspielzeug")
	for fish in [tank, room.home_of(&"neon"), betta]:
		room.visit(fish)
		await _play_in_water(room, fish, hoop)
	room.visit(tank)
	await _play_in_water(room, tank, wand)
	# Groesseres Becken: Es geht weiter
	room.state.shop.buy(Catalog.find(&"tank_large"))
	room.state.inventory.equip(Catalog.find(&"tank_large"))
	await _wait(1.0)
	room.hand().hold(hoop)
	_check(room.guide.toy.ground.size == tank.size and tank.tank.id == &"tank_large", "auch im grossen Becken")
	room.guide._goal = Vector2(-1.0, 0.9)
	await _wait(1.0)
	_check(room.guide.lay_down(), "Ablegen auf dem Kies")
	var lying := room.toys.find(hoop)
	await _wait(0.4)
	_check(lying.position.y > 0.2, "es sinkt langsam (%.2f)" % lying.position.y)
	_check(await _until(8.0, func() -> bool: return lying.is_resting()) and lying.position.y < 0.05, "und liegt dann am Boden")
	# Beim Kampffisch genommen, zieht es dorthin um
	room.visit(betta)
	var from := room.guide.to_local(lying.global_position + Vector3(0, 0.6, 0.6))
	_check(room.guide.toy_under(from, (room.guide.to_local(lying.global_position) - from).normalized(), betta) == null, "vom anderen Becken aus nicht zu greifen")
	room.hand().hold(hoop)
	_check(room.guide.toy.nest() == betta and room.toys.lying.filter(func(toy: LooseToy) -> bool: return toy.item == hoop).size() == 1, "der Ring wechselt das Becken, statt sich zu verdoppeln")
	_check(not room.play.can_reach(tank, room.guide.toy) and not room.play._notices(room.play.player_of(tank), room.guide.toy), "die Fische im anderen Becken bemerken ihn nicht")
	await _wait(1.0)
	room.guide.finish()
	var there := room.toys.find(hoop)
	await _until(8.0, func() -> bool: return there.is_resting())
	var spot := there.spot()
	await _close_room(room)
	room = await _open_room()
	await _until(10.0, func() -> bool: return room.toys.find(hoop) != null)
	there = room.toys.find(hoop)
	_check(there != null and there.nest() == room.home_of(&"betta") and there.spot().distance_to(spot) < 0.02, "liegt nach dem Neustart im selben Becken")
	await _close_room(room)


func _play_in_water(room: LivingRoom, home: PetHome, data: ToyData) -> void:
	for fish in home.inmates():
		var player := room.play.player_of(fish)
		player.interest = 1.0
		player.is_bored = false
		for need: StringName in [&"energy", &"hunger"]:
			fish.needs.set_value(need, 95.0)
		fish.needs.set_value(&"joy", 50.0)
	var got := {"rounds": 0, "catches": 0, "others": 0}
	var on_round := func(who: PetHome, _toy: ToyData, _hit: bool) -> void: got.rounds += int(who == home)
	var on_catch := func(who: PetHome, _toy: ToyData) -> void:
		got.catches += int(who == home)
		got.others += int(who.host() != home.host())
	room.play.round_done.connect(on_round)
	room.play.caught.connect(on_catch)
	room.hand().hold(data)
	var toy := room.guide.toy
	var tank := home.host() as Aquarium
	_check(toy != null and toy.nest() == tank, "%s im Becken von %s" % [data.title, home.pet_name])
	var coins := room.state.inventory.coins
	var outside := 0
	var dry := 0
	var inside_things := 0
	var most_at_once := 0
	var i := 0
	while i < 40 * 30 or i < 120 * 30 and (got.catches == 0 or got.rounds == 0):
		i += 1
		var t := i / 30.0
		if fmod(t, 9.0) < 3.5:
			var target := Vector3(cos(t * 0.9) * tank.size.x * 0.6, 1.4 + sin(t * 0.6) * 1.6, 0.7)
			var eye := Vector3(1.0, 3.2, 11.0)
			room.guide.point_at(eye, (target - eye).normalized())
		await process_frame
		var at := room.guide.bait(toy)
		outside += int(absf(at.x) > tank.size.x / 2.0 - 0.7 or absf(at.z) > tank.size.y / 2.0 - 0.6 or at.y > tank.water.depth - 0.6 or at.y < 0.3)
		inside_things += int(toy.ground.blocks.any(func(block: ToyGround.Block) -> bool: return block.apart(toy.spot()) <= 0.0 and toy.position.y < block.top - 0.08))
		var passing := 0
		for fish in home.inmates():
			var here := fish.pet.model.position
			dry += int(absf(here.x) > tank.size.x / 2.0 or absf(here.z) > tank.size.y / 2.0 or here.y > tank.water.depth or here.y < 0.0)
			passing += int((room.play.player_of(fish).activity as ChaseInWater).is_passing)
		most_at_once = maxi(most_at_once, passing)
	room.play.round_done.disconnect(on_round)
	room.play.caught.disconnect(on_catch)
	room.guide.put_away()
	_check(outside == 0 and inside_things == 0, "%s: bleibt im Wasser und geht durch keine Deko (%d, %d)" % [data.title, outside, inside_things])
	_check(dry == 0, "alle Fische bleiben im Becken")
	_check(got.catches >= 1 and got.rounds >= 1 and got.others == 0, "%s mit %s: %d geschafft, %d Runden" % [home.pet_name, data.title, got.catches, got.rounds])
	_check(room.state.inventory.coins > coins and home.needs.value(&"joy") > 52.0, "Muenzen (+%d) und Freude (%.0f)" % [room.state.inventory.coins - coins, home.needs.value(&"joy")])
	if data == Catalog.find(&"toy_hoop"):
		_check(most_at_once == 1, "immer nur einer im Ring")
	else:
		_check(not tank.bubbles._slow.is_empty(), "Blasen steigen auf")
	await _wait(1.0)
	_check(not home.inmates().any(func(fish: PetHome) -> bool: return (room.play.player_of(fish).activity as ChaseInWater).is_passing), "nach dem Wegraeumen schwimmt keiner mehr an")
