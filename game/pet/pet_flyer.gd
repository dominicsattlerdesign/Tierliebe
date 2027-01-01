class_name PetFlyer
extends PetWalker
## Bringt einen Vogel ans Ziel. Verhalten rufen dasselbe auf wie bei anderen Tieren: Kurze Strecken am Boden laeuft er,
## sonst fliegt er; auf eine Stange geht es mit fly_to(). Wird er in der Luft unterbrochen, landet er trotzdem erst dort,
## wo er hinwollte. Es gibt keinen Zustand, in dem er in der Luft stehen bleibt.

## Ein Sitzplatz auf einem Moebel.
class Seat:
	var piece: Furnishing.Placed
	var index := 0
	## Draussen im Zimmer sind die Meter des Vogels kleiner als die der Moebel.
	var zoom := 1.0

	static func of(from: Furnishing.Placed, which := 0, new_zoom := 1.0) -> Seat:
		var seat := Seat.new()
		seat.piece = from
		seat.index = which
		seat.zoom = new_zoom
		return seat

	func is_there() -> bool:
		return piece != null and is_instance_valid(piece.node) and not piece.node.is_queued_for_deletion()

	## Lage in den Koordinaten des Zuhauses; schwingt mit, wenn das Moebel schwingt.
	func pose() -> Transform3D:
		var at := piece.data.perches[index]
		var out := (piece.node as HangingPiece).moved(at) if piece.node is HangingPiece else piece.node.transform * Transform3D(Basis.IDENTITY, at)
		out.origin *= zoom
		return out

enum Air { NONE, RISE, GO, LAND }

## So weit geht er zu Fuss.
const WALK_UP_TO := 1.35
const TOP_SPEED := 2.1
## So viel vom Abheben vergeht, bevor er sich vom Fleck bewegt.
const CROUCH := 0.24
const LANDING_SECONDS := 0.72
## Von hier oben setzt er auf.
const ABOVE := 0.42
## Laenger (Sekunden) dauert kein Flug.
const LONGEST := 30.0

## Hier sitzt er; null = am Boden oder in der Luft.
var seat: Seat

## Alle Sitzplaetze, die es gibt.
var seats: Callable = func() -> Array[Seat]: return [] as Array[Seat]

## Durch diesen Punkt fliegt er auf dem Weg zum Ziel, etwa durch ein Band; INF = geradewegs.
var via := Vector3.INF

var _air := Air.NONE
## Welcher Punkt des Weges via ist; -1 = keiner oder schon vorbei.
var _via_at := -1
var _seat_goal: Seat
var _ground_goal := Vector3.ZERO
var _way: PackedVector3Array = []
var _speed := Vector3.ZERO
var _step := 0.0
var _from := Vector3.ZERO
var _from_yaw := 0.0
var _bank := 0.0
var _seat_yaw := 0.0
## Neues Ziel, das kam, als er schon aufsetzte: [Sitzplatz, Ort am Boden, Blickrichtung].
var _next: Array = []

var _bird: BirdLife:
	get: return life as BirdLife
var _map: AviaryMap:
	get: return room as AviaryMap


func is_airborne() -> bool:
	return _air != Air.NONE


func goal() -> Vector2:
	if _phase != Phase.LIFT or not is_airborne():
		return super()
	var at := _seat_goal.pose().origin if _seat_goal != null and _seat_goal.is_there() else _ground_goal
	return Vector2(at.x, at.z)


## Wo er sitzt oder gerade hinfliegt; null = am Boden.
func place() -> Seat:
	return _seat_goal if _seat_goal != null else seat


func resting_height(at: Vector2) -> float:
	return ground.call(Vector3(at.x, 0.0, at.y))


func go(to: Vector2, facing := NAN, exact := false, hurry := false, straight := false) -> void:
	var there := Vector3(to.x, resting_height(to), to.y)
	var level := seat == null and absf(there.y - body.position.y) < 0.12
	if not is_airborne() and level and _here().distance_to(to) < WALK_UP_TO:
		super(to, facing, exact, hurry, straight)
	else:
		_fly(null, there, facing)


## Fliegt auf eine Stange. toward = Punkt, zu dem er danach schauen soll, sonst schaut er zum Kind.
func fly_to(goal: Seat, toward := Vector2.INF) -> void:
	_fly(goal, Vector3.ZERO, _yaw_on(goal, toward))


## Fliegt genau dorthin auf den Boden, auch auf den der Voliere, wenn er draussen ist.
func fly_to_floor(at: Vector3) -> void:
	_fly(null, at, NAN)


