extends SceneTree
## Prueft die Freundschaften der Tiere untereinander: Werte, Stufen, Begegnungen, Sicherheit, Anzeige, Spielstand.
##   godot --headless --fixed-fps 30 --path . --script res://tests/test_friends.gd [-- 1|2|3|4]
## Die Teile koennen gleichzeitig laufen.

const PETS: Array[StringName] = [&"pet_hamster", &"pet_goldfish", &"pet_parrot"]

var _failed := 0
var _save := "user://test_f%d.json" % OS.get_process_id()


func _initialize() -> void:
	seed(6)
	var part := OS.get_cmdline_user_args()
	var all := part.is_empty()
	if all or "1" in part:
		_test_book()
		_test_meetings_data()
		await _test_panel()
		await _test_saving()
	if all or "2" in part:
		await _test_every_pair(0)
		await _test_new_animal()
	if all or "3" in part:
		await _test_every_pair(3)
		await _test_interrupted()
	if all or "4" in part:
		await _test_on_their_own()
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


func _until(limit: float, done: Callable) -> bool:
	var frames := int(limit * 30.0)
	while frames > 0 and not done.call():
		await process_frame
		frames -= 1
	return done.call()


func _wait(seconds: float) -> void:
	for i in int(seconds * 30.0):
		await process_frame


func _open_room() -> LivingRoom:
	var room: LivingRoom = load("res://game/room/living_room.tscn").instantiate()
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


## Alle vier Tiere, munter, am Abend (da ist auch der Hamster wach).
func _open_with_all() -> LivingRoom:
	_clean()
	var room := await _open_room()
	room.state.inventory.earn(9000)
	for pet in PETS:
		room.state.shop.buy(Catalog.find(pet))
	_wake(room)
	return room


func _wake(room: LivingRoom) -> void:
	for home in room.homes:
		home.world.hour = func() -> float: return 19.0
		for need in home.needs.list:
			home.needs.set_value(need.id, 88.0)


func _test_book() -> void:
	print("Beziehungen")
	var book := Relationships.new()
	var told := []
	book.stage_reached.connect(func(a: StringName, b: StringName, stage: int) -> void: told.append([a, b, stage]))
	for animal: StringName in [&"cat", &"ant", &"bee", &"dog"]:
		book.join(animal)
	book.join(&"cat")
	_check(book.pairs().size() == 6 and book.of(&"ant").size() == 3, "vier Tiere ergeben sechs Paare, jedes Tier kennt drei andere")
	_check(book.between(&"cat", &"ant") == book.between(&"ant", &"cat"), "die Reihenfolge ist egal")
	book.met(&"cat", &"ant", 4.0, 1000.0)
	var pair := book.between(&"ant", &"cat")
	_check(pair.a == &"ant" and pair.b == &"cat" and pair.value == 4.0 and pair.good_meetings == 1 and pair.last_met == 1000.0, "IDs, Wert, Zeitpunkt und Anzahl stehen im Eintrag")
	_check(book.pairs().filter(func(other: Relationships.Pair) -> bool: return other.value > 0.0).size() == 1, "die anderen Paare bleiben unberuehrt")
	for i in 60:
		book.met(&"cat", &"ant", 4.0)
	_check(pair.value == 100.0 and pair.stage() == Relationships.Stage.FRIENDS, "hoechstens 100")
	_check(told.map(func(entry: Array) -> int: return entry[2]) == [1, 2, 3, 4], "alle Stufen der Reihe nach, jede einmal")
	_check(Relationships.STAGE_NAMES == (["Unbekannt", "Neugierig", "Bekannt", "Vertraut", "Gute Freunde"] as Array[String]), "die fuenf Stufen heissen richtig")
	book.met(&"cat", &"ant", -5.0)
	book.met(&"cat", &"ant", NAN)
	book.met(&"cat", &"cat", 5.0)
	_check(pair.value == 100.0, "Unsinn aendert nichts")
	var copy := Relationships.new()
	copy.from_save(JSON.parse_string(JSON.stringify(book.to_save())))
	copy.join(&"ant")
	copy.join(&"cat")
	_check(copy.pairs().size() == 1 and copy.between(&"ant", &"cat").value == 100.0 and copy.between(&"ant", &"cat").good_meetings == pair.good_meetings, "gespeichert und geladen, auch wenn Tiere erst spaeter dazukommen")
	copy.from_save({"pairs": [3, {}, {"a": "x"}, {"a": "x", "b": "x"}, {"a": "ant", "b": "cat", "value": "kaputt"}, {"a": "p", "b": "q", "value": 900}]})
	_check(copy.between(&"p", &"q").value == 100.0, "ein beschaedigter Spielstand stuerzt nicht ab")


