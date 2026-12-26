class_name LivingRoom
extends Node3D
## Setzt das Wohnzimmer zusammen: verbindet Spielstand, Raum, Tier und Oberflaeche. Die Teile kennen einander nur
## ueber ihre Exporte; Spielregeln stehen hier keine.

## Einrichtung beim ersten Start: id, x, z, Drehung in Grad.
const START_ROOM := [
	["sofa", -1.5, -2.72, 0.0], ["lamp", 0.85, -3.05, 0.0], ["shelf", 2.1, -3.18, 0.0], ["rug_round", -0.1, 0.2, 0.0],
	["dresser", -3.9, 0.3, 90.0], ["plant", -3.95, -3.05, 0.0], ["food_mat", -3.85, 2.15, 90.0],
	["bed_basic", 3.42, -1.6, -90.0], ["armchair", 3.3, 1.75, -65.0],
]

@export var state: GameState
@export var world: PetWorld
@export var pet: Pet
@export var brain: PetBrain
@export var shell: RoomShell
@export var furnishing: Furnishing
@export var feeding: FeedingPlace
@export var toys: ToyBox
@export var rig: FollowCamera
@export var care: Care
@export var effects: RoomEffects
@export var hud: Hud
@export var sounds: RoomSounds


func _ready() -> void:
	if OS.has_feature("mobile"):
		_ease_for_phones()
	var map := RoomMap.new(shell.size, pet.animal.walk_radius)
	furnishing.room_size = shell.size
	world.map = map
	world.feeding = feeding
	world.toys = toys
	world.furnishing = furnishing
	world.camera = rig.camera
	toys.map = map
	pet.walker.room = map
	pet.walker.ground = world.ground_height
	rig.target = pet.model
	furnishing.changed.connect(_on_furniture_changed)
	care.sparkled.connect(effects.sparkle)
	brain.find(^"Beg").asking.connect(func(need: StringName) -> void:
		hud.say("%s hat Hunger." % care.pet_name if need == &"hunger" else "%s hat Durst." % care.pet_name, 4.0))

	state.parts.merge({"furniture": furnishing, "feeding": feeding, "toys": toys, "sounds": sounds})
	state.load_game()
	if furnishing.placed.is_empty():
		for entry: Array in START_ROOM:
			var data: FurnitureData = Catalog.find(StringName(entry[0]))
			if state.inventory.count(data.id) == 0:
				state.inventory.add(data.id)
			furnishing.place(data, Vector2(entry[1], entry[2]), deg_to_rad(entry[3]), false)
	for surface in [shell.wallpaper, shell.flooring]:
		if not state.inventory.owns(surface.id):
			state.inventory.add(surface.id)
		if state.inventory.equipped(surface.slot) == null:
			state.inventory.equip(surface)
		shell.use(state.inventory.equipped(surface.slot) as SurfaceData)
	state.inventory.equipped_changed.connect(func(_slot: StringName, item: ItemData) -> void: shell.use(item as SurfaceData))
	furnishing.changed.connect(state.save_soon)
	sounds.mode_changed.connect(state.save_soon.unbind(1))
	feeding.rebuild()
	pet.wear_collar(state.inventory.equipped(&"collar"))
	pet.place(map.nearest_free(Vector2(0.2, 0.7)), deg_to_rad(20.0))
	rig.snap()
	hud.show_state()
	brain.start()
	_greet()


## Auf Handys: hoechstens 1080 Punkte auf der kurzen Seite rechnen und ein Licht weniger.
func _ease_for_phones() -> void:
	var view := get_viewport()
	var short := minf(get_window().size.x, get_window().size.y)
	view.scaling_3d_scale = clampf(1080.0 / maxf(short, 1.0), 0.5, 1.0)
	$Lights/FillLight.visible = false
	($Lights/KeyLight as DirectionalLight3D).light_angular_distance = 0.0
	($WorldEnvironment as WorldEnvironment).environment.ambient_light_energy *= 1.12
	hud.show_frame_rate = true


func _greet() -> void:
	if state.is_new_game:
		hud.say("Das ist %s. Streichle das weiche Fell!" % care.pet_name, 6.0)
	else:
		care.call_to_player()
		if state.absence > 3600.0:
			hud.say("%s hat dich vermisst!" % care.pet_name, 5.0)


func _on_furniture_changed() -> void:
	world.map.set_obstacles(furnishing.obstacles())
	var place := furnishing.find_role(&"feeding")
	if place != null:
		feeding.position = Vector3(place.spot.x, 0.0, place.spot.y)
		feeding.rotation.y = place.yaw
	# Ein laufender Weg koennte jetzt durch ein Moebel fuehren
	if brain.current != null and pet.walker.is_busy():
		brain.interrupt()


func decorator() -> Decorator:
	return hud.decorator


func hand() -> RoomHand:
	return hud.hand