## Um ihn herum hat sich etwas veraendert: neuen Weg suchen, ohne das Ziel zu wechseln.
func look_again() -> void:
	if _air == Air.GO:
		_plan()


## Am liebsten schaut er von einer Stange aus zu.
func go_near(toward: Vector3) -> void:
	var best: Seat
	var least := INF
	for one: Seat in seats.call():
		var way := one.pose().origin - toward
		# Etwa auf Augenhoehe, aber vor allem nah
		var far := Vector2(way.x, way.z).length() + 0.35 * absf(way.y)
		if far < least and not one.piece.node is HangingPiece:
			least = far
			best = one
	if best != null:
		fly_to(best, Vector2(toward.x, toward.z))
	else:
		super(toward)


## Auf einer Stange sitzt man quer dazu: Von beiden Richtungen die, in der toward liegt.
func _yaw_on(goal: Seat, toward: Vector2) -> float:
	var at := goal.pose().origin
	var yaw := goal.piece.yaw
	var wanted := yaw_to(Vector2(at.x, at.z), toward) if toward != Vector2.INF else 0.0
	return yaw if absf(wrapf(wanted - yaw, -PI, PI)) <= PI / 2 else wrapf(yaw + PI, -PI, PI)


func face(yaw: float) -> void:
	if is_airborne():
		if is_busy():
			_finish(false)
		_phase = Phase.LIFT
		if _seat_goal == null and _air != Air.LAND:
			_facing = yaw
		return
	if seat != null:
		yaw = _yaw_on(seat, _here() + Vector2(sin(yaw), cos(yaw)))
		_seat_yaw = yaw
	super(yaw)


func stop() -> void:
	if not is_airborne():
		super()
	else:
		_next = []
		if is_busy():
			_finish(false)


## Er wurde woanders hingesetzt.
func was_placed() -> void:
	seat = null
	_next = []
	if is_airborne():
		_seat_goal = null
		var spot := room.nearest_free(_here())
		_ground_goal = Vector3(spot.x, resting_height(spot), spot.y)
		if _air == Air.GO:
			_plan()


func _fly(goal: Seat, spot: Vector3, facing: float) -> void:
	if is_busy():
		_finish(false)
	_phase = Phase.LIFT
	if _air == Air.LAND:
		_next = [goal, spot, facing]
		return
	_seat_goal = goal
	_ground_goal = spot
	_facing = facing
	_time = 0.0
	match _air:
		Air.NONE:
			if goal != null and seat != null and seat.piece == goal.piece and seat.index == goal.index:
				face(facing)
				return
			_air = Air.RISE
			_step = 0.0
		Air.GO:
			_plan()


func _goal_now() -> Vector3:
	if _seat_goal != null and not _seat_goal.is_there():
		# Die Stange wurde weggeraeumt
		_seat_goal = null
		var spot := room.nearest_free(_here())
		_ground_goal = Vector3(spot.x, resting_height(spot), spot.y)
	return _seat_goal.pose().origin if _seat_goal != null else _ground_goal


func _plan() -> void:
	var goal := _goal_now()
	_way = _map.air.find_way(body.position, _map.air.contain(goal + Vector3.UP * ABOVE))
	_via_at = -1
	if via != Vector3.INF:
		var there := _map.air.contain(via)
		var first := _map.air.find_way(body.position, there)
		first[first.size() - 1] = there
		_via_at = first.size() - 1
		_way = first + _map.air.find_way(there, _map.air.contain(goal + Vector3.UP * ABOVE))
	_way[_way.size() - 1] = goal + Vector3.UP * ABOVE


func _process(delta: float) -> void:
	if body == null or room == null:
		return
	if _air == Air.NONE:
		super(delta)
		_hold_on()
		return
	delta = minf(delta, 0.05)
	life.player.speed_scale = 1.0
	_time += delta
	match _air:
		Air.RISE:
			_take_off(delta)
		Air.GO:
			_cruise(delta)
		Air.LAND:
			_set_down(delta)


## Sitzt er auf etwas, geht er mit, wenn es schwingt oder verschoben wird.
func _hold_on() -> void:
	if seat == null:
		return
	if not seat.is_there():
		seat = null
		var spot := room.nearest_free(_here())
		_ground_goal = Vector3(spot.x, resting_height(spot), spot.y)
		if is_busy():
			_finish(false)
		_facing = NAN
		_air = Air.RISE
		_step = 0.0
		return
	var pose := seat.pose()
	body.position = pose.origin
	if not is_busy():
		var tilt := pose.basis.orthonormalized() * Basis(Vector3.UP, seat.piece.yaw).inverse()
		body.basis = tilt * Basis(Vector3.UP, _seat_yaw)


