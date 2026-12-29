class_name Decorator
extends Node3D
## Einrichten: Moebel antippen, ueber den Boden ziehen, drehen, wegraeumen, neue aufstellen.

signal selected_changed(piece: Furnishing.Placed)
signal said(text: String)

const STEP := 0.05
const TURN := PI / 4

@export var furnishing: Furnishing
@export var inventory: Inventory

var active := false:
	set(value):
		active = value
		_blocked = _find_blocked() if value else ([] as Array[Furnishing.Placed])
		if not value:
			select(null)
var selected: Furnishing.Placed
## Wie viele Stueck davon irgendwo stehen (es kann zwei Aquarien geben); setzt der Raum.
var count_placed: Callable = func(item: ItemData) -> int: return furnishing.count(item.id)

var _home: PetHome
var _grab := Vector2.ZERO
var _dragging := false
var _wanted := Vector2.ZERO
var _ring: MeshInstance3D
var _ring_material := StandardMaterial3D.new()
var _marks := UseMarks.new()
## Was schon vorher zugestellt war; darauf weist es nicht noch einmal hin.
var _blocked: Array[Furnishing.Placed] = []


func _ready() -> void:
	_ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring = MeshInstance3D.new()
	_ring.mesh = BoxMesh.new()
	_ring.material_override = _ring_material
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.visible = false
	add_child(_ring)
	add_child(_marks)


func use_home(home: PetHome) -> void:
	_home = home
	use(home.furnishing)


## Richtet das hier ein, etwa den Garten.
func use(which: Furnishing) -> void:
	active = false
	furnishing = which
	global_transform = furnishing.global_transform


func _process(_delta: float) -> void:
	if _home != null:
		global_transform = furnishing.global_transform
	if active:
		_marks.show_for(furnishing, selected, _wanted if _dragging else selected.spot if selected != null else Vector2.ZERO, selected.yaw if selected != null else 0.0)
	else:
		_marks.clear()


## Alles, an das gerade kein Tier herankommt.
func _find_blocked() -> Array[Furnishing.Placed]:
	return furnishing.placed.filter(func(piece: Furnishing.Placed) -> bool: return not furnishing.can_use(piece))


## Sagt Bescheid, wenn nach dem Umraeumen etwas zugestellt ist.
func _check_use() -> void:
	var now := _find_blocked()
	for piece in now:
		if not piece in _blocked:
			said.emit("Da kommt niemand an „%s“. Dreh es ein Stück, bis der Pfeil grün ist." % piece.data.title)
			break
	_blocked = now


func marks() -> UseMarks:
	return _marks


## Wie viele Stueck davon noch nicht im Raum stehen.
func in_storage(item: ItemData) -> int:
	return inventory.count(item.id) - int(count_placed.call(item)) if item is FurnitureData else 0


func select(piece: Furnishing.Placed) -> void:
	_drop()
	selected = piece
	_show_ring()
	selected_changed.emit(piece)


## true, wenn ein Moebel gegriffen wurde (sonst dreht sich die Kamera).
func press(from: Vector3, direction: Vector3) -> bool:
	var hit := furnishing.pick(from, direction)
	if hit.is_empty():
		return false
	if hit.piece != selected:
		select(hit.piece)
	var at: Variant = _floor(from, direction)
	if at == null:
		return false
	_grab = selected.spot - (at as Vector2)
	_wanted = selected.spot
	_dragging = true
	return true


func drag(from: Vector3, direction: Vector3) -> void:
	var at: Variant = _floor(from, direction)
	if _dragging and at != null:
		_wanted = furnishing.clamp_to_room(selected.data, ((at as Vector2) + _grab).snappedf(STEP), selected.yaw)
		selected.node.position = Vector3(_wanted.x, furnishing.height_of(selected.data) + furnishing.ground.call(_wanted) + 0.04, _wanted.y)
		selected.node.rotation.y = furnishing.yaw_at(selected.data, _wanted, selected.yaw)
		_show_ring()


func release() -> void:
	_drop()
	_show_ring()


func rotate_selected() -> void:
	if selected == null:
		return
	if selected.data.mounted:
		said.emit("Das hängt an der Wand. Zieh es an eine andere Stelle.")
		return
	# Passt es gedreht nicht genau hier, dann so nah wie moeglich
	var yaw := selected.yaw + TURN
	var spot := furnishing.clamp_to_room(selected.data, selected.spot, yaw)
	for ring in 12:
		for k in maxi(ring * 6, 1):
			var near := furnishing.clamp_to_room(selected.data, spot + Vector2.from_angle(TAU * k / maxi(ring * 6, 1)) * ring * 0.1, yaw)
			if furnishing.move(selected, near, yaw):
				_show_ring()
				_check_use()
				return
	said.emit("Zum Drehen ist hier kein Platz.")


func store_selected() -> void:
	if selected == null:
		return
	if not furnishing.can_remove(selected):
		said.emit("Das wird hier gebraucht. Du kannst es aber verschieben.")
		return
	var piece := selected
	select(null)
	furnishing.remove(piece)


## Stellt ein Moebel aus dem Lager auf.
func bring(item: FurnitureData, near: Vector2) -> bool:
	if in_storage(item) <= 0:
		return false
	var yaw := 0.0
	var spot := Vector2(NAN, NAN)
	# Quer passt es vielleicht noch; am liebsten so, dass man auch herankommt
	for turn: float in [0.0, PI / 2, PI, -PI / 2]:
		var found := furnishing.find_space(item, near, turn)
		if is_nan(found.x):
			continue
		var open := furnishing.use_sides(item, found, turn).all(func(side: Dictionary) -> bool: return side.free)
		if is_nan(spot.x) or open:
			spot = found
			yaw = turn
		if open:
			break
	if is_nan(spot.x):
		said.emit("Dafür ist hier gerade kein Platz.")
		return false
	select(furnishing.place(item, spot, yaw))
	_check_use()
	return true


func _drop() -> void:
	if _dragging:
		_dragging = false
		if not furnishing.move(selected, _wanted, selected.yaw):
			said.emit("Da ist kein Platz.")
			selected.node.position = Vector3(selected.spot.x, furnishing.height_of(selected.data) + furnishing.ground.call(selected.spot), selected.spot.y)
			selected.node.rotation.y = selected.yaw
		else:
			_check_use()


func _show_ring() -> void:
	_ring.visible = selected != null
	if selected != null:
		var at := _wanted if _dragging else selected.spot
		(_ring.mesh as BoxMesh).size = Vector3(selected.data.footprint.x + 0.12, 0.012, selected.data.footprint.y + 0.12)
		_ring.position = Vector3(at.x, furnishing.height_of(selected.data) + furnishing.ground.call(at) + (0.055 if selected.data.flat else 0.05), at.y)
		_ring.rotation.y = furnishing.yaw_at(selected.data, at, selected.yaw)
		_ring_material.albedo_color = Color(0.45, 0.8, 0.55, 0.5) if furnishing.fits(selected.data, at, selected.yaw, selected) else Color(0.93, 0.42, 0.38, 0.55)


func _floor(from: Vector3, direction: Vector3) -> Variant:
	var hit: Variant = Plane(Vector3.UP, selected.bounds.get_center().y if selected.data.is_up() else furnishing.height_of(selected.data)).intersects_ray(from, direction)
	return null if hit == null else Vector2(hit.x, hit.z)
