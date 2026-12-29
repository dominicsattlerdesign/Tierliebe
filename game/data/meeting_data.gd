class_name MeetingData
extends Resource
## Eine Art, wie zwei Tiere sich begegnen. Neue Begegnungen sind neue .tres in game/data/meetings; Code braucht es
## dafuer keinen. Jedes Tier hat eine Liste von Schritten:
##   go            an die Stelle im eigenen Zuhause, die dem anderen am naechsten ist
##   look          sich ihm zuwenden und es anschauen
##   meet          warten, bis das andere auch so weit ist
##   wait:2.5      so lange zuschauen (Sekunden)
##   mood:curious  Stimmung; mood:warm = neugierig bei Fremden, froehlich bei Bekannten
##   clip:a|b|c    ein Auftritt: der erste, den das Tier kann (kann es keinen, schaut es nur)
##   sit           sich hinsetzen

const FOLDER := "res://game/data/meetings"

@export var id: StringName
## Tierarten; leer = irgendeine. Die Reihenfolge ist egal.
@export var animal_a: StringName
@export var animal_b: StringName
## Nur bei so vertrauten Tieren.
@export_range(0.0, 100.0, 1.0) var from_value := 0.0
@export_range(0.0, 100.0, 1.0) var to_value := 100.0
## Nur, wenn sich beide im Garten treffen.
@export var outdoors_only := false
## Wie oft sie im Vergleich zu anderen drankommt.
@export var weight := 1.0
## So viel waechst die Freundschaft.
@export var gain := 3.0
@export var steps_a: Array[String] = []
@export var steps_b: Array[String] = []
## Was zu sehen ist; %a und %b sind die Namen.
@export var tells := "%a und %b schauen sich an."

static var _all: Array[MeetingData] = []


static func all() -> Array[MeetingData]:
	if _all.is_empty():
		for file in ResourceLoader.list_directory(FOLDER):
			var data := load(FOLDER.path_join(file)) as MeetingData if file.ends_with(".tres") else null
			if data != null:
				_all.append(data)
	return _all


## 0 = passt nicht, 1 = passt fuer jeden, 2 oder 3 = eigens fuer diese Tiere gemacht.
func suits(a: StringName, b: StringName) -> int:
	return maxi(_match(a, b), _match(b, a))


## Spielt a die Rolle von animal_a (sonst umgekehrt)?
func in_order(a: StringName, b: StringName) -> bool:
	return _match(a, b) >= _match(b, a)


func _match(a: StringName, b: StringName) -> int:
	if animal_a not in [&"", a] or animal_b not in [&"", b]:
		return 0
	return 1 + int(animal_a != &"") + int(animal_b != &"")


## Alles, was dieses Paar gerade erleben kann. Eigens fuer sie Gemachtes geht vor.
static func for_pair(a: StringName, b: StringName, value: float, outdoors := false) -> Array[MeetingData]:
	var best := 0
	var found: Array[MeetingData] = []
	for data in all():
		var fit := data.suits(a, b)
		if fit == 0 or data.outdoors_only and not outdoors or value < data.from_value or value > data.to_value:
			continue
		if fit > best:
			best = fit
			found.clear()
		if fit == best:
			found.append(data)
	return found
