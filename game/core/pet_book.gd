class_name PetBook
extends RefCounted
## Das Buch der Tiere: Jedes hat eine eigene ID, eine Tierart und einen Namen, streng getrennt. Alles andere im Spiel
## merkt sich nur die ID; der Name darf sich jederzeit aendern, auch zwei Tiere mit gleichem Namen stoeren nicht.
## Kennt keine einzelnen Tierarten.

signal renamed(pet: Entry)
## Es sieht anders aus.
signal repainted(pet: Entry)

const LONGEST := 14


class Entry:
	## Bleibt fuer immer gleich. Das erste Tier einer Art heisst wie die Art ("hamster"), weitere "hamster_2" und so fort;
	## so passen auch Freundschaften und Spielstaende aus der Zeit davor.
	var id: StringName
	var species: StringName
	var name := ""
	## Hat das Kind den Namen selbst bestaetigt?
	var named := false
	## Ausgesuchtes Aussehen: Bereich (LookPart.id) -> Wahl (LookData.id); was fehlt, ist die erste Wahl.
	var look: Dictionary[StringName, StringName] = {}

	func to_save() -> Dictionary:
		return {"id": String(id), "species": String(species), "name": name, "named": named, "look": look}

var _pets: Array[Entry] = []


func all() -> Array[Entry]:
	return _pets.duplicate()


func find(id: StringName) -> Entry:
	for pet in _pets:
		if pet.id == id:
			return pet
	return null


func of_species(species: StringName) -> Array[Entry]:
	return _pets.filter(func(pet: Entry) -> bool: return pet.species == species)


## Traegt ein neues Tier ein; es heisst erst einmal wie vorgeschlagen.
func add(species: StringName, suggestion: String) -> Entry:
	var pet := Entry.new()
	pet.species = species
	pet.id = species
	var number := 1
	while find(pet.id) != null:
		number += 1
		pet.id = StringName("%s_%d" % [species, number])
	pet.name = tidy(suggestion)
	_pets.append(pet)
	return pet


## Der erste Vorschlag, den noch kein Tier traegt.
func unused(ideas: Array[String]) -> String:
	for idea in ideas:
		if not _pets.any(func(pet: Entry) -> bool: return pet.name == idea):
			return idea
	return "%s %d" % [ideas[0], _pets.size()] if not ideas.is_empty() else ""


## Der Eintrag des ersten Tiers dieser Art; wer noch keinen hat (alter Spielstand), bekommt ihn jetzt.
func first_of(species: StringName, suggestion: String) -> Entry:
	var known := of_species(species)
	return known[0] if not known.is_empty() else add(species, suggestion)


## Gibt einem Tier einen Namen; false, wenn vom Namen nichts uebrig bleibt.
func rename(pet: Entry, wanted: String) -> bool:
	var tidied := tidy(wanted)
	if tidied == "":
		return false
	pet.name = tidied
	pet.named = true
	renamed.emit(pet)
	return true


func paint(pet: Entry, look: Dictionary[StringName, StringName]) -> void:
	if pet.look != look:
		pet.look = look.duplicate()
		repainted.emit(pet)


## Ohne Steuerzeichen und doppelte Leerzeichen, nicht zu lang; leer, wenn kein Buchstabe und keine Ziffer darin ist.
static func tidy(text: String) -> String:
	var out := ""
	for letter in text:
		if letter == "%" or letter.unicode_at(0) < 32 or letter.unicode_at(0) == 127:
			letter = " "
		if letter != " " or not out.ends_with(" "):
			out += letter
	out = out.strip_edges().left(LONGEST).strip_edges()
	for letter in out:
		if letter.to_upper() != letter.to_lower() or letter.is_valid_int():
			return out
	return ""


func to_save() -> Dictionary:
	return {"pets": _pets.map(func(pet: Entry) -> Dictionary: return pet.to_save())}


func from_save(saved: Dictionary) -> void:
	_pets.clear()
	var stored: Variant = saved.get("pets")
	if not stored is Array:
		return
	for entry: Variant in stored:
		if not entry is Dictionary or str(entry.get("id", "")) == "" or str(entry.get("species", "")) == "" or find(StringName(str(entry.id))) != null:
			continue
		var pet := Entry.new()
		pet.id = StringName(str(entry.id))
		pet.species = StringName(str(entry.species))
		pet.name = tidy(str(entry.get("name", "")))
		pet.named = entry.get("named") == true and pet.name != ""
		# Bis Prototyp 37 gab es nur Fell und Augen der Katze, jedes fuer sich
		var look: Variant = entry.get("look", {"coat": entry.get("coat", ""), "eyes": entry.get("eyes", "")})
		for part: Variant in look if look is Dictionary else {}:
			if str(look[part]) != "":
				pet.look[StringName(str(part))] = StringName(str(look[part]))
		_pets.append(pet)
