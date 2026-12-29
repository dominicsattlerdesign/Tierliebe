class_name RoomHand
extends Node3D
## Die Hand des Kindes im Raum: streichelt, haelt Buerste, Futter oder Spielzeug und bedient die Kamera.
##
## Maus: ziehen = streicheln oder drehen, Mausrad = Zoom, rechte Taste = umsehen.
## Touch: ein Finger wie die Maus, zwei Finger = Zoom und umsehen.
## Mit einem Spielzeug (ToyData) in der Hand fuehrt Maus oder Finger das Spielzeug (ToyGuide); die Kamera bleibt stehen.

signal tool_changed(tool: ItemData)
signal food_bowl_tapped
## Ein Gehege im Wohnzimmer wurde angetippt.
signal enclosure_tapped(piece: Furnishing.Placed)

const TAP_PIXELS := 14.0
const TAP_SECONDS := 0.4
## Ein Finger verdeckt, worauf er zeigt: Das Spielzeug laeuft so viele Bildpunkte darueber.
const ABOVE_FINGER := 58.0

@export var rig: FollowCamera
@export var pet: Pet
@export var care: Care
@export var world: PetWorld
@export var decorator: Decorator

## Fuehrt Spielzeug durchs Zimmer; setzt der Raum.
var guide: ToyGuide:
	set(value):
		guide = value
		guide.chosen.connect(_on_toy_chosen)
## Das Kind haelt gerade den Fuehrstrick; setzt die Oberflaeche.
var leading: Lead:
	set(value):
		if value != leading:
			_cancel_press()
			leading = value
var home: PetHome
var outdoors: Outdoors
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
## Zuletzt kam die Eingabe von einem Finger, nicht von der Maus.
var _finger := false
## Maus oder Finger fuehrt gerade ein Spielzeug.
var _guiding := false
## Zieht gerade am Strick.
var _pulling := false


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
	_guiding = false
	if item is ToyData:
		rig.set_close(false)
		if guide.item() != item:
			if not guide.go_where(item) or not guide.take(item, _in_view()):
				tool = null
				_carrying = false
				tool_changed.emit(null)
				return
		tool_changed.emit(item)
		return
	if guide != null:
		guide.finish()
	if item != null:
		_held = PropLook.create(item.model)
		_held_box = PropLook.bounds(_held)
		add_child(_held)
		_place_held(1.0)
	rig.set_close(item != null and item.category == ItemData.Category.CARE and home.comes_close_for_care())
	tool_changed.emit(item)


## Das Fuehren beginnt oder ist vorbei (abgelegt, weggeraeumt).
func _on_toy_chosen(item: ToyData) -> void:
	rig.still = item != null
	if item == null and tool is ToyData:
		tool = null
		_carrying = false
		_guiding = false
		tool_changed.emit(null)


## Mitten im Bild, wo ein Spielzeug aus dem Inventar erscheint.
func _in_view() -> Vector2:
	var at := guide.to_local(rig.global_position)
	return Vector2(at.x, at.z)


## Zieht am Strick dorthin, wohin Maus oder Finger zeigen. Zeigen sie in den Himmel, eben weit nach vorn.
func _pull() -> void:
	var at := _pointer - Vector2(0.0, ABOVE_FINGER * 0.5 if _finger else 0.0)
	var from := rig.camera.project_ray_origin(at)
	var way := rig.camera.project_ray_normal(at)
	var hit: Variant = Plane.PLANE_XZ.intersects_ray(from, way)
	leading.pull_to(hit if hit != null else from + Vector3(way.x, 0, way.z) * 30.0)


## Fuehrt das Spielzeug dorthin, wohin Maus oder Finger zeigen.
func _guide_toy() -> void:
	var at := _pointer - Vector2(0.0, ABOVE_FINGER if _finger else 0.0)
	var ray := _ray_to(guide, at)
	guide.point_at(ray[0], ray[1])


## Liegt unter Maus oder Finger ein Spielzeug, nimmt die Hand es auf.
func _take_toy() -> bool:
	if guide == null or decorator.active or tool != null and not tool is ToyData:
		return false
	if guide.is_holding():
		return true
	var ray := _ray_to(guide)
	var found := guide.toy_under(ray[0], ray[1], home.host())
	if found == null:
		return false
	if found == guide.toy:
		guide.grab_again()
	else:
		if not guide.take(found.item, found.spot()):
			return false
		tool = found.item
		tool_changed.emit(tool)
	return true


func _process(delta: float) -> void:
	_hover += delta
	if home != null:
		global_transform = home.global_transform
	if _pressed:
		_pressed_for += delta
	if _pressed and _on_pet:
		_stroke(delta)
	if _pulling:
		# Die Kamera laeuft mit, also zeigt derselbe Finger bald woandershin
		_pull()
	if _held != null:
		_place_held(1.0 - exp(-14.0 * delta))


