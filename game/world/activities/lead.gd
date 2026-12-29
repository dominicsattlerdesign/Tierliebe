class_name Lead
extends OutdoorActivity
## Das Kind fuehrt das Tier am Strick aus seiner Weide auf einem festen Weg durch den Garten und wieder zurueck. Wohin es
## geht, bestimmt der Finger (pull_to); laesst er los, bleibt das Tier stehen und schaut sich um. Nach Hause bringt es sich
## immer selbst, auch wenn etwas dazwischenkommt: Allein bleibt es draussen nie.
##
## Der Weg ist ein WalkPath; ein Reiter koennte spaeter denselben benutzen.

## Es geht los: Das Tor ist offen und der Weg leuchtet.
signal set_off
## Wieder daheim; whole = die ganze Runde ist geschafft.
signal came_back(whole: bool)
signal reached(station: int)

enum Stage { NONE, FETCH, WAY, HOME }

## Vor und hinter dem Tor, von der Gartenmitte aus.
const INSIDE := GardenLayout.GATE + Vector2(0, -1.25)
const OUTSIDE := GardenLayout.LEAD[0]
## So weit voraus darf der Strick ziehen (Meter auf dem Weg), ab da trabt es.
const REACH := 3.4
const TROT_FROM := 2.1
const NEAR := 0.45
const AGAIN := 0.35
## Dort leuchtet es, als Teil des Weges.
const STATIONS := [0.27, 0.52, 0.78]
## Nahe genug am Ende: Die Runde ist geschafft.
const DONE := 0.7

var stage := Stage.NONE
## GardenLayout.LEAD, um alles herum, was das Kind darauf gestellt hat.
var path: WalkPath
## So weit sind sie auf dem Weg.
var along := 0.0
var rope: LeadRope
var trail: LeadTrail

var _asked := false
var _pull := Vector3.INF
var _wants_home := false
var _garden_map: RoomMap
var _next_station := 0


func _init() -> void:
	likes = 0.0


func wish() -> float:
	return 0.0


func can_be_interrupted() -> bool:
	return stage == Stage.NONE


func ask() -> void:
	_asked = true


## Haengt es gerade am Strick?
func is_on() -> bool:
	return stage != Stage.NONE


## Kann das Kind es gerade fuehren?
func is_on_the_way() -> bool:
	return stage == Stage.WAY


## Dorthin zieht das Kind, als Ort der Welt.
func pull_to(at: Vector3) -> void:
	_pull = at


func let_go() -> void:
	_pull = Vector3.INF


func go_home() -> void:
	_wants_home = true


## Was dem Spaziergang im Weg steht; leer = nichts.
func hindrance() -> String:
	_read_garden()
	var middle := Vector2(Garden.CENTER.x, Garden.CENTER.z)
	if not outing.map.is_free(INSIDE + middle) or not outing.map.connects(pet.spot(), INSIDE + middle):
		return "Das Tor ist zugestellt. Räum davor erst etwas weg."
	if not _garden_map.is_free(OUTSIDE + middle) or not _lay_path():
		return "Im Garten ist der Weg zugestellt. Räum dort erst etwas weg."
	return ""


func _read_garden() -> void:
	_garden_map = RoomMap.new(GardenLayout.SIZE, pet.animal.walk_radius, Vector2(Garden.CENTER.x, Garden.CENTER.z))
	var meadow := outing.garden.furnishing
	var main := Rect2(-meadow.room_size / 2.0, meadow.room_size)
	_garden_map.set_obstacles(meadow.obstacles().filter(func(box: Array) -> bool: return main.has_point(box[0])) \
			.map(func(box: Array) -> Array: return [box[0] + Vector2(Garden.CENTER.x, Garden.CENTER.z)] + box.slice(1)))


## Legt den Weg; false = irgendwo ist kein Durchkommen.
func _lay_path() -> bool:
	var plan := WalkPath.new(GardenLayout.LEAD, Vector2(Garden.CENTER.x, Garden.CENTER.z))
	var spots: PackedVector2Array = []
	var was_blocked := false
	for i in ceili(plan.length / 0.5) + 1:
		var at := plan.at(i * 0.5)
		if not _garden_map.is_free(at):
			was_blocked = true
			continue
		if was_blocked and not spots.is_empty():
			if not _garden_map.connects(spots[-1], at):
				return false
			spots.append_array(_garden_map.find_path(spots[-1], at))
		else:
			spots.append(at)
		was_blocked = false
	path = WalkPath.new(spots)
	return path.length > plan.length * 0.6


