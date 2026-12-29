class_name CoinBook
extends Node
## Hier und nur hier entstehen verdiente Muenzen. Bezahlt wird, was ein Tier angenommen und getan hat (Deeds), nie
## blosses Bewegen oder Tippen. Dasselbe schnell wiederholt bringt immer weniger, dazu gibt es eine Grenze je Tag.

signal paid(coins: int, reason: String)
## Etwas Einmaliges ist geschafft.
signal achieved(title: String, coins: int)

## Anteil beim ersten, zweiten ... Mal kurz hintereinander.
const FADING: Array[float] = [1.0, 0.6, 0.4, 0.2, 0.0]
## So lange dauert es, bis eine Wiederholung vergessen ist (Sekunden).
const FORGET := 150.0
## Hoechstens so viel am Tag.
const DAILY := {"play": 150, "care": 60}

const CARE := 3
const CARE_NEEDS: Array[StringName] = [&"hunger", &"thirst", &"cleanliness", &"water", &"warmth"]
const TRAINING := 5
const DISCOVERY := 10
const FETCH := 3
const COURSE := 6
const WALK := 8
const FIRST_MEETING := 5
const FRIEND_STAGE := 10
const HEART_LEVEL := 15
## Laenger zusammen gespielt: nach so vielen Sekunden so viele Muenzen, dann von vorn.
const LONG_PLAY := {120: 5, 300: 10}
## So lange Pause, und das lange Spielen beginnt von vorn.
const BREAK := 120.0
## Ab hier gilt ein Tier als gluecklich.
const HAPPY := 90.0

const ACHIEVEMENTS := {
	"all_played": ["Mit allen Tieren gespielt", 25], "all_cared": ["Alle Tiere an einem Tag versorgt", 25], "all_happy": ["Alle Tiere sind glücklich", 25],
	"first_trick": ["Den ersten Trick gelernt", 20], "three_toys": ["Drei Spielzeuge ausprobiert", 15], "five_toys": ["Fünf Spielzeuge ausprobiert", 25],
}

var inventory: Inventory
var deeds: Deeds
var homes: Array[PetHome] = []
## Kann ein Tier ueberhaupt mit gefuehrtem Spielzeug spielen?
var can_play: Callable = func(_home: PetHome) -> bool: return true
## Fuer Pruefungen austauschbar.
var now: Callable = func() -> float: return Time.get_unix_time_from_system()
var today: Callable = func() -> String: return Time.get_date_string_from_system()

var _once: Dictionary[String, bool] = {}
## Schluessel -> [wie oft kurz hintereinander, wann zuletzt].
var _repeats: Dictionary[String, Array] = {}
var _day := ""
var _paid_today: Dictionary[String, int] = {}
var _cared_today: Dictionary[String, bool] = {}
var _long := 0.0
var _long_seen := 0.0


func _ready() -> void:
	deeds.done.connect(_on_deed)


## Zahlt aus. Tagesaufgaben kommen auch hier vorbei.
func pay(coins: int, reason: String) -> void:
	if coins > 0:
		inventory.earn(coins)
		paid.emit(coins, reason)


func has_done(once: String) -> bool:
	return _once.has(once)


## Einmalig im ganzen Spiel.
func pay_once(key: String, coins: int, reason: String) -> bool:
	if has_done(key):
		return false
	_once[key] = true
	pay(coins, reason)
	return true


## Kurz hintereinander immer weniger; group = welche Tagesgrenze gilt.
func pay_fading(key: String, coins: int, group: String, reason: String) -> void:
	_new_day()
	var before: Array = _repeats.get(key, [0.0, 0.0])
	var passed := maxf(float(now.call()) - float(before[1]), 0.0)
	var often := maxf(float(before[0]) - passed / FORGET, 0.0)
	var worth := roundi(coins * FADING[mini(floori(often), FADING.size() - 1)])
	_repeats[key] = [minf(often + 1.0, FADING.size()), now.call()]
	worth = mini(worth, int(DAILY[group]) - int(_paid_today.get(group, 0)))
	if worth > 0:
		_paid_today[group] = int(_paid_today.get(group, 0)) + worth
		pay(worth, reason)


