class_name GameState
extends Node
## Der gesamte Spielstand: Beduerfnisse, Inventar, Freundschaft und die Einrichtung. Laedt beim Start, speichert von
## selbst kurz nach Aenderungen, regelmaessig, und wenn die App in den Hintergrund geht.

signal loaded

## Nach einer Aenderung wird so schnell gespeichert, sonst in diesem Abstand (Sekunden).
const SAVE_SOON := 1.5
const SAVE_EVERY := 20.0

@export var save_path := "user://spielstand.json"
@export var start_coins := 120
## Gegenstand -> Anzahl beim ersten Start.
@export var start_items: Dictionary[StringName, int] = {}
@export var start_equipped: Array[StringName] = []

@export var needs: PetNeeds
@export var inventory: Inventory
@export var shop: Shop
@export var bond: Bond

## Weitere Teile des Spielstands: Name -> Objekt mit to_save() und from_save().
var parts: Dictionary[String, Object] = {}
var is_new_game := false
## Sekunden seit dem letzten Spielen.
var absence := 0.0

var _loaded := false
var _save_in := SAVE_EVERY


func _ready() -> void:
	parts.merge({"needs": needs, "inventory": inventory})
	inventory.changed.connect(save_soon)
	inventory.coins_changed.connect(save_soon.unbind(1))
	inventory.equipped_changed.connect(save_soon.unbind(2))
	# Gekauftes ist sofort sicher
	shop.bought.connect(save_now.unbind(1))


func load_game() -> void:
	var saved := SaveFile.read(save_path)
	is_new_game = saved.is_empty()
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
		bond.points = maxf(float(saved.get("bond", 0.0)), 0.0)
		# Eine verstellte Uhr darf nichts kaputt machen
		absence = maxf(Time.get_unix_time_from_system() - float(saved.get("time", 0.0)), 0.0)
		needs.pass_absence(absence)
	_loaded = true
	loaded.emit()


func save_soon() -> void:
	_save_in = minf(_save_in, SAVE_SOON)


func save_now() -> bool:
	if not _loaded:
		return false
	_save_in = SAVE_EVERY
	var content := {"time": Time.get_unix_time_from_system(), "bond": bond.points}
	for part in parts:
		content[part] = parts[part].to_save()
	return SaveFile.write(save_path, content)


func _process(delta: float) -> void:
	if not _loaded:
		return
	needs.pass_time(minf(delta, 1.0))
	_save_in -= delta
	if _save_in <= 0.0:
		save_now()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_GO_BACK_REQUEST]:
		save_now()