func _test_meetings_data() -> void:
	print("Begegnungen")
	var animals: Array[StringName] = [&"arctic_fox", &"hamster", &"goldfish", &"parrot"]
	for i in 4:
		for k in range(i + 1, 4):
			for value: float in [0.0, 60.0]:
				var found := MeetingData.for_pair(animals[i], animals[k], value)
				_check(not found.is_empty() and found[0].suits(animals[i], animals[k]) == 3, "%s + %s bei %d: eigene Begegnung (%s)" % [animals[i], animals[k], value, found.map(func(data: MeetingData) -> StringName: return data.id)])
	_check(not MeetingData.for_pair(&"turtle", &"parrot", 0.0).is_empty(), "auch fuer ein ganz neues Tier gibt es eine")
	for data in MeetingData.all():
		for steps in [data.steps_a, data.steps_b]:
			_check("meet" in steps and steps.find("go") < steps.find("meet") and steps.all(func(step: String) -> bool: return step.get_slice(":", 0) in ["go", "look", "meet", "wait", "mood", "clip", "sit"]), "%s: Schritte stimmen" % data.id)


func _test_panel() -> void:
	print("Anzeige")
	_clean()
	var room := await _open_room()
	var panel := room.hud.friends
	_check(room.hud._hint_box.visible and room.hud._hint_box.size.x > 300.0 and room.hud._hint_box.size.y < 70.0, "die Begruessung steht in einer Zeile (%s)" % room.hud._hint_box.size)
	room.hud._open_friends()
	_check(panel.visible and panel._cards.get_child_count() == 1, "allein: ein freundlicher Hinweis")
	panel.close()
	await _close_room(room)
	room = await _open_with_all()
	panel = room.hud.friends
	room.visit(room.home_of(&"parrot"))
	room.friends.relationships.met(&"parrot", &"hamster", 55.0)
	room.hud._open_friends()
	await process_frame
	_check(panel.shown == &"parrot" and panel._cards.get_child_count() == 3 and panel._chooser.get_child_count() == 4, "beim Papagei: drei andere, vier Bilder zum Wechseln")
	var texts := panel._cards.get_child(0).find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
	_check(room.home_of(&"hamster").pet_name in texts and "55 / 100" in texts and "Vertraut" in texts, "Name, Wert und Stufe stehen da (%s)" % [texts])
	_check(panel._cards.get_children().all(func(card: Control) -> bool: return card.find_children("*", "TextureRect", true, false)[0].texture != null), "jedes mit Bild")
	room.friends.relationships.met(&"parrot", &"hamster", 30.0)
	texts = panel._cards.get_child(0).find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
	_check("Gute Freunde" in texts and "85 / 100" in texts, "aendert sich sofort mit")
	var screen := root.get_visible_rect()
	panel.close()
	room.hud.say("Blubb tanzt im Wasser, und Flocke huepft vor dem Aquarium, und alle anderen schauen dabei zu.")
	await process_frame
	await process_frame
	_check(not room.hud._side.get_children().any(func(child: Control) -> bool: return child.get_global_rect().intersects(room.hud._hint_box.get_global_rect())), "auch lange Saetze laufen nicht unter die Knoepfe")
	_check(room.hud._side.get_children().all(func(child: Control) -> bool: return screen.encloses(child.get_global_rect())) and not room.hud._side.get_children().any(func(child: Control) -> bool: return child.get_global_rect().intersects(room.hud._care_bar.get_global_rect())), "die Knoepfe am Rand verdecken nichts")
	await _close_room(room)


func _test_saving() -> void:
	print("Spielstand")
	var room := await _open_with_all()
	var book := room.friends.relationships
	var i := 1.0
	for pair in book.pairs():
		book.met(pair.a, pair.b, i * 13.0)
		i += 1.0
	var before := book.pairs().map(func(pair: Relationships.Pair) -> Dictionary: return pair.to_save())
	await _wait(2.0)
	_check(JSON.stringify(SaveFile.read(_save)).contains("good_meetings"), "wird von selbst gespeichert")
	await _close_room(room)
	room = await _open_room()
	var after := room.friends.relationships.pairs().map(func(pair: Relationships.Pair) -> Dictionary: return pair.to_save())
	_check(after.size() == 6 and after.all(func(pair: Dictionary) -> bool: return before.any(func(old: Dictionary) -> bool: return old.a == pair.a and old.b == pair.b and is_equal_approx(old.value, pair.value) and old.good_meetings == pair.good_meetings and absf(old.last_met - pair.last_met) < 1.0)), "alle sechs Paare sind nach dem Neustart gleich, jedes mit eigenem Wert")
	await _close_room(room)


