extends SceneTree
## Prueft die Grundlagen der groesseren Welt: Bereiche, Tueren, und dass ein Tier wirklich durch die Gartentuer laeuft.
##   godot --headless --fixed-fps 30 --path . --script res://tests/test_world.gd

const ROOM := "res://game/room/living_room.tscn"
## Vor der Gartentuer des Wohnzimmers und dahinter.
const HERE := Vector2(2.75, -4.7)
const THERE := Vector2(2.75, -7.0)

var _failed := 0
var _save := "user://test_w%d.json" % OS.get_process_id()


func _initialize() -> void:
	_test_map()
	await _test_walk()
	for ending: String in ["", ".bak", ".new"]:
		if FileAccess.file_exists(_save + ending):
			DirAccess.remove_absolute(_save + ending)
	print("ERGEBNIS: %s" % ("OK" if _failed == 0 else "%d Fehler" % _failed))
	quit(mini(_failed, 1))


func _check(ok: bool, what: String) -> void:
	print("  [%s] %s" % ["ok" if ok else "FEHLER", what])
	_failed += int(not ok)


func _garden(radius: float) -> RoomMap:
	return RoomMap.new(Vector2(24, 18), radius, Vector2(0, -15.1))


func _test_map() -> void:
	print("Bereiche und Tueren")
	var room := RoomMap.new(Vector2(15, 11), 0.42)
	var garden := _garden(0.42)
	var far := RoomMap.new(Vector2(8, 8), 0.42, Vector2(17, -15))
	garden.set_obstacles([[Vector2(2.75, -10), Vector2(4, 1), 0.0]])
	var door := Doorway.new(0, 1, HERE, THERE)
	var gate := Doorway.new(1, 2, Vector2(11.2, -15), Vector2(13.8, -15))
	var world := WorldMap.new([room, garden, far], [door, gate])
	_check(world.area_at(Vector2(1, 1)) == 0 and world.area_at(Vector2(0, -12)) == 1 and world.area_at(Vector2(18, -14)) == 2, "jeder Ort kennt seinen Bereich")
	_check(garden.is_free(Vector2(0, -20)) and not garden.is_free(Vector2(2.75, -10)) and not garden.is_free(Vector2.ZERO), "auch ein Bereich neben dem Ursprung rechnet richtig")
	var inside := true
	for i in 200:
		inside = inside and garden.is_free(garden.random_point())
	_check(inside, "zufaellige Orte liegen darin")
	var path := world.find_path(Vector2(-4, 2), Vector2(2.75, -14))
	_check(HERE in path and THERE in path and path[-1] == Vector2(2.75, -14), "der Weg in den Garten fuehrt durch die Tuer %s" % path)
	_check(world.find_path(Vector2(-4, 2), Vector2(18, -14)).size() >= 5, "und durch zwei Tueren weiter")
	_check(world.can_reach(Vector2.ZERO, Vector2(18, -14)), "alles erreichbar")
	_check(world.keep_inside(Vector2(2.9, -5.8)).distance_to(Vector2(2.9, -5.8)) < 0.001, "im Durchgang darf man sein")
	_check(world.keep_inside(Vector2(4.5, -5.6)).y > -5.3, "in der Wand nicht")
	door.is_open = false
	path = world.find_path(Vector2(-4, 2), Vector2(2.75, -14))
	_check(not THERE in path and world.area_at(path[-1]) == 0 and not world.can_reach(Vector2.ZERO, THERE), "ist die Tuer zu, bleibt es drinnen")
	_check(world.keep_inside(Vector2(2.75, -5.7)).y > -5.3, "und laeuft nicht hindurch")


func _test_walk() -> void:
	print("Der Fuchs geht durch die Tuer")
	var room: LivingRoom = load(ROOM).instantiate()
	room.get_node("State").save_path = _save
	room.asks_names = false
	root.add_child(room)
	for i in 3:
		await process_frame
	room.friends._next_in = 1e6
	var walker := room.pet.walker
	var door := Doorway.new(0, 1, HERE, THERE)
	var world := WorldMap.new([room.home.map, _garden(room.home.animal.walk_radius)], [door])
	room.brain.interrupt()
	room.brain.process_mode = Node.PROCESS_MODE_DISABLED
	room.pet.place(Vector2(0.5, 1.0), 0.0)
	walker.room = world
	for goal: Vector2 in [Vector2(-3, -15), Vector2(1.0, 0.8)]:
		var through := false
		var in_wall := false
		var step := 0.0
		var before := room.pet.spot()
		walker.go(goal)
		var frames := 0
		while walker.is_busy() and frames < 2400:
			await process_frame
			frames += 1
			var at := room.pet.spot()
			step = maxf(step, at.distance_to(before))
			before = at
			if at.y < -5.25 and at.y > -6.3:
				through = true
				in_wall = in_wall or absf(at.x - HERE.x) > 0.5
		_check(room.pet.spot().distance_to(goal) < 0.6, "%s in %.0f s erreicht" % [goal, frames / 30.0])
		_check(through and not in_wall and step < 0.12, "  durch die Tuer, nicht durch die Wand, ohne Sprung (%.2f m)" % step)
	door.is_open = false
	walker.go(Vector2(-3, -15))
	var outside := false
	for i in 900:
		await process_frame
		outside = outside or room.pet.spot().y < -5.25
	_check(not outside and not walker.is_busy(), "bei geschlossener Tuer bleibt er im Zimmer (%s)" % room.pet.spot())
	room.queue_free()
	await process_frame