func run() -> void:
	if not _asked or outing.home.is_away() and not outing.is_outside:
		return
	_asked = false
	var middle := Vector2(Garden.CENTER.x, Garden.CENTER.z)
	_wants_home = false
	_pull = Vector3.INF
	_next_station = 0
	along = 0.0
	if hindrance() != "":
		return
	stage = Stage.FETCH
	outing.is_led = true
	rope = LeadRope.new(pet)
	outing.home.add_child(rope)
	outing.home.effects.sparkle(&"star", pet.head_position() + Vector3.UP * 0.2, 5)
	pet.react(&"happy", 6.0)
	var gate := outing.garden.gate
	var whole := false
	if await walk_to(INSIDE + middle, 0.0, true, true) and not _wants_home:
		pet.walker.room = WorldMap.new([outing.map, _garden_map] as Array[RoomMap], [Doorway.new(0, 1, INSIDE + middle, OUTSIDE + middle)] as Array[Doorway])
		gate.hold(self)
		while not gate.is_open():
			await brain.ticked
		await _bring(OUTSIDE + middle, true)
		gate.release(self)
		trail = LeadTrail.new(path, STATIONS)
		outing.home.add_child(trail)
		outing.led_changed.emit()
		stage = Stage.WAY
		set_off.emit()
		whole = await _around()
		trail.queue_free()
		stage = Stage.HOME
		_pull = Vector3.INF
		await _bring(OUTSIDE + middle)
		gate.hold(self)
		while not gate.is_open():
			await brain.ticked
		await _bring(INSIDE + middle, true)
		gate.release(self)
		pet.walker.room = outing.map
		outing.led_changed.emit()
	pet.walker.eager = 1.0
	rope.queue_free()
	stage = Stage.NONE
	outing.is_led = false
	needs.add(&"energy", -along * 0.2)
	came_back.emit(whole)
	if whole:
		needs.add(&"affection", 8.0)
		needs.add(&"joy", 10.0)
		outing.home.effects.sparkle(&"heart", pet.head_position() + Vector3.UP * 0.3, 6)
		if not cancelled:
			await perform(&"joy")


## Der Spaziergang selbst; true = bis ans Ende.
func _around() -> bool:
	var again := 0.0
	var still := 0.0
	while not _wants_home and not cancelled and outing.home.is_visited:
		var tick: float = await brain.ticked
		var before := along
		along = path.nearest(pet.spot(), along, 1.5, 2.5)
		needs.add(&"joy", maxf(along - before, 0.0) * 0.4)
		trail.show_from(along)
		if _next_station < STATIONS.size() and along >= path.length * STATIONS[_next_station] - 0.3:
			trail.reach(_next_station)
			outing.home.effects.sparkle(&"star", pet.head_position() + Vector3.UP * 0.35, 8)
			needs.add(&"affection", 2.0)
			pet.react(&"happy", 5.0)
			_next_station += 1
			reached.emit(_next_station)
		if along > path.length - DONE:
			return true
		again -= tick
		if _pull == Vector3.INF:
			rope.hand = Vector3.INF
			if pet.walker.is_busy():
				pet.walker.stop()
			pet.walker.eager = 1.0
			still += tick
			if still > 2.2 and not pet.life.is_acting():
				# Niemand zieht: ein Maul voll Gras oder ein Blick zum Kind
				still = -1.0
				pet.life.act([&"graze", &"sniff", &"snort", &"scrape"].pick_random())
			continue
		still = 0.0
		rope.hand = _pull
		var goal := path.nearest(Vector2(_pull.x, _pull.z), along, 2.5, REACH)
		while goal > along + 1.0 and _cuts_corner(goal):
			goal -= 0.3
		var gap := goal - along
		if absf(gap) < NEAR:
			if pet.walker.is_busy() and again <= 0.0:
				pet.walker.stop()
			continue
		if again > 0.0 or pet.life.is_acting():
			continue
		again = AGAIN
		var hurry := gap > TROT_FROM and not needs.is_low(&"energy")
		pet.walker.eager = 1.25 if hurry else 1.6
		pet.walker.go(_garden_map.nearest_free(path.at(goal)), NAN, false, hurry)
	return false


## Laege der gerade Weg dorthin weit neben den Spuren?
func _cuts_corner(goal: float) -> bool:
	for share: float in [0.3, 0.5, 0.7]:
		if path.at(lerpf(along, goal, share)).distance_to(pet.spot().lerp(path.at(goal), share)) > 0.4:
			return true
	return false


## Bringt es dorthin, komme was wolle.
func _bring(to: Vector2, straight := false) -> void:
	pet.walker.eager = 1.3
	for i in 5:
		pet.walker.go(to, NAN, false, not straight, straight)
		await pet.walker.finished
		if pet.spot().distance_to(to) < 0.6:
			return
		await brain.ticked
	pet.place(to, pet.model.rotation.y)
