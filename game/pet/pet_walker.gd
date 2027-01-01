class_name PetWalker
extends Node
## Bringt ein Tier an einen Ort im Raum. Den Weg liefert der Raum, die Schritte macht IdleLife; dieser Knoten lenkt,
## schiebt das Tier passend zu den Pfoten vorwaerts und dreht es am Ziel in die gewuenschte Richtung.

## ok = angekommen, sonst abgebrochen.
signal finished(ok: bool)

## LIFT: Schwimmer steigen oder sinken fast senkrecht.
enum Phase { IDLE, TURN, GO, STOP, FACE, SETTLE, LIFT }

const TURN_IN_PLACE := deg_to_rad(65.0)
const LOST := deg_to_rad(110.0)
## Laenger als so viele Sekunden dauert kein Weg; danach bleibt das Tier einfach stehen.
const GIVE_UP := 45.0
## So nah gilt als angekommen; den Rest gleicht das Hinstellen aus.
const CLOSE_ENOUGH := 0.4
## Ab dieser Strecke rennt es, wenn es darf.
const RUN_FROM := 2.4
const WALK_AGAIN_AT := 1.35

@export var life: IdleLife

var animal: AnimalData
var body: Node3D
var room: RoomMap
## Muede Tiere rennen nicht.
var may_run := true
## 1 = normal; muede Tiere gehen langsamer.
var pace := 1.0
## Beim Spielen laeuft und dreht es sich flinker (ChaseToy).
var eager := 1.0
## Hoehe des Bodens unter dem Tier, etwa im Koerbchen.
var ground: Callable = func(_at: Vector3) -> float: return 0.0
## So hoch ist es gerade mitten in einem Satz ueber dem Boden (ChaseToy).
var hop := 0.0
## Im Laufrad: Die Beine laufen, das Tier bleibt am Ort.
var treadmill := false

var _phase := Phase.IDLE
var _path: PackedVector2Array = []
var _goal := Vector2.ZERO
## Schnurgerade zum Ziel, etwa durch einen Tunnel, statt um Hindernisse herum.
var _straight := false
var _facing := NAN
var _exact := false
var _hurry := false
var _time := 0.0
var _tries := 0
var _turn_seen := false
var _turn_wait := 0.0
## Streckt oder staucht den Bremsweg ein wenig, damit das Tier genau am Ziel steht.
var _fit := 1.0
var _settle := 0.0
var _settle_from := Vector2.ZERO
var _settle_yaw := 0.0


## Dorthin ist es unterwegs.
func goal() -> Vector2:
	return _goal


func is_busy() -> bool:
	return _phase != Phase.IDLE


## Geht zu einem Punkt. facing = Blickrichtung am Ziel (Winkel um Y) oder NAN; exact = genau dort stehen.
func go(to: Vector2, facing := NAN, exact := false, hurry := false, straight := false) -> void:
	if is_busy():
		_finish(false)
	_straight = straight
	_goal = to
	_facing = facing
	_exact = exact
	_hurry = hurry
	_time = 0.0
	_tries = 0
	_start()


## So nah wie moeglich an einen Punkt, der auch ausserhalb des eigenen Zuhauses liegen darf.
func go_near(toward: Vector3) -> void:
	go(room.nearest_free(room.keep_inside(Vector2(toward.x, toward.z))))


## Dreht sich auf der Stelle.
func face(yaw: float) -> void:
	if is_busy():
		_finish(false)
	_goal = _here()
	_facing = yaw
	_exact = false
	_time = 0.0
	_begin_face()


## Bleibt stehen, wo es gerade ist.
func stop() -> void:
	if is_busy():
		if _will_move():
			life.go_to(&"stand")
		life.steer = 0.0
		_finish(false)


## Hoehe, auf der das Tier an diesem Ort abgesetzt wird.
func resting_height(_at: Vector2) -> float:
	return 0.0


## Pet.place() hat das Tier umgesetzt.
func was_placed() -> void:
	pass


## Sitzt es gerade oben auf einem Moebel?
func is_perched() -> bool:
	return false


## Sitzt es auf diesem Moebel, oder ist es gerade auf dem Weg hinauf oder hinunter?
func is_using(_piece: Furnishing.Placed) -> bool:
	return false


## Wo ein Koerperteil zum Streicheln wirklich liegt, wenn es der Knochen nicht verraet; INF = am Knochen.
func zone_position(_zone: StringName) -> Vector3:
	return Vector3.INF


func _follow_ground(delta: float) -> void:
	if hop > 0.0:
		body.position.y = float(ground.call(body.position)) + hop
		return
	body.position.y = move_toward(body.position.y, ground.call(body.position), delta * 0.35)


static func yaw_to(from: Vector2, to: Vector2) -> float:
	return atan2(to.x - from.x, to.y - from.y)


func _here() -> Vector2:
	return Vector2(body.position.x, body.position.z)


func _start() -> void:
	_fit = 1.0
	_path = PackedVector2Array([_goal]) if _straight else room.find_path(_here(), _goal)
	if _here().distance_to(_goal) < (0.12 if _exact else CLOSE_ENOUGH):
		_begin_face()
	elif not life.is_moving() and absf(_error(_path[0])) > TURN_IN_PLACE:
		_begin_turn(_error(_path[0]), Phase.TURN)
	else:
		_set_out()


func _set_out() -> void:
	_phase = Phase.GO
	life.go_to(&"run" if _wants_run(_left()) else &"walk")


func _begin_turn(angle: float, phase: Phase) -> void:
	_phase = phase
	_turn_seen = false
	_turn_wait = 0.0
	life.turn(rad_to_deg(angle))


