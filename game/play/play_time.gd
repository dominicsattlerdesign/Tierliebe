class_name PlayTime
extends Node
## Merkt, welches Tier gerade welches Spielzeug entdeckt, wie lange es Lust hat und wann etwas gelungen ist. Wie ein Tier
## dann spielt, macht ChaseToy; was es dafuer gibt, entscheiden andere, die auf die Signale hoeren.

## Ein Tier hat das Spielzeug in der Hand des Kindes entdeckt.
signal noticed(home: PetHome, toy: ToyData)
## Es hat eine Runde lang wirklich mitgespielt; caught = dabei etwas gefangen.
signal round_done(home: PetHome, toy: ToyData, caught: bool)
signal caught(home: PetHome, toy: ToyData)
## Vorerst keine Lust mehr.
signal bored(home: PetHome)
## So lange (Sekunden) hat wieder mindestens ein Tier mitgespielt.
signal playing(seconds: float)
## Es hat einen besonderen Spielzug gezeigt.
signal showed(home: PetHome, toy: ToyData, move: PlayMove)
## Es hat das Spielzeug geholt und dem Kind gebracht.
signal fetched(home: PetHome, toy: ToyData)
## Zwei Tiere haben mit demselben Spielzeug gespielt.
signal played_together(a: PetHome, b: PetHome)

const TICK := 0.2
## Ist die Lust so weit gesunken, macht es Pause, bis sie wieder da ist.
const LOST := 0.08
const BACK := 0.55
## So viel Lust kommt je Sekunde zurueck; nach gut zwei Minuten will es wieder.
const RECOVERS := 1.0 / 150.0
## Sekunden, die eine Runde mindestens dauert.
const ROUND := 9.0
## So kurz hintereinander muessen zwei nach demselben Spielzeug schnappen, damit es ein gemeinsames Spiel ist.
const TOGETHER := 10.0
const TOGETHER_PAUSE := 50.0
const TOGETHER_GAIN := 2.0
## Geworfen oder abgelegt bleibt ein Spielzeug noch so lange spannend.
const FRESH := 14.0

class Player:
	var home: PetHome
	var activity: ChaseToy
	## 1 = voller Lust, 0 = gar keine mehr.
	var interest := 1.0
	var is_bored := false
	## Hat es schon so lange vor der Nase (Reaktionszeit).
	var sees := 0.0
	## Fuer die laufende Runde.
	var seconds := 0.0
	var strikes := 0
	var catches := 0
	var greeted: ToyData
	var last_strike := -INF
	var struck: ToyData

var guide: ToyGuide
var toys: ToyBox
var meetings: Meetings
## Gerade nicht, etwa beim Einrichten.
var is_quiet: Callable = func() -> bool: return false

var _players: Dictionary[PetHome, Player] = {}
var _tick := 0.0
var _clock := 0.0
var _fresh: LooseToy
var _fresh_until := 0.0
var _pairs: Dictionary[String, float] = {}


func _ready() -> void:
	guide.thrown.connect(_keep_fresh)
	guide.put_down.connect(_keep_fresh)


func _keep_fresh(toy: LooseToy) -> void:
	_fresh = toy
	_fresh_until = _clock + FRESH


## Ein Tier zieht ein. Kennt kein Spielzeug seine Art, spielt es nicht mit.
func add_home(home: PetHome) -> void:
	if not Catalog.all().any(func(item: ItemData) -> bool: return item is ToyData and item.styles.has(home.animal.id)):
		return
	var player := Player.new()
	player.home = home
	player.activity = ChaseInWater.new() if home.animal.swims else ChaseToy.new()
	player.activity.name = "ChaseToy"
	player.activity.home = home
	player.activity.play = self
	player.activity.gaze = meetings.gaze_of(home)
	home.brain.add_activity(player.activity)
	_players[home] = player


func player_of(home: PetHome) -> Player:
	return _players.get(home)


## Womit das Kind gerade spielt; null = mit nichts.
func offered() -> LooseToy:
	if guide.is_holding():
		return guide.toy
	return _fresh if is_instance_valid(_fresh) and (_clock < _fresh_until or _fresh.held_by != null) and not is_quiet.call() else null


## Der Punkt, um den es geht, in den Koordinaten eines Zuhauses.
func bait_in(home: PetHome, toy: LooseToy) -> Vector3:
	return home.to_local(guide.bait_in_world(toy))


## Kann das Tier ganz an das Spielzeug heran? Jedes bleibt in seinem Zuhause.
func can_reach(home: PetHome, toy: LooseToy) -> bool:
	if toy.nest() != null:
		# An der Schnur kommt er ueberall heran; auf einem Moebel liegt es unerreichbar
		return toy.nest() == home.host() and not home.is_away() and (toy.ground.air > 0.0 or toy.ground.height_at(toy.spot(), toy.radius()) < 0.05)
	if (toy.ground == toys.garden) != home.is_outside():
		return false
	if home.is_outside():
		# Was hinter dem Weidezaun liegt, gehoert den anderen
		if not home.outing.covers(toy.global_position):
			return false
		return toy.ground.height_at(toy.spot(), toy.radius()) < toy.ground.base_at(toy.spot()) + 0.05
	var there: PetHome = toys.ground.enclosure_at(toy.spot())
	if home.is_away():
		return there == null and toy.position.y < 0.3
	if toys.ground.height_at(toy.spot(), toy.radius()) > (0.0 if there == null else (there as Enclosure).floor_height) + 0.05:
		return false
	return there == (home if home.is_enclosure() else null)


