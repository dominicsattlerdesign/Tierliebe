class_name ToyGuide
extends Node3D
## Die Hand des Kindes am Spielzeug: nimmt es auf, fuehrt es durchs Zimmer, wirft es und legt es ab. Weiss nichts von
## Tieren und nichts von Maus oder Finger; RoomHand sagt nur, wohin gezeigt wird. Orte im Wohnzimmer.

## Ein Spielzeug ist dran; null = keins mehr.
signal chosen(item: ToyData)
signal thrown(toy: LooseToy)
signal put_down(toy: LooseToy)
signal said(text: String)

const FASTEST := 5.5
## Langsamer losgelassen wird ein Ball nur hingelegt.
const THROW_FROM := 0.55
const FREE := Color("2f9c82")
const BLOCKED := Color("e4574a")

var toys: ToyBox
var camera: Camera3D
## Mit diesem spielt das Kind gerade; auch ein geworfener Ball gehoert noch dazu.
var toy: LooseToy

var _goal := Vector2.ZERO
var _speed := Vector2.ZERO
var _wand: FeatherWand
var _marker: MeshInstance3D
var _marker_look := StandardMaterial3D.new()
## So lange kommt es schon nicht voran.
var _stuck := 0.0
var _detour := Vector2.INF
## So lange zieht das Kind schon an etwas, das ein Tier festhaelt.
var _tugging := 0.0
var _clock := 0.0


func _ready() -> void:
	_marker = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.82
	ring.outer_radius = 1.0
	ring.rings = 40
	ring.ring_segments = 6
	_marker.mesh = ring
	_marker_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_marker_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_marker.material_override = _marker_look
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.visible = false
	add_child(_marker)


func item() -> ToyData:
	return toy.item as ToyData if toy != null else null


func is_holding() -> bool:
	return toy != null and toy.in_hand


## Nimmt ein Spielzeug in die Hand, aus dem Inventar oder vom Boden.
func take(which: ToyData, at: Vector2) -> void:
	if toy != null and toy.item != which:
		finish()
	var there := toys.ground.keep_inside(at)
	var known := toys.find(which)
	toy = toys.bring(which, Vector3(there.x, 1.0, there.y))
	if known == null:
		toy.rotation.y = 0.0
	_goal = there
	_grab()
	chosen.emit(which)


## Greift das Spielzeug, das schon dran ist, wieder auf (ein geworfener Ball).
func grab_again() -> void:
	if toy != null:
		_goal = toy.spot()
		_grab()


func _grab() -> void:
	toy.in_hand = true
	toy.speed = Vector3.ZERO
	_speed = Vector2.ZERO
	_stuck = 0.0
	_detour = Vector2.INF
	if item().held_model != null and _wand == null:
		_wand = FeatherWand.new(item().held_model)
		add_child(_wand)
		_wand.start_at(toy.position + Vector3.UP * 0.3)
	toy.visible = _wand == null


## Wohin das Kind zeigt: ein Strahl in den Koordinaten dieses Knotens.
func point_at(from: Vector3, direction: Vector3) -> void:
	if is_holding():
		_goal = toys.ground.aim(from, direction, item().girth)


## Trifft der Strahl dieses oder ein anderes liegendes Spielzeug?
func toy_under(from: Vector3, direction: Vector3) -> LooseToy:
	var best: LooseToy
	var nearest := INF
	for one in toys.lying:
		if one.in_hand or not one.item is ToyData:
			continue
		var center := one.position + Vector3.UP * (0.0 if one.rolls() else one.radius())
		var along := (center - from).dot(direction)
		if along > 0.0 and along < nearest and (from + direction * along - center).length() < one.radius() + 0.10 + along * 0.012:
			nearest = along
			best = one
	return best


## Der Finger laesst los. Ein Ball fliegt weiter, alles andere bleibt in der Hand.
func let_go() -> void:
	if not is_holding() or item().kind != ToyData.Kind.BALL:
		return
	var speed := Vector3(_speed.x, 0.0, _speed.y)
	if speed.length() < THROW_FROM:
		speed = Vector3.ZERO
	speed = speed.limit_length(4.2)
	_release()
	toy.push(speed + Vector3.UP * minf(speed.length() * 0.35, 1.3))
	if speed != Vector3.ZERO:
		thrown.emit(toy)
	else:
		put_down.emit(toy)


## Darf es dort liegen, wo es gerade ist?
func can_put_down() -> bool:
	return toy != null and (not toy.in_hand or toys.ground.is_free(toy.spot(), item().girth))


## Legt es genau hier ab; false = hier ist kein Platz.
func lay_down() -> bool:
	if toy == null:
		return false
	if not can_put_down():
		said.emit("Hier kann es nicht liegen. Zieh es auf den freien Boden, bis der Ring grün ist.")
		return false
	finish()
	return true


## Hoert auf. Das Spielzeug bleibt liegen, notfalls auf dem naechsten freien Platz.
func finish() -> void:
	if toy == null:
		return
	var done := toy
	if done.in_hand:
		var free := toys.ground.nearest_free(done.spot(), item().girth)
		done.position.x = free.x
		done.position.z = free.y
		_release()
		done.push(Vector3.ZERO)
		put_down.emit(done)
	toy = null
	_marker.visible = false
	chosen.emit(null)


