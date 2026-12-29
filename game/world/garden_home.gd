class_name GardenHome
extends PetHome
## Das Zuhause eines Tiers, das im Garten lebt (HabitatData.lives_outside). Seine Moebel stehen auf der Wiese zwischen
## allem anderen; dorthin fuehrt es Outing. Kommt es zu Besuch ins Haus, laeuft es dort zwischen denselben Moebeln herum
## wie der Fuchs.

## Die Einrichtung des Wohnzimmers; gehoert nicht ihm.
var living_room: Furnishing


func connect_parts(camera: Camera3D) -> void:
	furnishing = living_room
	size = living_room.room_size
	(feeding as CageFeeding).furnishing = furnishing
	super(camera)
	(feeding as CageFeeding).map = map
	_on_furniture_changed()


func has_own_furnishing() -> bool:
	return false


## Im Haus hat es keinen eigenen Futterplatz.
func _arrange() -> void:
	pass


func to_save() -> Dictionary:
	var out := super()
	out.erase("furniture")
	return out


func from_save(saved: Dictionary) -> void:
	var own := saved.duplicate()
	own.erase("furniture")
	super(own)
