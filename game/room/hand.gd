class_name RoomHand
extends Node3D
## Die Hand des Kindes im Raum: streichelt, haelt Buerste, Futter oder Spielzeug und bedient die Kamera.
##
## Maus: ziehen = streicheln oder drehen, Mausrad = Zoom, rechte Taste = umsehen.
## Touch: ein Finger wie die Maus, zwei Finger = Zoom und umsehen.

signal tool_changed(tool: ItemData)
signal food_bowl_tapped
## Ein Gehege im Wohnzimmer wurde angetippt.
signal enclosure_tapped(piece: Furnishing.Placed)

const TAP_PIXELS := 14.0
const TAP_SECONDS := 0.4

@export var rig: FollowCamera
@export var pet: Pet
@export var care: Care
@export var world: PetWorld
@export var decorator: Decorator

var home: PetHome
## Was die Hand gerade haelt; null = nur die Hand.
var tool: ItemData

var _held: Node3D
var _held_box := AABB()
var _pointer := Vector2.ZERO
## Finger oder Maus ist unten, und zwar im Raum, nicht auf einem Knopf.
var _pressed := false
var _on_pet := false
var _on_piece := false
var _moved := 0.0
var _pressed_for := 0.0
var _last_hit := {}
var _touches: Dictionary[int, Vector2] = {}
## Werkzeug wurde mit gedruecktem Finger vom Knopf in den Raum gezogen.
var _carrying := false
var _hover := 0.0


## Wendet sich einem Tier zu. Die Hand arbeitet in den Koordinaten seines Zuhauses.
func use_home(new_home: PetHome) -> void:
	hold(null)
	_cancel_press()
	home = new_home
	pet = home.pet
	care = home.care
	world = home.world
	global_transform = home.global_transform


## Nimmt etwas in die Hand. carrying = der Finger ist noch auf dem Knopf und zieht es gleich in den Raum.
func hold(item: ItemData, carrying := false) -> void:
	if _held != null:
		_held.queue_free()
		_held = null
	tool = item
	_carrying = carrying and item != null
	_pressed = false
	if item != null:
		_held = PropLook.create(item.model)
		_held_box = PropLook.bounds(_held)
		add_child(_held)
		_place_held(1.0)
	rig.set_close(item != null and item.category == ItemData.Category.CARE and home.comes_close_for_care())
	tool_changed.emit(item)


func _process(delta: float) -> void:
	_hover += delta
	if home != null:
		global_transform = home.global_transform
	if _pressed:
		_pressed_for += delta
	if _pressed and _on_pet:
		_stroke(delta)
	if _held != null:
		_place_held(1.0 - exp(-14.0 * delta))


func _input(event: InputEvent) -> void:
	# Beim Ziehen vom Knopf gehoeren die Ereignisse noch dem Knopf, deshalb hier mithoeren
	if not _carrying:
		return
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		_pointer = event.position
	elif (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT or event is InputEventScreenTouch) and not event.pressed:
		_carrying = false
		_pointer = event.position
		if tool != null and get_viewport().gui_get_hovered_control() == null:
			_use_at_pointer()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_on_touch(event)
	elif event is InputEventScreenDrag:
		_on_touch_drag(event)
	elif event is InputEventMagnifyGesture:
		rig.zoom(1.0 / event.factor)
	elif event is InputEventMouse and event.device != InputEvent.DEVICE_ID_EMULATION:
		_on_mouse(event)


func _on_mouse(event: InputEventMouse) -> void:
	if event is InputEventMouseMotion:
		_pointer = event.position
		if _pressed:
			_drag(event.relative)
		elif event.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
			rig.pan(event.relative)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_pointer = event.position
			if event.pressed:
				_press()
			else:
				_release()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			rig.zoom(1.0 / 1.1)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			rig.zoom(1.1)


func _on_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		_touches[event.index] = event.position
		if _touches.size() == 1:
			_pointer = event.position
			_press()
		else:
			_cancel_press()
	else:
		_touches.erase(event.index)
		if _touches.is_empty():
			_release()


func _on_touch_drag(event: InputEventScreenDrag) -> void:
	if not _touches.has(event.index):
		return
	if _touches.size() == 2:
		var before := _span()
		_touches[event.index] = event.position
		rig.zoom(before / maxf(_span(), 1.0))
		rig.pan(event.relative * 0.5)
	else:
		_touches[event.index] = event.position
		_pointer = event.position
		if _pressed:
			_drag(event.relative)


