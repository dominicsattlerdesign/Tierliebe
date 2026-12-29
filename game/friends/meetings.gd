class_name Meetings
extends Node
## Bringt die Tiere von Zeit zu Zeit zusammen und fuehrt Buch darueber. Kennt keine Tierarten: Was zwei Tiere
## miteinander tun, steht in MeetingData; ein neues Tier braucht hier nichts.

signal began(meeting: Meeting)
signal finished(meeting: Meeting, good: bool)

## Pause zwischen zwei Begegnungen (Sekunden), damit sie etwas Besonderes bleiben.
@export var pause := Vector2(45.0, 100.0)
@export var first_after := 25.0
## So oft hoechstens reagiert ein Tier auf Geraeusche der anderen.
@export var listen_pause := 14.0

## Laenger dauert keine Begegnung.
const LONGEST := 75.0
const FIRST_TIME := 2.0
const JOY := 3.0
## Kurz hintereinander bringt eine Begegnung weniger.
const FRESH_AFTER := 90.0

var relationships := Relationships.new()
var homes: Array[PetHome] = []
var current: Meeting
## Gerade lieber nicht, etwa beim Einrichten.
var is_quiet: Callable = func() -> bool: return false

var _next_in := 25.0
var _last: Relationships.Pair
var _gazes: Dictionary[PetHome, GazeLayer] = {}
var _listened: Dictionary[PetHome, float] = {}
var _clock := 0.0


func _ready() -> void:
	_next_in = first_after


## Ein Tier zieht ein; ab jetzt kann es allen anderen begegnen.
func add_home(home: PetHome) -> void:
	homes.append(home)
	relationships.join(home.id)
	var gaze := GazeLayer.new()
	gaze.name = "GazeLayer"
	gaze.pet = home.pet
	home.pet.skeleton.add_child.call_deferred(gaze)
	_gazes[home] = gaze
	var meet := Meet.new()
	meet.name = "Meet"
	meet.home = home
	meet.gaze = gaze
	home.brain.add_activity(meet)
	var watching := home.brain.get_node_or_null(^"WatchNeighbour")
	if watching != null:
		watching.home = home
		watching.gaze = gaze
		watching.homes = homes


func home_of(pet: StringName) -> PetHome:
	for home in homes:
		if home.id == pet:
			return home
	return null


func gaze_of(home: PetHome) -> GazeLayer:
	return _gazes.get(home)


func _process(delta: float) -> void:
	_clock += delta
	if current != null:
		current.seconds += delta
		# Wer noch eine Bewegung zu Ende bringt, kommt gleich
		var together := current.seconds < 2.0 or [current.a, current.b].any(func(home: PetHome) -> bool: return home.brain.is_doing(^"Meet") or home.brain.is_about_to(^"Meet"))
		if not together or current.seconds > LONGEST:
			current.break_off()
		return
	_next_in -= delta
	if _next_in <= 0.0:
		var pair := _pick()
		_next_in = 6.0
		if pair != null and not is_quiet.call():
			_begin(pair)


## Hat das Tier gerade Zeit fuer andere?
func is_free(home: PetHome) -> bool:
	var doing := home.brain.current
	return doing != null and not home.brain.is_on_request() and doing.can_be_interrupted() and doing.wish() < 0.3 and not home.needs.is_low(&"energy") \
			and home.pet.life.posture != &"sleep" and home.pet.life.heading_for() != &"sleep"


func _pick() -> Relationships.Pair:
	var fitting: Array[Relationships.Pair] = []
	var weights: PackedFloat32Array = []
	for pair in relationships.pairs():
		if home_of(pair.a).is_outside() == home_of(pair.b).is_outside() and is_free(home_of(pair.a)) and is_free(home_of(pair.b)) and _kept_apart(home_of(pair.a), home_of(pair.b)) == "":
			fitting.append(pair)
			# Wer sich mag, sucht sich oefter; reihum kommen trotzdem alle dran
			# Wer im selben Becken lebt, sieht sich ohnehin staendig
			var close := home_of(pair.a).host() == home_of(pair.b).host()
			weights.append((1.0 + pair.value / 60.0) * (0.25 if pair == _last else 1.0) * (0.3 if close else 1.0))
	return null if fitting.is_empty() else fitting[_draw(weights)]