func _take_off(delta: float) -> void:
	if not _bird.airborne:
		_bird.take_off()
		_hold_on()
		if _time > 14.0:
			_air = Air.NONE
			_finish(false)
		return
	_step += delta
	if _step < CROUCH:
		_hold_on()
		return
	if seat != null and seat.piece.node is HangingPiece:
		(seat.piece.node as HangingPiece).push(Vector2(-0.5, 0.0))
	seat = null
	body.rotation = Vector3(0, body.rotation.y, 0)
	_speed = Vector3.UP * 0.5
	_air = Air.GO
	_plan()


func _cruise(delta: float) -> void:
	var goal := _goal_now() + Vector3.UP * ABOVE
	_way[_way.size() - 1] = goal
	if _via_at >= 0 and via != Vector3.INF:
		_way[_via_at] = _map.air.contain(via)
	# Schnell fliegt er die Kurven weiter aus
	while _way.size() > 1 and body.position.distance_to(_way[0]) < 0.45 + 0.12 * maxf(_speed.length() - TOP_SPEED, 0.0):
		_way.remove_at(0)
		_via_at -= 1
	var left := body.position.distance_to(_way[0])
	for i in range(1, _way.size()):
		left += _way[i - 1].distance_to(_way[i])
	var wanted := (_way[0] - body.position).normalized() * minf(_map.air.speed_limit(body.position), 0.35 + 2.0 * left)
	_speed = _speed.lerp(wanted, 1.0 - exp(-5.5 * delta))
	var before := body.position
	body.position = _inside(before + _speed * delta, goal)
	# Erst in Flugrichtung, vor dem Aufsetzen schon in die Richtung, in die er schauen will
	var yaw := body.rotation.y
	var aim := yaw
	if left < 0.55 and not is_nan(_facing):
		aim = _facing
	elif Vector2(_speed.x, _speed.z).length() > 0.25:
		aim = atan2(_speed.x, _speed.z)
	var turned := wrapf(aim - yaw, -PI, PI) * (1.0 - exp(-6.0 * delta))
	turned = clampf(turned, -5.5 * delta, 5.5 * delta)
	_bank = lerpf(_bank, clampf(-turned / delta * 0.09, -0.42, 0.42), 1.0 - exp(-6.0 * delta))
	body.rotation = Vector3(clampf(-_speed.y * 0.12, -0.25, 0.25), yaw + turned, _bank)
	if _way.size() == 1 and left < 0.16 or _time > LONGEST:
		_air = Air.LAND
		_step = 0.0
		_from = body.position
		_from_yaw = body.rotation.y
		_bird.touch_down()


## Innerhalb des Gitters, aber nie weiter weg als das Ziel selbst.
func _inside(at: Vector3, goal: Vector3) -> Vector3:
	var limit := room.size / 2.0 - Vector2.ONE * AviaryMap.WINGS
	var x := maxf(limit.x, maxf(absf(goal.x), 0.0))
	var z := maxf(limit.y, maxf(absf(goal.z), 0.0))
	return Vector3(clampf(at.x, -x, x), clampf(at.y, 0.0, maxf(_map.air.highest(), goal.y)), clampf(at.z, -z, z))


func _set_down(delta: float) -> void:
	_step = minf(_step + delta / LANDING_SECONDS, 1.0)
	var t := smoothstep(0.0, 1.0, _step)
	var goal := _goal_now()
	body.position = _from.lerp(goal, t)
	var pitch := lerpf(body.rotation.x, 0.0, t)
	var yaw := body.rotation.y if is_nan(_facing) else lerp_angle(_from_yaw, _facing, t)
	_bank = lerpf(_bank, 0.0, t)
	body.rotation = Vector3(pitch, yaw, _bank)
	if _step < 1.0 or _bird.airborne:
		return
	body.rotation = Vector3(0, yaw, 0)
	_seat_yaw = yaw
	seat = _seat_goal
	_seat_goal = null
	_air = Air.NONE
	if seat != null and seat.piece.node is HangingPiece:
		(seat.piece.node as HangingPiece).push(Vector2(0.45, 0.0))
	if not _next.is_empty():
		var wish := _next
		_next = []
		_phase = Phase.IDLE
		_fly(wish[0], wish[1], wish[2])
	elif is_busy():
		_finish(true)
