class_name Enclosure
extends PetHome
## Ein Gehege, das als Moebel im Wohnzimmer steht, etwa der Hamsterkaefig. Innen gelten eigene Meter, in denen das
## Tier so gross ist wie seine Modelldatei; scale_in_room verkleinert alles zusammen.

@export var scale_in_room := 0.24
## Hoehe des Kaefigbodens ueber dem Zimmerboden.
@export var floor_height := 0.56

## Einrichtung des Wohnzimmers, in der das Gehege als Moebel steht.
var stands_in: Furnishing
## Die Eckpfosten; SeeThrough blendet sie aus, wenn einer das Tier verdeckt.
var posts: Array[Furnishing.Placed] = []

var _bedding: BeddingData
var _floor: Node3D
var _floor_materials: Array[StandardMaterial3D] = []


## Stellt beim Einzug die Grundausstattung auf.
func furnish() -> void:
	for entry: Array in animal.habitat.start_layout:
		furnishing.place(Catalog.find(StringName(str(entry[0]))) as FurnitureData, Vector2(entry[1], entry[2]), deg_to_rad(entry[3]), false)


func connect_parts(camera: Camera3D) -> void:
	super(camera)
	if feeding is CageFeeding:
		(feeding as CageFeeding).map = map
	# Das Tier ist kleiner im Bild, als seine eigenen Meter vermuten lassen
	var quality := pet.model.get_node_or_null(^"FurQuality") as FurQuality
	if quality != null:
		quality.full_detail_distance *= scale_in_room
	needs.changed.connect(func(need: StringName, _value: float) -> void:
		if need == &"cleanliness":
			_show_dirt())
	_follow_piece()
	_find_posts()


## Etwas mit festem Platz wird benutzt, etwa Einstreu.
func use(item: ItemData) -> void:
	if item is BeddingData:
		use_bedding(item)


func use_bedding(item: BeddingData) -> void:
	if item == null or item == _bedding:
		return
	_bedding = item
	if _floor != null:
		_floor.queue_free()
	_floor = PropLook.create(item.floor_model)
	add_child(_floor)
	_floor_materials.clear()
	for mesh in PropLook.meshes(_floor):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mesh.mesh.get_surface_count():
			var own := mesh.get_surface_override_material(i).duplicate() as StandardMaterial3D
			mesh.set_surface_override_material(i, own)
			_floor_materials.append(own)
	_show_dirt()


func bedding() -> BeddingData:
	return _bedding


func _process(_delta: float) -> void:
	_follow_piece()


## Das Moebel, in dem dieses Gehege steckt.
func piece_in_room() -> Furnishing.Placed:
	return animal.habitat.find_piece(stands_in) if stands_in != null else null


func _follow_piece() -> void:
	var piece := piece_in_room()
	if piece != null:
		transform = piece.node.transform * Transform3D(Basis.from_scale(Vector3.ONE * scale_in_room), Vector3.UP * floor_height)


func _find_posts() -> void:
	var piece := piece_in_room()
	if piece == null:
		return
	for mesh in PropLook.meshes(piece.node):
		if mesh.name.begins_with("post"):
			var post := Furnishing.Placed.new()
			post.node = mesh
			post.bounds = mesh.get_aabb()
			posts.append(post)


func _on_furniture_changed() -> void:
	super()
	# Steht das Tier jetzt mitten in einem Moebel, rueckt es daneben
	if brain.current != null and not map.is_free(pet.spot()) and map.door_of(pet.spot()) == Vector2.INF:
		pet.place(map.nearest_free(pet.spot()), pet.model.rotation.y)
		brain.interrupt()


func _arrange() -> void:
	feeding.rebuild()


## Alte Einstreu wird stumpf und dunkler.
func _show_dirt() -> void:
	var dirt := 1.0 - smoothstep(10.0, 70.0, needs.value(&"cleanliness"))
	for material in _floor_materials:
		material.albedo_color = PropLook.CALM.lerp(PropLook.CALM * Color(0.72, 0.62, 0.48), dirt)
