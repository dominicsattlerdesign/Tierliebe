class_name TankMate
extends PetHome
## Ein weiterer Fisch in einem Aquarium: eigene Beduerfnisse, Freundschaft, Name und Verhalten. Einrichtung, Futter,
## Wasser, Technik und Licht gehoeren dem Aquarium, in dem er lebt; Sauberkeit und Wasser gelten fuer alle gemeinsam.

const SHARED: Array[StringName] = [&"cleanliness", &"water"]

var aquarium: Aquarium


func host() -> PetHome:
	return aquarium


func inmates() -> Array[PetHome]:
	return aquarium.inmates()


## Vor prepare(): in welches Becken er zieht.
func move_into(new_aquarium: Aquarium) -> void:
	aquarium = new_aquarium
	furnishing = aquarium.furnishing
	feeding = aquarium.feeding
	size = aquarium.size


## Nach dem Laden: Ab jetzt sind Scheiben und Wasser fuer alle gleich.
func settle() -> void:
	for need in SHARED:
		needs.steady_pace[need] = 0.0
		needs.set_value(need, aquarium.needs.value(need))
	needs.changed.connect(func(need: StringName, value: float) -> void:
		if need in SHARED:
			aquarium.needs.set_value(need, value))
	aquarium.needs.changed.connect(func(need: StringName, value: float) -> void:
		if need in SHARED:
			needs.set_value(need, value))


func _make_map() -> RoomMap:
	return aquarium.map_for(animal)


## Das Becken ist jetzt ein anderes.
func fit() -> void:
	size = aquarium.size
	map = _make_map()
	world.map = map
	pet.walker.room = map
	if brain.current != null:
		pet.place(pet.spot(), pet.model.rotation.y)
		brain.interrupt()


func _on_furniture_changed() -> void:
	Aquarium.make_way(self)


func view() -> CameraView:
	return aquarium.view()


func care_target(tool: ItemData, from: Vector3, direction: Vector3) -> Dictionary:
	return super(tool, from, direction) if tool == null else aquarium.care_target(tool, from, direction)


func comes_close_for_care() -> bool:
	return false


func tapped(from: Vector3, direction: Vector3) -> bool:
	return aquarium.tapped_by(self, from, direction)


func to_save() -> Dictionary:
	return {"needs": needs.to_save(), "bond": bond.points}


func from_save(saved: Dictionary) -> void:
	if saved.get("needs") is Dictionary:
		needs.from_save(saved.needs)
	bond.points = maxf(float(saved.get("bond", 0.0)), 0.0)