## Bleibt jedes Tier in seinem Zuhause? Gibt zurueck, wie weit eines draussen war.
func _outside(room: LivingRoom) -> float:
	var worst := 0.0
	for home in room.homes:
		var at := home.pet.model.position
		var edge := maxf(absf(at.x) - home.size.x / 2.0, absf(at.z) - home.size.y / 2.0)
		if home is Aviary:
			edge = maxf(edge, at.y - (home as Aviary).height)
		elif home is Aquarium:
			edge = maxf(edge, at.y - ((home.map as WaterMap).depth))
		worst = maxf(worst, edge)
		if not (home if home.is_enclosure() else room).is_ancestor_of(home.pet.model) or home.is_enclosure() != (home.pet.get_parent() == home):
			worst = INF
	# Und der Fuchs steht nie in einem Gehege
	for home in room.homes:
		if home is Enclosure:
			var piece := (home as Enclosure).piece_in_room()
			var local := (room.pet.spot() - piece.spot).rotated(piece.yaw).abs() - piece.data.footprint / 2.0
			if local.x < 0.0 and local.y < 0.0:
				worst = maxf(worst, minf(-local.x, -local.y))
	return worst


func _test_every_pair(from: int) -> void:
	print("Jedes Paar, %d bis %d" % [from + 1, from + 3])
	var room := await _open_with_all()
	room.friends._next_in = 1e6
	await _wait(2.0)
	for pair: Relationships.Pair in room.friends.relationships.pairs().slice(from, from + 3):
		for value: float in [0.0, 60.0]:
			_wake(room)
			pair.value = value
			var count := pair.good_meetings
			var hindered := room.friends.bring_together(pair.a, pair.b)
			var meeting := room.friends.current
			if hindered != "" or meeting == null:
				_check(false, "%s + %s: %s" % [pair.a, pair.b, hindered])
				continue
			var result := []
			meeting.ended.connect(func(good: bool) -> void: result.append(good))
			var clips := [{}, {}]
			var seen := [0.0, 0.0]
			var worst := [0.0]
			var ends := [meeting.a, meeting.b]
			var facing := [INF, INF]
			await _until(80.0, func() -> bool:
				for i in 2:
					var home: PetHome = ends[i]
					clips[i][home.pet.life.player.current_animation] = true
					# Wer nicht im Bild ist, dreht den Kopf nicht wirklich (Pet.is_in_view)
					var gaze := (home.brain.find(^"Meet") as Meet).gaze
					seen[i] = maxf(seen[i], gaze.amount if gaze.active else float(gaze.is_watching()))
					if meeting.are_both_here():
						var to := home.to_local(meeting.partner(home).pet.model.global_position)
						facing[i] = minf(facing[i], absf(angle_difference(home.pet.model.rotation.y, atan2(to.x - home.pet.model.position.x, to.z - home.pet.model.position.z))))
				worst[0] = maxf(worst[0], _outside(room))
				return not result.is_empty())
			_check(result == [true] and pair.good_meetings == count + 1 and pair.value > value, "%s bei %d: gelungen, +%.1f in %.0f s" % [meeting.data.id, value, pair.value - value, meeting.seconds])
			_check(minf(seen[0], seen[1]) > 0.8, "  beide schauen einander an")
			_check(maxf(facing[0], facing[1]) < 1.65, "  und wenden sich einander zu (%.1f, %.1f)" % facing)
			for i in 2:
				var wanted: Array = meeting.steps_of(ends[i]).filter(func(step: String) -> bool: return step.begins_with("clip:"))
				_check(wanted.all(func(step: String) -> bool: return Array(step.trim_prefix("clip:").split("|")).any(func(clip: String) -> bool: return clips[i].has(clip) or clips[i].has(StringName(clip)))), "  %s zeigt: %s" % [ends[i].pet_name, wanted])
			_check(worst[0] < 0.05, "  jedes bleibt in seinem Zuhause (%.2f)" % worst[0])
			await _wait(0.5)
	await _close_room(room)


