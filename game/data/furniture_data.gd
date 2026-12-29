class_name FurnitureData
extends ItemData
## Ein Moebelstueck: Gegenstand mit Stellflaeche.

## Ein sitzender Papagei samt Schopf, in seinen Metern und in denen des Wohnzimmers.
const HEADROOM := 1.05
const HEADROOM_IN_ROOM := 0.34

static var _heights: Dictionary[StringName, Vector2] = {}

## Stellflaeche in Metern (Breite, Tiefe) ohne Drehung.
@export var footprint := Vector2.ONE
## Liegt flach (Teppich): Das Tier geht darueber, und anderes darf darauf stehen.
@export var flat := false
## Schwimmt oben auf dem Wasser und stoesst nur an andere Schwimmpflanzen.
@export var floats := false
## Weich wie eine Wasserpflanze: Das Tier darf hindurch.
@export var soft := false
## Haengt an der Decke: Das Modell ist fuer den Boden darunter gebaut, die Seile von hooks bis zur Decke kommen im Spiel
## dazu. Darunter ist Platz fuer anderes.
@export var hangs := false
## Haken, an denen es haengt.
@export var hooks: Array[Vector3] = []
## Sitzplaetze fuer Voegel: Oberkante der Stange. Stangen laufen laengs X. Fuer Kletterer: der Weg hinauf, Stufe fuer Stufe.
@export var perches: Array[Vector3] = []
## Slalom: wo die Stangen laengs X stehen, in gleichem Abstand.
@export var poles := PackedFloat32Array()
## Die Sitzplaetze sind flach (Brett, Sofalehne): Die Zehen greifen nicht, und der Schwanz haengt nicht herab.
@export var perches_flat := false
## Feste Teile fuer Fliegende, etwa nur der Stamm eines Baums; leer = der ganze Umriss.
@export var solids: Array[AABB] = []
## Haengt an einer Wand: Rueckseite nach hinten (-Z), die Hoehe steckt im Modell. Der Platz darunter bleibt frei.
@export var mounted := false
## Aufgabe im Raum: bed, feeding, cage, im Gehege auch food_bowl, water, wheel, tunnel, toy; im Aquarium hide, arch, bubbler;
## in der Voliere swing;
## leer = nur Deko.
@export var role: StringName = &""
## Hat eine Aufgabe, darf aber trotzdem weggeraeumt werden.
@export var optional := false
## Liege- oder Standhoehe fuer das Tier darin.
@export var surface_height := 0.0
@export_group("Begehbar")
## Eingang vorn: So weit vor der Mitte liegt der Punkt vor der Tuer. 0 = keine Tuer. Ein Torbogen (arch) hat dahinter noch einen.
@export var entrance := 0.0
## Tunnel laengs X: So weit neben der Mitte liegen die Punkte vor beiden Oeffnungen. 0 = kein Tunnel.
@export var passage := 0.0
## Futterplatz und Trinkflasche: So weit vor der Mitte steht, wer davon frisst oder trinkt.
@export var use_from := 0.0
@export_group("Beschaeftigung")
## Auftritt des Tiers davor, etwa gnaw.
@export var play_clip: StringName = &""
## Hohe Troege: auf welcher Hoehe Futter oder Wasser liegt und wie gross es dort ist; (0, 0) = ein flacher Napf.
@export var fill := Vector2.ZERO
## Beweglicher Teil wie das Rad im Laufrad; heisst im aufgebauten Moebel "Part".
@export var part_model: PackedScene
@export var part_height := 0.0


## Wichtige Plaetze darf man verschieben, aber nicht wegraeumen.
func is_essential() -> bool:
	return role != &"" and not optional


## Von wo es benutzt wird, als [(rechts, vorn)] in seinen eigenen Richtungen; leer = von allen Seiten oder gar nicht.
func use_points() -> Array[Vector2]:
	if role == &"arch":
		return [Vector2(0, entrance), Vector2(0, -entrance)]
	if entrance > 0.0:
		return [Vector2(0, entrance)]
	if passage > 0.0:
		return [Vector2(passage, 0), Vector2(-passage, 0)]
	if use_from > 0.0:
		return [Vector2(0, use_from)]
	if role == &"cage":
		# Von vorn schaut das Kind hinein
		return [Vector2(0, footprint.y / 2.0 + 0.4)]
	return []


## Feste Teile fuer Fliegende; bounds = der ganze Umriss.
func solid_parts(bounds: AABB) -> Array[AABB]:
	if not solids.is_empty():
		return solids
	return [bounds]


## Haengt an Decke oder Wand, ohne den Boden zu beruehren.
func is_up() -> bool:
	return hangs or mounted


## Platz, den es nach oben und unten braucht: (unten, oben). Haengendes reicht bis zur Decke, und wo ein Vogel sitzen
## kann, braucht er Luft ueber dem Kopf.
func heights() -> Vector2:
	if not _heights.has(id):
		var node := PropLook.create(model)
		var box := PropLook.bounds(node)
		node.free()
		var top := INF if hangs else box.end.y
		for solid in solids:
			top = maxf(top, solid.end.y)
		for perch in perches:
			top = maxf(top, perch.y + (HEADROOM_IN_ROOM if habitat == &"living_room" or role == &"aviary" else HEADROOM))
		_heights[id] = Vector2(box.position.y if is_up() else 0.0, top)
	return _heights[id]


## Modell samt beweglichem Teil.
func build() -> Node3D:
	if hangs:
		return HangingPiece.create(self)
	var node := PropLook.create(model)
	if part_model != null:
		var part := PropLook.create(part_model)
		part.name = "Part"
		part.position.y = part_height
		node.add_child(part)
	return node