func _span() -> float:
	var points := _touches.values()
	return points[0].distance_to(points[1])


func _press() -> void:
	_pressed = true
	_moved = 0.0
	_pressed_for = 0.0
	_last_hit = {}
	var ray := _ray()
	_on_piece = decorator.active and decorator.press(ray[0], ray[1])
	_on_pet = not decorator.active and (tool == null or tool.category == ItemData.Category.CARE) and not _care_hit().is_empty() and _enclosure() == null


func _drag(relative: Vector2) -> void:
	_moved += relative.length()
	if _on_piece:
		var ray := _ray()
		decorator.drag(ray[0], ray[1])
	elif not _on_pet:
		rig.orbit(relative)


func _release() -> void:
	if not _pressed:
		return
	var tapped := _moved < TAP_PIXELS and _pressed_for < TAP_SECONDS
	_cancel_press()
	if decorator.active:
		if tapped and not _on_piece:
			decorator.select(null)
	elif tapped:
		if tool != null and tool.category != ItemData.Category.CARE:
			_use_at_pointer()
		else:
			_tap()


func _cancel_press() -> void:
	if _on_piece and _pressed:
		decorator.release()
	_pressed = false
	_on_pet = false


## Antippen mit leerer Hand: Das Vorderste gewinnt.
func _tap() -> void:
	var ray := _ray()
	var enclosure := _enclosure()
	if enclosure != null:
		enclosure_tapped.emit(enclosure)
		return
	var hit := _pet_hit()
	var at_home := _ray_to(world.furnishing)
	var bowl := world.feeding.pick(at_home[0], at_home[1])
	if home.tapped(ray[0], ray[1]):
		return
	if not hit.is_empty():
		care.stroke(null, 0.25, 1.0, hit)
	elif bowl == &"food":
		food_bowl_tapped.emit()
	elif bowl == &"water":
		care.give_water()
	elif _on_toy(ray):
		care.play_again()
	else:
		var around := _ray_to(home.surroundings())
		var piece := home.surroundings().pick(around[0], around[1])
		if not piece.is_empty() and piece.piece.data.role == &"bed" and not home.is_away():
			care.send_to_bed()
		elif piece.is_empty() or piece.piece.data.flat:
			var floor_hit := _on_plane(0.0)
			if floor_hit != Vector3.INF and floor_hit.length() < world.map.size.length() * 0.62:
				care.call_to(world.map.keep_inside(Vector2(floor_hit.x, floor_hit.z)))


## Das Gehege unter dem Finger, wenn davor nichts anderes steht.
func _enclosure() -> Furnishing.Placed:
	var ray := _ray_to(home.surroundings())
	var piece := home.surroundings().pick(ray[0], ray[1])
	if piece.is_empty() or not (piece.piece.data is HousingData or piece.piece.data.role == &"cage"):
		return null
	var hit := _pet_hit()
	var to_here := home.global_basis.x.length() / home.surroundings().global_basis.x.length()
	return piece.piece if hit.is_empty() or piece.distance < hit.distance * to_here else null


## Futter in den Napf, Spielzeug in den Raum.
func _use_at_pointer() -> void:
	var item := tool
	if item.category == ItemData.Category.FOOD:
		var ray := _ray_to(world.furnishing)
		if world.feeding.takes_food_at(ray[0], ray[1]):
			hold(null)
			care.feed(item)
		else:
			care.said.emit(home.animal.habitat.word(&"missed"))
	elif item.category == ItemData.Category.TOY:
		var at := _on_plane(0.0)
		if at == Vector3.INF:
			return
		var spot := world.map.nearest_free(world.map.keep_inside(Vector2(at.x, at.z)))
		hold(null)
		care.play_with(item, Vector3(spot.x, 0.9, spot.y), Vector3.ZERO)


func _stroke(delta: float) -> void:
	var hit := _care_hit()
	if hit.is_empty():
		_last_hit = {}
		return
	if not _last_hit.is_empty():
		# Nur echte Bewegung der Hand zaehlt, nicht das Atmen des Tiers
		var meters: float = hit.position.distance_to(_last_hit.position) if _moved != _last_hit.moved else 0.0
		if meters > 0.0 and not care.stroke(tool, meters, delta, hit):
			hold(null)
	hit.moved = _moved
	_last_hit = hit


