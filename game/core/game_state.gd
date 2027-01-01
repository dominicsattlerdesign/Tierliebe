class_name GameState
extends Node
## Der gesamte Spielstand: Beduerfnisse, Inventar, Freundschaft und die Einrichtung. Laedt beim Start, speichert von
## selbst kurz nach Aenderungen, regelmaessig, und wenn die App in den Hintergrund geht.

signal loaded

## Nach einer Aenderung wird so schnell gespeichert, sonst in diesem Abstand (Sekunden).
const SAVE_SOON := 1.5
const SAVE_EVERY := 20.0
## So schnell vergeht die Zeit fuer Tiere, bei denen man gerade nicht ist.
const UNVISITED_PACE := 0.5
## Nur in der Test-App (eigenes Merkmal in export_presets.cfg): Das Geld reicht immer fuer den ganzen Shop.
const TEST_MONEY := "testgeld"

@export var save_path := "user://spielstand.json"
@export var start_coins := 1000
## Gegenstand -> Anzahl beim ersten Start.
@export var start_items: Dictionary[StringName, int] = {}
@export var start_equipped: Array[StringName] = []

@export var needs: PetNeeds
@export var inventory: Inventory
@export var shop: Shop
@export var bond: Bond

## Weitere Teile des Spielstands: Name -> Objekt mit to_save() und from_save().
var parts: Dictionary[String, Object] = {}
## IDs, Arten und Namen aller Tiere.
var book := PetBook.new()
## Bringt einen alten Spielstand auf den heutigen Stand; setzt der Raum.
var upgrade: Callable = func(saved: Dictionary) -> Dictionary: return saved
## Alle PetHome. Die Teile des Fuchses stehen wie seit jeher oben im Spielstand, die der anderen unter "pets".
var homes: Array[PetHome] = []
## Welches Zuhause gerade zu sehen ist; nur dort vergeht die Zeit in vollem Tempo.
var visited: PetHome
var is_new_game := false
## Sekunden seit dem letzten Spielen.
var absence := 0.0

var _loaded := false
## Gespeichertes weiterer Tiere: Tier-ID -> Teile. Bleibt auch fuer Tiere erhalten, die gerade nicht da sind.
var _pets := {}
var _save_in := SAVE_EVERY


func _ready() -> void:
	parts.merge({"needs": needs, "inventory": inventory, "names": book})
	book.renamed.connect(save_soon.unbind(1))
	book.repainted.connect(save_soon.unbind(1))
	inventory.changed.connect(save_soon)
	inventory.coins_changed.connect(save_soon.unbind(1))
	inventory.equipped_changed.connect(save_soon.unbind(2))
	# Gekauftes ist sofort sicher
	shop.bought.connect(save_now.unbind(1))
	if OS.has_feature(TEST_MONEY):
		loaded.connect(fill_purse)
		shop.bought.connect(fill_purse.unbind(1))


func load_game() -> void:
	var saved := SaveFile.read(save_path)
	is_new_game = saved.is_empty()
	var version := int(saved.get("version", 1))
	if not is_new_game and version < SaveFile.VERSION:
		# Der alte Stand bleibt unveraendert daneben liegen
		SaveFile.keep_copy(save_path, version)
		saved = upgrade.call(saved)
	if is_new_game:
		for id in start_items:
			inventory.add(id, start_items[id])
		inventory.earn(start_coins)
		for id in start_equipped:
			inventory.equip(Catalog.find(id))
	else:
		for part in parts:
			var stored: Variant = saved.get(part)
			if stored is Dictionary:
				parts[part].from_save(stored)
		if saved.get("pets") is Dictionary:
			_pets = saved.pets
		bond.points = maxf(float(saved.get("bond", 0.0)), 0.0)
		# Eine verstellte Uhr darf nichts kaputt machen
		absence = maxf(Time.get_unix_time_from_system() - float(saved.get("time", 0.0)), 0.0)
		needs.pass_absence(absence)
	_loaded = true
	loaded.emit()


## Fuellt den Beutel so weit auf, dass man alles im Shop mehrmals kaufen kann.
func fill_purse() -> void:
	var everything := 0
	for item in Catalog.all():
		everything += item.price if item.for_sale else 0
	inventory.earn(everything * 3 - inventory.coins)


## Nimmt ein weiteres Tier auf und stellt seinen gespeicherten Stand wieder her; false = es ist neu.
func adopt(home: PetHome) -> bool:
	homes.append(home)
	var stored: Variant = _pets.get(String(home.id))
	if not stored is Dictionary:
		return false
	home.from_save(stored)
	home.needs.pass_absence(absence)
	return true


func save_soon() -> void:
	_save_in = minf(_save_in, SAVE_SOON)


func save_now() -> bool:
	if not _loaded:
		return false
	_save_in = SAVE_EVERY
	var content := {"time": Time.get_unix_time_from_system(), "bond": bond.points}
	for part in parts:
		content[part] = parts[part].to_save()
	for home in homes:
		if home.needs != needs:
			_pets[String(home.id)] = home.to_save()
	content["pets"] = _pets
	return SaveFile.write(save_path, content)


func _process(delta: float) -> void:
	if not _loaded:
		return
	for home in homes:
		home.needs.pass_time(minf(delta, 1.0) * (1.0 if home == visited else UNVISITED_PACE))
	_save_in -= delta
	if _save_in <= 0.0:
		save_now()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_GO_BACK_REQUEST]:
		save_now()
