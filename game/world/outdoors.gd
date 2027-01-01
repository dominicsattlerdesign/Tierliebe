class_name Outdoors
extends Node
## Verbindet Wohnzimmer und Garten: welcher Bereich gerade zu sehen ist, welche Tiere wo sind, und die Kamerafahrt durch
## die Gartentuer. Gezeichnet wird immer nur einer der beiden Bereiche; das andere laeuft unsichtbar weiter.

## Ein anderer Bereich ist zu sehen.
signal changed(is_shown: bool)
## Das besuchte Tier ist angekommen, wo das Kind es hinhaben wollte.
signal arrived(home: PetHome)
signal said(text: String)

const SKY := Color("a9d9ee")
## Kamera auf halbem Weg: genau in der Tuer, Blick in den Garten: [Ort, Neigung, Drehung, Abstand].
const IN_THE_DOOR := [Vector3(2.75, 1.25, -9.4), deg_to_rad(-4.0), 0.0, 3.6]
## So weit sieht man ein Tier von beiden Seiten in der Tuer.
const SEEN_FROM_ROOM := -7.9
const SEEN_FROM_GARDEN := -4.3
const WALL := -5.42

var garden := Garden.new()
var door: SwingDoor
var rig: FollowCamera
var shell: RoomShell
var environment: Environment
## Alle Tiere und das, das man gerade besucht.
var homes: Array[PetHome] = []
var visited: PetHome
var visit: Callable
## Das Kind ist mitten in etwas; dann springt die Ansicht nicht weg.
var is_busy: Callable = func() -> bool: return false

## Der Garten ist zu sehen oder die Kamera ist auf dem Weg dorthin.
var is_shown := false

## Der Teil des Gartens, um den die Kamera gerade kreist: der ganze oder die Weide.
var _part: Node3D
var _indoor_sky := Color.WHITE
## Was wirklich gezeichnet wird; wechselt in der Mitte der Fahrt.
var _drawn := false
## Teile des Wohnzimmers, die draussen wegfallen, und je Gehege, was davon sichtbar war.
var _hidden: Array[Node3D] = []


func setup() -> void:
	name = "Outdoors"
	add_child(garden)
	garden.visible = false
	garden.butterflies.pets = func() -> Array[Vector3]:
		var out: Array[Vector3] = []
		for home in homes:
			if home.is_outside():
				out.append(home.pet.model.global_position)
		return out
	_indoor_sky = environment.background_color
	rig.camera.far = 90.0
	# Erst wenn das Zimmer steht. Ohne Bild (Pruefungen) laedt der Garten, sobald ihn jemand betritt
	if DisplayServer.get_name() != "headless":
		(Engine.get_main_loop() as SceneTree).create_timer(2.5).timeout.connect(func() -> void:
			if is_instance_valid(garden) and not garden.is_built():
				garden.fetch())


## Ein Tier zieht ein, das hinaus darf.
func add(home: PetHome, living_room: Furnishing) -> void:
	if not home.animal.goes_out:
		return
	var outing := Outing.new(home, garden, living_room, door)
	outing.is_quiet = func() -> bool: return is_busy.call() and home == visited
	outing.is_unseen = func() -> bool: return _drawn != home.is_outside() and not rig.is_gliding()
	outing.others = func() -> Array[PetHome]: return homes
	outing.moved.connect(_on_moved.bind(home))
	outing.said.connect(func(text: String) -> void:
		said.emit(text)
		if home == visited:
			_follow(home))
	outing.led_changed.connect(func() -> void:
		if home == visited:
			_aim())
	home.add_child(outing)


## Der Knopf und die Tuer: hinaus oder hinein, das besuchte Tier kommt mit.
func go(out: bool) -> void:
	if out and visited.outing == null:
		# Wer auf seiner Weide steht, kommt nicht mit
		var outside := homes.filter(func(home: PetHome) -> bool: return home.is_outside() and not home.outing.is_fenced)
		visit.call(outside[0] if not outside.is_empty() else homes[0])
	elif not out and visited.outing != null and visited.outing.is_fenced:
		# Ein Pony geht nicht ins Haus; dort besucht man jemand anderen
		var indoors := homes.filter(func(home: PetHome) -> bool: return not home.is_outside())
		visit.call(indoors[0] if not indoors.is_empty() else homes[0])
	show(out)
	if visited.outing == null or visited.outing.wants_out == out and visited.is_outside() == out:
		return
	if visited.care.is_fast_asleep():
		said.emit("%s schläft gerade und bleibt noch %s." % [visited.pet_name, "im Haus" if out else "im Garten"])
		return
	visited.outing.send(out)


## Zeigt den Bereich, in dem ein Tier ist.
func look_for(home: PetHome) -> void:
	visited = home
	_follow(home)


## Nach dem Einrichten: Ist das Tier hier oder auf dem Weg hierher, bleibt die Ansicht.
func look_again(home: PetHome) -> void:
	if is_with(home) or home.outing == null or home.outing.wants_out == is_shown:
		_aim()
	else:
		_follow(home)


