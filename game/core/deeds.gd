class_name Deeds
extends Node
## Was Kind und Tiere wirklich miteinander getan haben. Alle melden hier; Muenzen (CoinBook) und Tagesaufgaben
## (DailyTasks) hoeren zu. Fuehrt ausserdem die Spielstatistik.

## what: round, caught, playing, together, showed, cared, met, flew, trained. home = welches Tier (null = egal),
## item = Spielzeug, Beduerfnis oder das andere Tier, amount = Anzahl oder Sekunden.
signal done(what: StringName, home: PetHome, item: StringName, amount: float)

## So oft muss ein Tier ein Spielzeug fangen, bis es den Trick kann; danach uebt es weiter.
const TRICK_AFTER := 6
const TRAIN_EVERY := 4
const TRICK_BOND := 4.0
const TRAIN_BOND := 1.0

## Zaehler: "round", "caught", "seconds" und je Tier und Spielzeug "caught|cat_1|toy_mouse".
var counts: Dictionary[String, float] = {}


func report(what: StringName, home: PetHome = null, item: StringName = &"", amount := 1.0) -> void:
	counts[what] = count(what) + amount
	if what in [&"round", &"caught"]:
		var key := "%s|%s|%s" % [what, home.id, item]
		counts[key] = count(key) + 1.0
	done.emit(what, home, item, amount)
	if what == &"caught":
		_train(home, item)


func count(key: String) -> float:
	return counts.get(key, 0.0)


## Alle, die in Meldungen dieser Art vorkommen; place 1 = Tiere, 2 = Spielzeuge.
func known(what: StringName, place: int) -> Array[String]:
	var out: Array[String] = []
	for key in counts:
		if key.begins_with(what + "|") and not key.get_slice("|", place) in out:
			out.append(key.get_slice("|", place))
	return out


## Gemeinsames Ueben staerkt die Bindung.
func _train(home: PetHome, toy: StringName) -> void:
	var times := roundi(count("caught|%s|%s" % [home.id, toy]))
	if times == TRICK_AFTER:
		home.bond.grow(TRICK_BOND)
		report(&"learned", home, toy)
	elif times > TRICK_AFTER and (times - TRICK_AFTER) % TRAIN_EVERY == 0:
		home.bond.grow(TRAIN_BOND)
		report(&"trained", home, toy)


func to_save() -> Dictionary:
	var out := {}
	for key in counts:
		out[key] = snappedf(counts[key], 0.1)
	return {"counts": out}


func from_save(saved: Dictionary) -> void:
	var stored: Variant = saved.get("counts")
	if not stored is Dictionary:
		return
	for key: Variant in stored:
		if (stored[key] is float or stored[key] is int) and stored[key] >= 0.0:
			counts[str(key)] = float(stored[key])