## Vom Kind gewuenscht. Leer = es geht los, sonst der Grund, warum gerade nicht.
func bring_together(a: StringName, b: StringName) -> String:
	var kept_apart := _kept_apart(home_of(a), home_of(b))
	if kept_apart != "":
		return kept_apart
	for home: PetHome in [home_of(a), home_of(b)]:
		if home.pet.life.posture == &"sleep" or home.pet.life.heading_for() == &"sleep" or home.needs.is_low(&"energy"):
			return "%s ist müde. Lass uns später Freunde besuchen." % home.pet_name
		if home.brain.current != null and home.brain.current.wish() > 0.7:
			return "%s hat gerade etwas Wichtiges zu tun." % home.pet_name
		if home.outing != null and home.outing.is_led:
			return "%s geht gerade spazieren." % home.pet_name
	if current != null:
		current.break_off()
	_begin(relationships.between(a, b), true)
	return ""


func _begin(pair: Relationships.Pair, wished := false) -> void:
	var outdoors := _meets_outdoors(home_of(pair.a), home_of(pair.b))
	var data := _choose(pair, outdoors)
	if data == null:
		return
	var meeting := Meeting.new()
	meeting.data = data
	meeting.wished = wished
	meeting.value = pair.value
	var first := home_of(pair.a)
	var second := home_of(pair.b)
	var in_order := data.in_order(first.animal.id, second.animal.id)
	# Passt es in beide Richtungen, darf mal das eine, mal das andere anfangen
	if data.in_order(second.animal.id, first.animal.id) and in_order:
		in_order = randf() < 0.5
	meeting.a = first if in_order else second
	meeting.b = second if in_order else first
	meeting.outdoors = outdoors
	if outdoors:
		_find_place(meeting)
	current = meeting
	_last = pair
	meeting.ended.connect(_on_ended.bind(meeting), CONNECT_ONE_SHOT)
	began.emit(meeting)
	for home: PetHome in [meeting.a, meeting.b]:
		(home.brain.find(^"Meet") as Meet).meeting = meeting
		home.brain.request(^"Meet")


## Ist eins im Garten und darf das andere auch hinaus, treffen sie sich dort; sonst drinnen.
func _meets_outdoors(a: PetHome, b: PetHome) -> bool:
	return a.outing != null and b.outing != null and (a.is_outside() or b.is_outside())


func _is_fenced(home: PetHome) -> bool:
	return home.outing != null and home.outing.is_fenced


## Wer auf seiner Weide lebt, trifft andere nur ueber den Zaun; wer nie in den Garten kommt, bleibt ihm fern.
func _kept_apart(a: PetHome, b: PetHome) -> String:
	for pair: Array in [[a, b], [b, a]]:
		if _is_fenced(pair[0]) and pair[1].outing == null:
			return "%s kommt nicht in den Garten, und %s passt nicht ins Haus. Aber hören können sie sich!" % [pair[1].pet_name, pair[0].pet_name]
	return ""


## Wo im Garten sie sich gegenueberstehen: auf der Wiese, zu zweit auf der Weide oder jeder auf seiner Seite des Zauns.
func _find_place(meeting: Meeting) -> void:
	var a := meeting.a
	var b := meeting.b
	if _is_fenced(a) == _is_fenced(b):
		meeting.middle = _on_paddock(a, b) if _is_fenced(a) else _meadow_between(a, b)
		return
	meeting.axis = Vector3.FORWARD if _is_fenced(a) else Vector3.BACK
	var middle := Vector3(0, 0, Garden.CENTER.z + GardenLayout.GATE.y)
	# Moeglichst dort, wo das Tier auf der Weide gerade ist
	var near := (a if _is_fenced(a) else b).pet.model.global_position.x
	var best := near
	var least := INF
	for i in range(-20, 21):
		middle.x = i * 0.5
		meeting.middle = middle
		# Wo Busch oder Torpfosten vor der Kamera stuenden, nur im Notfall
		var far := absf(middle.x - near) + (0.0 if GardenLayout.FENCE_VIEWS.any(func(part: Vector2) -> bool: return middle.x >= part.x and middle.x <= part.y) else 100.0)
		if far < least and [a, b].all(func(one: PetHome) -> bool:
				var spot := meeting.spot_of(one)
				return one.outing.map.is_free(Vector2(spot.x, spot.z) / one.outing.zoom)):
			least = far
			best = middle.x
	meeting.middle.x = best