func _input(event: InputEvent) -> void:
	# Beim Ziehen vom Knopf gehoeren die Ereignisse noch dem Knopf, deshalb hier mithoeren
	if not _carrying:
		return
	_finger = event.device == InputEvent.DEVICE_ID_EMULATION or event is InputEventScreenDrag or event is InputEventScreenTouch
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		_pointer = event.position
		if tool is ToyData and get_viewport().gui_get_hovered_control() == null:
			_guide_toy()
	elif (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT or event is InputEventScreenTouch) and not event.pressed:
		_carrying = false
		_pointer = event.position
		if tool is ToyData:
			# Nur angetippt: Es bleibt in der Hand. Ins Zimmer gezogen: Ein Ball rollt jetzt los
			if get_viewport().gui_get_hovered_control() == null:
				guide.let_go()
		elif tool != null and get_viewport().gui_get_hovered_control() == null:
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
	_finger = false
	if event is InputEventMouseMotion:
		_pointer = event.position
		if _pressed:
			_drag(event.relative)
		elif guide != null and guide.is_holding() and not event.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
			# Mit der Maus folgt es auch ohne gedrueckte Taste
			_guide_toy()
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
	_finger = true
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
	if leading != null and not decorator.active:
		_pulling = true
		return
	_guiding = _take_toy()
	if _guiding:
		_guide_toy()
		return
	var ray := _ray()
	_on_piece = decorator.active and decorator.press(ray[0], ray[1])
	_on_pet = not decorator.active and (tool == null or tool.category == ItemData.Category.CARE) and not _care_hit().is_empty() and _enclosure() == null


func _drag(relative: Vector2) -> void:
	_moved += relative.length()
	if _guiding:
		_guide_toy()
	elif _on_piece:
		var ray := _ray()
		decorator.drag(ray[0], ray[1])
	elif not _on_pet and not _pulling:
		rig.orbit(relative)


func _release() -> void:
	if not _pressed:
		return
	var tapped := _moved < TAP_PIXELS and _pressed_for < TAP_SECONDS
	var guided := _guiding
	var pulled := _pulling
	_cancel_press()
	if pulled:
		return
	if guided:
		guide.let_go()
		return
	if decorator.active:
		if tapped and not _on_piece:
			decorator.select(null)
	elif tapped:
		if tool != null and tool.category != ItemData.Category.CARE and not tool is ToyData:
			_use_at_pointer()
		else:
			_tap()


func _cancel_press() -> void:
	if _on_piece and _pressed:
		decorator.release()
	_pressed = false
	_on_pet = false
	_guiding = false
	if _pulling:
		_pulling = false
		leading.let_go()


## Die Einrichtung des Bereichs, den man gerade sieht.
func _surroundings() -> Furnishing:
	if outdoors == null or outdoors.is_with(home):
		return home.surroundings()
	return outdoors.garden.furnishing if outdoors.is_shown else outdoors.homes[0].furnishing


## Antippen mit leerer Hand: Das Vorderste gewinnt.
func _tap() -> void:
	var ray := _ray()
	var enclosure := _enclosure()
	if enclosure != null:
		enclosure_tapped.emit(enclosure)
		return
	var in_world := _ray_to(outdoors.homes[0]) if outdoors != null else ([] as Array[Vector3])
	if outdoors != null and not outdoors.is_with(home):
		# Das Tier ist noch im anderen Bereich: Ein Tipp ruft es her
		if outdoors.door_hit(in_world[0], in_world[1]):
			outdoors.go(not outdoors.is_shown)
		elif home.outing != null:
			outdoors.go(outdoors.is_shown)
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
	else:
		var around := _ray_to(_surroundings())
		var piece := _surroundings().pick(around[0], around[1])
		if not piece.is_empty() and piece.piece.data.role == &"bed" and (not home.is_away() or home.is_outside()):
			care.send_to_bed()
		elif piece.is_empty() and outdoors != null and outdoors.door_hit(in_world[0], in_world[1]):
			outdoors.go(not outdoors.is_shown)
		elif piece.is_empty() or piece.piece.data.flat:
			var floor_hit := _on_plane(0.0)
			if floor_hit != Vector3.INF and Vector2(floor_hit.x, floor_hit.z).distance_to(world.map.origin) < world.map.size.length() * 0.62:
				care.call_to(world.map.keep_inside(Vector2(floor_hit.x, floor_hit.z)))


## Das Gehege unter dem Finger, wenn davor nichts anderes steht.
func _enclosure() -> Furnishing.Placed:
	var ray := _ray_to(_surroundings())
	var piece := _surroundings().pick(ray[0], ray[1])
	if piece.is_empty() or not (piece.piece.data is HousingData or piece.piece.data.role == &"cage"):
		return null
	var hit := _pet_hit()
	var to_here := home.global_basis.x.length() / _surroundings().global_basis.x.length()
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


func _ray_to(node: Node3D, at := _pointer) -> Array[Vector3]:
	var to_home := node.global_transform.affine_inverse()
	return [to_home * rig.camera.project_ray_origin(at), (to_home.basis * rig.camera.project_ray_normal(at)).normalized()]


func _pet_hit() -> Dictionary:
	var ray := _ray()
	if not pet.is_visible_in_tree():
		return {}
	return pet.touch(ray[0], ray[1])


## Wo die leere Hand oder das Werkzeug gerade etwas bewirkt.
func _care_hit() -> Dictionary:
	var ray := _ray()
	if not pet.is_visible_in_tree():
		return {}
	return home.care_target(tool, ray[0], ray[1])


func _on_plane(height: float) -> Vector3:
	var ray := _ray()
	var hit: Variant = Plane(Vector3.UP, height).intersects_ray(ray[0], ray[1])
	return Vector3.INF if hit == null else hit