func _place_held(t: float) -> void:
	var goal := Transform3D.IDENTITY
	var bob := sin(_hover * 3.0) * 0.02
	var camera_yaw := rig.rotation.y - global_rotation.y
	var right := (global_basis.inverse() * rig.camera.global_basis.x).normalized()
	var above := (global_basis.inverse() * rig.camera.global_basis.y).normalized()
	if tool.category == ItemData.Category.CARE:
		var hit := _care_hit() if _pressed else {}
		var brush := not tool.is_consumable()
		if not home.comes_close_for_care():
			# An der Scheibe: flach aufgelegt, sonst wartet es davor
			var place := hit if not hit.is_empty() else home.care_target(tool, to_local(rig.camera.global_position), (to_local(rig.global_position + rig.global_basis.x * 0.12) - to_local(rig.camera.global_position)).normalized())
			if place.is_empty():
				return
			goal = Transform3D(Basis(Vector3.UP.cross(place.normal).normalized(), Vector3.UP, place.normal), place.position + place.normal * (0.24 if not hit.is_empty() else 0.7 + bob))
		elif hit.is_empty():
			# Wartet neben dem Kopf, gut sichtbar
			goal.origin = pet.head_position() + right * 0.62 + Vector3.UP * (0.1 + bob)
			goal.basis = Basis(Vector3.UP, camera_yaw) * Basis(Vector3.RIGHT, 0.9 if brush else 0.0)
		elif brush:
			# Borsten (-Y) zum Fell, Griff vom Kopf weg
			var up: Vector3 = hit.normal
			var along := above.slide(up).normalized()
			goal = Transform3D(Basis(up.cross(along).normalized(), up, along), hit.position + up * 0.02)
			goal.basis = goal.basis.orthonormalized()
		else:
			goal.origin = hit.position + hit.normal * 0.22 + Vector3.UP * 0.05
			goal.basis = Basis(Vector3.UP, camera_yaw) * Basis(Vector3.BACK, 2.0)
	elif _carrying:
		var ray := _ray()
		var over := _on_plane(0.35)
		goal.origin = over if over != Vector3.INF and over.distance_to(ray[0]) * global_basis.x.length() < 11.0 else ray[0] + ray[1] * rig.camera.position.z * 0.55 / global_basis.x.length()
		goal.basis = Basis(Vector3.UP, camera_yaw)
	elif tool.category == ItemData.Category.FOOD:
		goal.origin = world.feeding.food_position() + Vector3.UP * (0.42 + bob)
		goal.basis = Basis(Vector3.UP, camera_yaw)
	else:
		goal.origin = to_local(rig.global_position) + Vector3.UP * (0.7 + bob) + right * 0.9
		goal.basis = Basis(Vector3.UP, camera_yaw)
	if t >= 1.0:
		_held.transform = goal
	else:
		_held.transform = _held.transform.orthonormalized().interpolate_with(goal, t)


## Strahl unter dem Finger in den Koordinaten des Zuhauses.
func _ray() -> Array[Vector3]:
	return _ray_to(self)


func _ray_to(node: Node3D) -> Array[Vector3]:
	var to_home := node.global_transform.affine_inverse()
	return [to_home * rig.camera.project_ray_origin(_pointer), (to_home.basis * rig.camera.project_ray_normal(_pointer)).normalized()]


func _pet_hit() -> Dictionary:
	var ray := _ray()
	return pet.touch(ray[0], ray[1])


## Wo die leere Hand oder das Werkzeug gerade etwas bewirkt.
func _care_hit() -> Dictionary:
	var ray := _ray()
	return home.care_target(tool, ray[0], ray[1])


func _on_plane(height: float) -> Vector3:
	var ray := _ray()
	var hit: Variant = Plane(Vector3.UP, height).intersects_ray(ray[0], ray[1])
	return Vector3.INF if hit == null else hit


func _on_toy(ray: Array[Vector3]) -> bool:
	if world.toys == null or not world.toys.has_toy():
		return false
	var center := Vector3(world.toys.spot().x, 0.12, world.toys.spot().y)
	var along := (center - ray[0]).dot(ray[1])
	return (ray[0] + ray[1] * along).distance_to(center) < 0.24