## Laeuft es, oder will es gerade loslaufen und beendet davor nur noch die letzte Bewegung? Auch dann muss es ein
## Halt bekommen, sonst rennt es gleich ohne Ziel geradeaus.
func _will_move() -> bool:
	return life.is_moving() or life._speed_in(life.postures[life._target]) > 0.0


func _begin_face() -> void:
	if _will_move():
		# Neues Ziel direkt vor den Fuessen: erst anhalten, sonst liefen die Beine weiter
		life.steer = 0.0
		life.go_to(&"stand")
		_phase = Phase.STOP
		return
	var error := 0.0 if is_nan(_facing) else wrapf(_facing - body.rotation.y, -PI, PI)
	if absf(error) > deg_to_rad(16.0):
		_begin_turn(error, Phase.FACE)
	else:
		_phase = Phase.SETTLE
		_settle = 0.0
		_settle_from = _here()
		_settle_yaw = body.rotation.y


func _process(delta: float) -> void:
	if body == null:
		return
	life.player.speed_scale = move_toward(life.player.speed_scale, pace * eager, delta * (1.0 if is_equal_approx(eager, 1.0) and life.player.speed_scale <= 1.0 else 4.0))
	var speed := life.current_speed() * life.player.speed_scale
	if speed > 0.0 and not treadmill:
		var next := _here() + Vector2(body.basis.z.x, body.basis.z.z) * speed * _fit * delta
		if _straight and _phase != Phase.IDLE:
			next = room.keep_inside(next)
		else:
			# Auch wer mitten im Lauf anhaelt, bremst nicht in ein Moebel hinein
			var goal := _goal if _phase != Phase.IDLE else Vector2.INF
			var beside := room.stay_out(_here(), next, goal)
			if _phase == Phase.GO and beside != next and life.heading_for() == &"run":
				life.go_to(&"walk")
			next = room.keep_inside(beside)
			if next != beside and room.stay_out(_here(), next, goal) != next:
				# Zwischen Moebel und Wand ist kein Platz
				next = _here()
		body.position.x = next.x
		body.position.z = next.y
	_follow_ground(delta)
	if _phase == Phase.IDLE:
		return
	_time += delta
	if _time > GIVE_UP:
		stop()
		return
	match _phase:
		Phase.TURN, Phase.FACE:
			_wait_for_turn(delta)
		Phase.GO:
			_steer()
		Phase.STOP:
			if life.posture == &"stand" and life.heading_for() == &"stand":
				_fit = 1.0
				if _exact and _here().distance_to(_goal) > CLOSE_ENOUGH and _tries < 2:
					_tries += 1
					_start()
				else:
					_begin_face()
		Phase.SETTLE:
			_settle_down(delta)


func _wait_for_turn(delta: float) -> void:
	_turn_wait += delta
	if life.is_acting():
		_turn_seen = true
	elif _turn_seen or _turn_wait > 9.0:
		if _phase == Phase.FACE:
			_phase = Phase.SETTLE
			_settle = 0.0
			_settle_from = _here()
			_settle_yaw = body.rotation.y
		else:
			_set_out()


func _settle_down(delta: float) -> void:
	_settle += delta / 0.45
	var t := smoothstep(0.0, 1.0, _settle)
	if _exact and _settle_from.distance_to(_goal) <= CLOSE_ENOUGH:
		var at := _settle_from.lerp(_goal, t)
		body.position.x = at.x
		body.position.z = at.y
	if not is_nan(_facing):
		body.rotation.y = lerp_angle(_settle_yaw, _facing, t)
	if _settle >= 1.0:
		_finish(true)


func _steer() -> void:
	var here := _here()
	var reach := 0.85 if life.posture == &"run" else 0.5
	while _path.size() > 1 and here.distance_to(_path[0]) < reach:
		_path.remove_at(0)
	var error := _error(_path[0])
	var left := _left()
	if absf(error) > LOST and here.distance_to(_path[0]) > 0.3 and life.current_speed() > 0.0:
		# Am Ziel vorbei oder im Bogen verfangen: anhalten, umdrehen, weiter
		life.steer = 0.0
		if life.posture in [&"walk", &"run"]:
			_begin_turn(error, Phase.TURN)
		return
	life.steer = 2.0 * sin(clampf(error, -PI / 2, PI / 2)) / maxf(minf(here.distance_to(_path[0]), reach), 0.25)
	if _wants_run(left):
		if life.heading_for() == &"walk" and absf(error) < 0.5:
			life.go_to(&"run")
	elif life.heading_for() == &"run" and left < WALK_AGAIN_AT:
		life.go_to(&"walk")
	var brake := _brake_distance()
	if life.posture == &"walk" and life.heading_for() == &"walk" and left <= brake + 0.5 * life.walk_speed * _loop_length():
		_fit = clampf(left / maxf(brake, 0.05), 0.7, 1.3)
		life.steer = 0.0
		life.go_to(&"stand")
		_phase = Phase.STOP


## So weit kommt es noch, wenn es jetzt anhaelt: die Laufschleife zu Ende, dann der Schritt in den Stand.
func _brake_distance() -> float:
	return life.walk_speed * (_loop_length() - life.player.current_animation_position + 0.5 * life.player.get_animation(&"walk_stop").length)


func _loop_length() -> float:
	return life.player.current_animation_length


func _wants_run(left: float) -> bool:
	return may_run and (left > RUN_FROM or _hurry and left > 1.7)


func _error(to: Vector2) -> float:
	return wrapf(yaw_to(_here(), to) - body.rotation.y, -PI, PI)


func _left() -> float:
	var at := _here()
	var sum := 0.0
	for point in _path:
		sum += at.distance_to(point)
		at = point
	return sum


func _finish(ok: bool) -> void:
	_phase = Phase.IDLE
	_fit = 1.0
	life.steer = 0.0
	finished.emit(ok)