func _on_deed(what: StringName, home: PetHome, item: StringName, amount: float) -> void:
	var toy := Catalog.find(item) as ToyData if item != &"" else null
	match what:
		&"round":
			pay_fading("round|%s|%s" % [home.id, item], toy.coins_round, "play", "Schön gespielt!")
			_look_for_achievements()
		&"caught":
			pay_fading("caught|%s|%s" % [home.id, item], toy.coins_catch, "play", "Gefangen!")
		&"trained":
			pay_fading("trained|%s" % home.id, TRAINING, "play", "Gut geübt!")
		&"fetched":
			pay_fading("fetched|%s" % home.id, FETCH, "play", "Gebracht!")
		&"agility":
			pay_fading("agility|%s" % home.id, COURSE, "play", "Parcours geschafft!")
		&"lead":
			pay_fading("lead|%s" % home.id, WALK, "play", "Schöner Spaziergang!")
		&"learned":
			_achieve("first_trick")
		&"playing":
			_play_long(amount)
		&"showed":
			if pay_once("showed|%s|%s" % [home.animal.id, item], DISCOVERY, "Etwas Neues entdeckt!"):
				achieved.emit("", 0)
		&"cared":
			_new_day()
			if item in CARE_NEEDS:
				pay_fading("cared|%s|%s" % [home.id, item], CARE, "care", "Gut versorgt!")
				_cared_today[String(home.id)] = true
			_look_for_achievements()
		&"met":
			pay_once("met|%s" % _pair(home.id, item), FIRST_MEETING, "Zum ersten Mal begegnet!")
		&"befriended":
			pay_once("stage|%s|%d" % [_pair(home.id, item), roundi(amount)], FRIEND_STAGE, "Neue Freundschaft!")
		&"heart_level":
			pay_once("level|%s|%d" % [home.id, roundi(amount)], roundi(amount) * HEART_LEVEL, "Herz-Stufe %d!" % roundi(amount))


func _pair(a: StringName, b: StringName) -> String:
	return "%s|%s" % ([a, b] if String(a) < String(b) else [b, a])


func _play_long(seconds: float) -> void:
	var clock: float = now.call()
	if absf(clock - _long_seen) > BREAK:
		_long = 0.0
	_long_seen = clock
	var before := _long
	_long += seconds
	for mark: int in LONG_PLAY:
		if before < mark and _long >= mark:
			pay_fading("long|%d" % mark, LONG_PLAY[mark], "play", "So lange zusammen gespielt!")
	if _long >= LONG_PLAY.keys().max():
		_long = 0.0


func _achieve(id: String) -> void:
	if pay_once(id, ACHIEVEMENTS[id][1], ACHIEVEMENTS[id][0]):
		achieved.emit(ACHIEVEMENTS[id][0], ACHIEVEMENTS[id][1])


func _look_for_achievements() -> void:
	var toys := deeds.known(&"round", 2).size()
	if toys >= 3:
		_achieve("three_toys")
	if toys >= 5:
		_achieve("five_toys")
	# Zu "allen" gehoeren mindestens zwei
	if homes.size() < 2:
		return
	var played := deeds.known(&"round", 1)
	if homes.filter(can_play).size() >= 2 and homes.all(func(home: PetHome) -> bool: return String(home.id) in played or not can_play.call(home)):
		_achieve("all_played")
	if homes.all(func(home: PetHome) -> bool: return _cared_today.has(String(home.id))):
		_achieve("all_cared")
	if homes.all(func(home: PetHome) -> bool: return home.needs.value(&"joy") >= HAPPY):
		_achieve("all_happy")


## Faengt nur an, wenn wirklich ein neuer Tag ist; eine zurueckgestellte Uhr bringt nichts.
func _new_day() -> void:
	var date: String = today.call()
	if date > _day:
		_day = date
		_paid_today.clear()
		_cared_today.clear()


func to_save() -> Dictionary:
	return {"once": _once.keys(), "repeats": _repeats, "day": _day, "paid": _paid_today, "cared": _cared_today.keys()}


func from_save(saved: Dictionary) -> void:
	if saved.get("once") is Array:
		for key: Variant in saved.once:
			_once[str(key)] = true
	_day = str(saved.get("day", ""))
	if saved.get("paid") is Dictionary:
		for group: Variant in saved.paid:
			if saved.paid[group] is float or saved.paid[group] is int:
				_paid_today[str(group)] = maxi(int(saved.paid[group]), 0)
	if saved.get("cared") is Array:
		for id: Variant in saved.cared:
			_cared_today[str(id)] = true
	if saved.get("repeats") is Dictionary:
		for key: Variant in saved.repeats:
			var entry: Variant = saved.repeats[key]
			if entry is Array and entry.size() == 2 and (entry[0] is float or entry[0] is int) and (entry[1] is float or entry[1] is int):
				_repeats[str(key)] = [float(entry[0]), float(entry[1])]