## Ist das besuchte Tier in dem Bereich, den man gerade sieht?
func is_with(home: PetHome) -> bool:
	return home.is_outside() == is_shown


func show(out: bool) -> void:
	if out == is_shown:
		return
	is_shown = out
	if out and not garden.is_built():
		garden.build(door)
	_part = _part_of(visited) if out else null
	rig.change_place(_part, _view_of(_part) if out else rig.room_view, IN_THE_DOOR)
	if out and visited is Enclosure:
		# Kleine Tiere sieht man sonst kaum
		rig.zoom(0.72)
	_aim()
	changed.emit(out)


## Zum Einrichten der eigenen Ecke, auch wenn das Tier gerade nicht darin ist.
func show_corner(home: PetHome) -> void:
	show(false)
	if home.is_enclosure():
		rig.enter(home)


func _follow(home: PetHome) -> void:
	show(home.is_outside())
	_aim()


## Wo im Garten dieses Tier zu sehen ist.
func _part_of(home: PetHome) -> Node3D:
	return garden.paddock if home != null and home.outing != null and home.outing.is_fenced and not (home.outing.is_led and not home.outing.covers(home.pet.model.global_position)) else garden


func _view_of(part: Node3D) -> CameraView:
	return Garden.PADDOCK.view if part == garden.paddock else Garden.HABITAT.view


## Zeigt den Teil des Gartens, in den dieses Moebel gehoert.
func show_part_for(data: FurnitureData) -> void:
	if is_shown:
		_turn_to(garden.paddock if data.made_for == Garden.PADDOCK.id else garden)


func _turn_to(part: Node3D) -> void:
	if part != _part:
		_part = part
		rig.change_place(part, _view_of(part), [])


## Richtet die Kamera auf das besuchte Tier: in seiner Ecke auf die Ecke, sonst auf das Tier selbst.
func _aim() -> void:
	if visited == null:
		return
	if is_shown:
		_turn_to(_part_of(visited))
	if not is_shown and visited.is_enclosure() and not (visited.outing != null and visited.is_away()):
		rig.enter(visited)
	else:
		rig.leave()
		rig.target = visited.pet.model


func _on_moved(home: PetHome) -> void:
	if home != visited:
		return
	# Hat das Kind es inzwischen wieder zurueckgerufen, bleibt die Ansicht, wo sie ist
	if home.outing.is_on_its_way():
		return
	if not is_busy.call():
		_follow(home)
	if not (home is Enclosure and home.is_away() and not home.is_outside()):
		arrived.emit(home)


func _process(_delta: float) -> void:
	if not garden.is_built() and garden.is_loaded():
		garden.build(door)
	var on_the_way := rig.is_gliding() and _drawn != is_shown
	if on_the_way:
		door.hold(self)
		# Genau, wenn die Kamera die Wand durchquert
		if rig.camera.global_position.z < WALL if is_shown else rig.camera.global_position.z > WALL and rig.glided() > 0.3:
			_draw(is_shown)
	elif _drawn != is_shown:
		_draw(is_shown)
	if not rig.is_gliding() or _drawn == is_shown and rig.glided() > 0.7:
		door.release(self)
	for home in homes:
		var z := home.pet.model.global_position.z
		var in_door := not door.is_shut()
		var seen := home.is_outside() or in_door and z < SEEN_FROM_GARDEN if _drawn else not home.is_outside() or in_door and z > SEEN_FROM_ROOM
		if home.outing != null:
			home.pet.visible = seen
			home.effects.visible = seen
		if home is Enclosure:
			home.visible = (not _drawn or home.outing != null and seen) and not (home as Enclosure).steps_aside


func _draw(out: bool) -> void:
	_drawn = out
	garden.visible = out
	shell.visible = not out
	environment.background_color = SKY if out else _indoor_sky
	homes[0].toys.lying.map(show_toy)
	if not out:
		for part in _hidden:
			if is_instance_valid(part):
				part.visible = true
		_hidden.clear()
		return
	for home in homes:
		if not home is Enclosure and home.outing == null:
			# Wer bei jemandem im Becken wohnt, verschwindet mit dem Becken
			continue
		for part in [home.furnishing, home.feeding] if not home is Enclosure else home.get_children() if home.outing != null else []:
			if part is Node3D and part.visible and not part in [home.pet, home.effects, home.outing.mirror, home.outing.feeding]:
				part.visible = false
				_hidden.append(part)


## Spielzeug liegt in dem einen oder dem anderen Bereich.
func show_toy(toy: LooseToy) -> void:
	if toy.nest() == null and not toy.in_hand and not homes.is_empty():
		toy.visible = (toy.ground == homes[0].toys.garden) == _drawn


## Zeigt dieser Strahl der Welt auf die Gartentuer?
func door_hit(from: Vector3, direction: Vector3) -> bool:
	var hit: Variant = Plane(Vector3.BACK, Vector3(0, 0, -6.0 if is_shown else -5.45)).intersects_ray(from, direction)
	return hit != null and absf((hit as Vector3).x - Garden.HERE.x) < 1.1 and (hit as Vector3).y > 0.0 and (hit as Vector3).y < 2.75