## Zwei auf derselben Weide.
func _on_paddock(a: PetHome, b: PetHome) -> Vector3:
	var map := a.outing.map
	var between := (a.pet.spot() + b.pet.spot()) / 2.0
	var best := map.keep_inside(between)
	var least := INF
	for i in 60:
		var at := map.keep_inside(between + Vector2.from_angle(i * 2.4) * i * 0.12)
		if at.distance_to(between) < least and [-1.1, 0.0, 1.1].all(func(side: float) -> bool: return map.is_free(at + Vector2(side, 0))):
			least = at.distance_to(between)
			best = at
	return Vector3(best.x, 0, best.y)


## Ein freier Platz auf der Wiese, moeglichst mitten zwischen beiden.
func _meadow_between(a: PetHome, b: PetHome) -> Vector3:
	var out := [a, b].filter(func(one: PetHome) -> bool: return one.is_outside())
	var middle: Vector3 = out.reduce(func(sum: Vector3, one: PetHome) -> Vector3: return sum + one.pet.model.global_position, Vector3.ZERO) / out.size()
	var map := a.outing.map
	var free := func(at: Vector2) -> bool:
		return [-0.9, 0.0, 0.9].all(func(side: float) -> bool: return map.is_free((at + Vector2(side, 0)) / a.outing.zoom))
	var best := Vector2(Garden.CENTER.x, Garden.CENTER.z)
	var least := INF
	for spot: Vector2 in GardenLayout.SUN:
		var at := spot + Vector2(Garden.CENTER.x, Garden.CENTER.z)
		if at.distance_to(Vector2(middle.x, middle.z)) < least and free.call(at):
			least = at.distance_to(Vector2(middle.x, middle.z))
			best = at
	return Vector3(best.x, 0.0, best.y)


func _choose(pair: Relationships.Pair, outdoors := false) -> MeetingData:
	var fitting := MeetingData.for_pair(home_of(pair.a).animal.id, home_of(pair.b).animal.id, pair.value, outdoors)
	if fitting.is_empty():
		return null
	var weights := PackedFloat32Array(fitting.map(func(data: MeetingData) -> float: return data.weight))
	return fitting[_draw(weights)]


## Zieht eine Nummer; groessere Gewichte kommen oefter.
func _draw(weights: PackedFloat32Array) -> int:
	var left := 0.0
	for weight in weights:
		left += weight
	left *= randf()
	for i in weights.size():
		left -= weights[i]
		if left < 0.0:
			return i
	return weights.size() - 1


func _on_ended(good: bool, meeting: Meeting) -> void:
	if current == meeting:
		current = null
	_next_in = randf_range(pause.x, pause.y)
	for home: PetHome in [meeting.a, meeting.b]:
		var meet := home.brain.find(^"Meet") as Meet
		if meet.meeting == meeting:
			meet.meeting = null
		if good:
			home.needs.add(&"joy", JOY)
	if good:
		var pair := relationships.between(meeting.a.id, meeting.b.id)
		var since := Time.get_unix_time_from_system() - pair.last_met
		var gain := meeting.data.gain * clampf(absf(since) / FRESH_AFTER, 0.3, 1.0) + (FIRST_TIME if pair.good_meetings == 0 else 0.0)
		relationships.met(pair.a, pair.b, gain)
	finished.emit(meeting, good)


## Ein Tier hat etwas von sich gegeben: Die anderen horchen auf, gute Bekannte eher als Fremde.
func heard(from: PetHome, sound: String) -> void:
	for home in homes:
		if home == from:
			continue
		var mimic := home.brain.get_node_or_null(^"Mimic")
		if mimic != null:
			mimic.hear(sound, randf() < 0.35)
		var watching := home.brain.get_node_or_null(^"WatchNeighbour")
		if watching != null:
			watching.hear(from)
		var pair := relationships.between(home.id, from.id)
		if pair == null or home.brain.is_doing(^"Meet") or _clock < _listened.get(home, 0.0):
			continue
		if randf() > 0.35 + 0.55 * pair.value / Relationships.MOST or home.brain.is_on_request():
			continue
		_listened[home] = _clock + listen_pause
		_gazes[home].watch(from.pet, 3.0)
		if is_free(home) and pair.stage() >= Relationships.Stage.KNOWN:
			home.pet.react(&"happy" if pair.stage() >= Relationships.Stage.TRUSTED else &"curious", 3.0)