## Raeumt es zurueck ins Inventar.
func put_away() -> void:
	if toy == null:
		return
	var done := toy
	_release()
	toy = null
	_marker.visible = false
	toys.put_away(done)
	chosen.emit(null)


func _release() -> void:
	toy.in_hand = false
	toy.held_by = null
	toy.visible = true
	if _wand != null:
		toy.position.y = maxf(_wand.lure.y - 0.1, 0.0)
		_wand.queue_free()
		_wand = null


## Ein Tier hat danach geschlagen oder laesst es los.
func flick(speed: Vector3) -> void:
	if _wand != null:
		_wand.flick(speed)
	elif toy != null and toy.in_hand:
		_speed += Vector2(speed.x, speed.z)


func _process(delta: float) -> void:
	_clock += delta
	if toy == null:
		return
	if toy.in_hand:
		_move(minf(delta, 0.05))
	_show_marker()


func _move(delta: float) -> void:
	var ground := toys.ground
	var here := toy.spot()
	var girth := item().girth
	if toy.held_by != null:
		_tug(delta)
		return
	var to := _detour if _detour != Vector2.INF else _goal
	var wanted := ((to - here) * 9.0).limit_length(FASTEST)
	_speed = _speed.lerp(wanted, 1.0 - exp(-14.0 * delta))
	var next := ground.keep_inside(here + _speed * delta)
	# Um Hohes herum, ueber Niedriges hinweg
	for block in ground.blocks:
		if block.top > ToyGround.LIFT_OVER and block.apart(next) < girth:
			next = block.push_out(next, girth)
	next = ground.keep_inside(next)
	_stuck = _stuck + delta if here.distance_to(_goal) > 0.35 and here.distance_to(next) < 0.35 * delta else 0.0
	if _detour != Vector2.INF:
		if here.distance_to(_detour) < 0.25:
			_detour = _next_corner(here)
	elif _stuck > 0.12:
		_detour = _next_corner(here)
	# Rechtzeitig anheben, damit es nie durch eine Kante geht
	var height := maxf(ground.height_at(next, girth), ground.height_at(next + _speed * 0.10, girth))
	var floor_y := height + (girth if item().rolls else 0.0)
	var y := move_toward(toy.position.y, floor_y, delta * (9.0 if floor_y > toy.position.y else 4.0))
	if y < ground.height_at(next, girth) - 0.001 and y < floor_y - 0.001 and toy.position.y < floor_y:
		# Noch nicht hoch genug: davor warten
		next = here if ground.height_at(here, girth) < ground.height_at(next, girth) - 0.02 else next
	var moved := next - here
	toy.carry(Vector3(next.x, y, next.y), delta)
	if item().kind == ToyData.Kind.DRAG and moved.length() > 0.15 * delta:
		# Die Nase zeigt dorthin, wohin es huscht, und das Hinterteil wackelt ein wenig
		toy.rotation.y = lerp_angle(toy.rotation.y, atan2(moved.x, moved.y) + 0.12 * sin(_clock * 17.0), 1.0 - exp(-12.0 * delta))
	if _wand != null:
		_wand.follow(Vector3(next.x, y + item().hover, next.y), _toward_child(), delta)


## Der naechste Punkt auf dem Weg um ein hohes Moebel; INF = freie Bahn.
func _next_corner(here: Vector2) -> Vector2:
	_stuck = 0.0
	var corner := toys.ground.way_around(here, _goal)
	return Vector2.INF if corner.distance_to(_goal) < 0.05 else corner


## Ein Tier haelt es fest: Wer kraeftig zieht, bekommt es wieder.
func _tug(delta: float) -> void:
	_speed = Vector2.ZERO
	var at := toy.position
	_tugging = _tugging + delta if toy.spot().distance_to(_goal) > 0.8 else 0.0
	if _tugging > 0.45:
		_tugging = 0.0
		toy.held_by = null
	if _wand != null:
		_wand.follow(Vector3(at.x, at.y + item().hover, at.z), _toward_child(), delta, at + Vector3.UP * 0.07)


func _toward_child() -> Vector3:
	var way := to_local(camera.global_position) - toy.position
	way.y = 0.0
	return way.normalized() if way.length() > 0.01 else Vector3.BACK


## Der Punkt, um den es den Tieren geht: die Feder in der Luft oder das Ding am Boden.
func bait(of: LooseToy) -> Vector3:
	return _wand.lure if of == toy and _wand != null else of.position


func _show_marker() -> void:
	_marker.visible = toy.in_hand and toy.held_by == null
	if not _marker.visible:
		return
	var free := can_put_down()
	var size := maxf(item().girth * 1.5, 0.17) * (1.0 + 0.05 * sin(_clock * 4.0))
	_marker_look.albedo_color = Color(FREE if free else BLOCKED, 0.9)
	_marker.scale = Vector3(size, size * 0.25, size)
	_marker.position = Vector3(toy.position.x, toys.ground.height_at(toy.spot(), item().girth) + 0.055, toy.position.z)