## Ein erfundenes Tier (ein zweiter Hamster unter anderer ID) wird ohne neuen Code aufgenommen.
func _test_new_animal() -> void:
	print("Neues Tier")
	var room := await _open_with_all()
	room.friends._next_in = 1e6
	var hamster := room.home_of(&"hamster")
	hamster.animal = hamster.animal.duplicate()
	hamster.animal.id = &"turtle"
	hamster.profile = room.state.book.add(&"turtle", "Schildi")
	room.friends.relationships.join(&"turtle")
	_check(room.friends.relationships.of(&"turtle").size() == 4, "es bekommt mit jedem einen Eintrag")
	_wake(room)
	await _wait(1.0)
	_check(room.friends.bring_together(&"turtle", &"arctic_fox") == "" and room.friends.current.data.id in [&"any_look"], "und trifft den Fuchs mit der allgemeinen Begegnung")
	_check(await _until(80.0, func() -> bool: return room.friends.relationships.between(&"turtle", &"arctic_fox").good_meetings == 1), "die auch gelingt")
	await _close_room(room)


func _test_on_their_own() -> void:
	print("Von selbst")
	var room := await _open_with_all()
	var met := {}
	var log := []
	room.friends.finished.connect(func(meeting: Meeting, good: bool) -> void:
		if good:
			met[meeting.a.animal.id] = true
			met[meeting.b.animal.id] = true
		log.append("%s %s" % [meeting.data.id, "gut" if good else "abgebrochen"]))
	var worst := 0.0
	var busy := 0
	var minutes := 13.0
	for i in int(minutes * 60.0 * 5.0):
		for k in 6:
			await process_frame
		worst = maxf(worst, _outside(room))
		busy += int(room.friends.current != null)
		if i % 300 == 0:
			_wake(room)
	var good := log.filter(func(entry: String) -> bool: return entry.ends_with("gut")).size()
	print("    ", log)
	_check(good >= 5, "in %d Minuten %d Begegnungen ohne Zutun" % [minutes, good])
	_check(good <= 14 and busy / (minutes * 300.0) < 0.45, "aber nicht aufdringlich (%.0f %% der Zeit)" % (busy / (minutes * 3.0)))
	_check(met.size() == 4, "jedes Tier war dabei")
	_check(worst < 0.05, "keins war je ausserhalb seines Zuhauses (%.2f)" % worst)
	_check(room.friends.relationships.pairs().all(func(pair: Relationships.Pair) -> bool: return pair.value < 30.0), "Freundschaft waechst langsam")
	await _close_room(room)


func _test_interrupted() -> void:
	print("Unterbrechen")
	var room := await _open_with_all()
	room.friends._next_in = 1e6
	await _wait(1.0)
	var parrot := room.home_of(&"parrot")
	var pair := room.friends.relationships.between(&"parrot", &"arctic_fox")
	room.friends.bring_together(&"parrot", &"arctic_fox")
	await _wait(1.5)
	room.care.send_to_bed()
	_check(await _until(6.0, func() -> bool: return room.friends.current == null), "das Kind geht vor: Die Begegnung endet")
	_check(pair.good_meetings == 0 and pair.value == 0.0, "und zaehlt nicht")
	_check(await _until(12.0, func() -> bool: return not parrot.brain.is_doing(^"Meet")), "der Papagei macht etwas anderes")
	_check(await _until(20.0, func() -> bool: return room.pet.life.posture == &"sleep"), "der Fuchs geht schlafen")
	_check(room.friends.bring_together(&"parrot", &"arctic_fox") != "" and room.friends.current == null, "wer schlaeft, wird nicht gestoert")
	_check(not room.friends.is_free(room.home), "und auch von selbst nicht")
	# Aufhorchen
	room.friends._listened.clear()
	pair.value = 90.0
	var other := room.friends.relationships.between(&"parrot", &"hamster")
	other.value = 100.0
	var hamster := room.home_of(&"hamster")
	hamster.brain.interrupt()
	var turned := false
	for i in 12:
		room.friends._listened.clear()
		room.friends.heard(parrot, "chirp_song_1")
		await _wait(1.5)
		var gaze := (hamster.brain.find(^"Meet") as Meet).gaze
		turned = turned or (gaze.amount > 0.3 if gaze.active else gaze.is_watching())
	_check(turned, "der Hamster schaut auf, wenn sein Freund zwitschert")
	await _close_room(room)