func _notices(player: Player, toy: LooseToy) -> bool:
	var home := player.home
	var data := toy.item as ToyData
	if data == null or not data.styles.has(home.animal.id):
		return false
	if toy.nest() != null:
		return toy.nest() == home.host()
	if (toy.ground == toys.garden) != home.is_outside() or home.is_outside() and not home.outing.covers(toy.global_position):
		return false
	var far := toys.to_local(home.pet.model.global_position).distance_to(toy.position)
	return far < data.notice * (1.7 if home.is_visited else 1.0) or can_reach(home, toy) and home.is_enclosure()


func is_awake(home: PetHome) -> bool:
	return home.pet.life != null and home.pet.life.posture != &"sleep" and home.pet.life.heading_for() != &"sleep" and not home.needs.is_low(&"energy")


## Hat es Zeit? Hunger, Streicheln und eine Verabredung gehen vor.
func _has_time(player: Player) -> bool:
	var brain := player.home.brain
	if brain.current == null or brain.is_on_request() and not brain.is_doing(^"VisitPlayer") and not brain.is_doing(^"Come"):
		return false
	return brain.current.can_be_interrupted() and brain.current.wish() < 0.6 and not brain.is_doing(^"Meet")


func _process(delta: float) -> void:
	_clock += delta
	_tick += delta
	if _tick < TICK:
		return
	var toy := offered()
	for player: Player in _players.values():
		_think(player, toy, _tick)
	if toy != null and _players.values().any(func(player: Player) -> bool: return player.home.brain.is_doing(^"ChaseToy") and player.activity.toy == toy and player.strikes > 0):
		playing.emit(_tick)
	_tick = 0.0


func _think(player: Player, toy: LooseToy, seconds: float) -> void:
	var playing := player.home.brain.is_doing(^"ChaseToy")
	if not playing:
		player.interest = minf(player.interest + RECOVERS * seconds, 1.0)
	if player.is_bored and player.interest > BACK:
		player.is_bored = false
	if playing and toy != null and player.activity.toy == toy:
		player.seconds += seconds
		if player.seconds >= ROUND and player.strikes >= 2:
			_finish_round(player, toy.item)
	if playing or toy == null or player.is_bored or not is_awake(player.home) or not _notices(player, toy):
		player.sees = 0.0
		return
	# Es braucht einen Moment, bis es hinschaut; schnelle Bewegungen fallen eher auf
	player.sees += seconds * (1.0 + minf(toy.pace, 2.0))
	var style := (toy.item as ToyData).styles[player.home.animal.id]
	if player.sees > lerpf(2.2, 0.5, style.keen) and _has_time(player):
		player.sees = 0.0
		if player.greeted != toy.item:
			player.greeted = toy.item
			noticed.emit(player.home, toy.item)
		player.activity.follow(toy)
		player.home.brain.request(^"ChaseToy")


func _finish_round(player: Player, toy: ToyData) -> void:
	round_done.emit(player.home, toy, player.catches > 0)
	player.seconds = 0.0
	player.strikes = 0
	player.catches = 0


## ChaseToy: Es hat wirklich danach geschlagen oder ist danach gesprungen.
func struck(home: PetHome, toy: LooseToy, hit: bool, tiring: float) -> void:
	var player := _players[home]
	var with_child := toy == offered()
	player.strikes += int(with_child)
	player.last_strike = _clock
	player.struck = toy.item
	tire(home, tiring)
	if hit and with_child:
		player.catches += 1
		caught.emit(home, toy.item)
	if with_child:
		_look_for_friends(player)


## Es hat auf seine Art mitgemacht: geschnuppert, gestupst, geplappert.
func took_part(home: PetHome, toy: LooseToy) -> void:
	if is_instance_valid(toy) and toy == offered():
		_players[home].strikes += 1
		home.needs.add(&"joy", 1.5)


## Es hat sich vorgenommen, es zu holen; so lange bleibt es im Spiel.
func will_fetch(toy: LooseToy) -> void:
	if toy == offered():
		_keep_fresh(toy)


## Es hat das Spielzeug zum Kind gebracht; damit ist es wieder dran.
func has_brought(home: PetHome, toy: LooseToy) -> void:
	_keep_fresh(toy)
	_players[home].strikes += 1
	home.needs.add(&"joy", 3.0)
	home.needs.add(&"affection", 1.5)
	fetched.emit(home, toy.item)


func has_shown(home: PetHome, toy: LooseToy, move: PlayMove) -> void:
	if is_instance_valid(toy) and toy == offered():
		showed.emit(home, toy.item, move)


## Zwei, die nach demselben Spielzeug springen, kommen sich naeher.
func _look_for_friends(player: Player) -> void:
	for other: Player in _players.values():
		if other == player or other.struck != player.struck or _clock - other.last_strike > TOGETHER:
			continue
		var pair := meetings.relationships.between(player.home.id, other.home.id)
		var key := "%s|%s" % [pair.a, pair.b]
		if _clock < _pairs.get(key, -INF):
			continue
		_pairs[key] = _clock + TOGETHER_PAUSE
		meetings.relationships.met(pair.a, pair.b, TOGETHER_GAIN)
		played_together.emit(player.home, other.home)


func tire(home: PetHome, amount: float) -> void:
	var player := _players[home]
	player.interest = maxf(player.interest - amount, 0.0)
	if player.interest <= LOST and not player.is_bored:
		player.is_bored = true
		bored.emit(home)


## Ein liegendes Spielzeug, mit dem es von sich aus spielen koennte; null = keins.
func toy_to_try(home: PetHome) -> LooseToy:
	var player := player_of(home)
	if player == null or player.is_bored or player.interest < BACK:
		return null
	for i in range(toys.lying.size() - 1, -1, -1):
		var toy := toys.lying[i]
		var data := toy.item as ToyData
		if data != null and toy.is_resting() and data.styles.has(home.animal.id) and data.styles[home.animal.id].alone and can_reach(home, toy):
			return toy
	return null
