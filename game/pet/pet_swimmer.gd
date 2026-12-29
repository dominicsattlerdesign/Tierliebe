class_name PetSwimmer
extends PetWalker
## Bringt einen Fisch ans Ziel. Verhalten rufen dasselbe auf wie bei Tieren mit Pfoten; dazu kommt die Hoehe:
## swim_to() nennt sie genau, bei go() sucht er sich selbst eine. Schraege Wege schwimmt er mit geneigter Nase,
## fast senkrechte mit rise und dive. Durch die Scheibe kommt er nie: Nase, Schwanz und Flossen bleiben im Wasser.

const STEEPEST := deg_to_rad(38.0)
## Mehr Hoehe als das gleicht das Ankommen nicht aus.
const LEVEL_ENOUGH := 0.35
const LIFT_AT_ONCE := 1.5
## Kommt er so lange (Sekunden) nicht naeher, dreht er sich auf der Stelle zum Ziel.
const PATIENCE := 1.5

var _way: PackedVector3Array = []
## Vorgegebener Weg, etwa durch einen Ring; leer = er sucht ihn selbst.
var _course: PackedVector3Array = []
var _target := Vector3.ZERO
var _pitch := 0.0
## Laeuft gerade rise oder dive: wie weit insgesamt und wie viel davon schon.
var _lift := 0.0
var _lifted := 0.0
var _settle_from3 := Vector3.ZERO
var _settle_pitch := 0.0
## Haltung am Ziel: Nase so weit nach oben (Bogenmass).
var _nose_up := 0.0
var _skeleton: Skeleton3D
var _body_bone := -1
## Kuerzester Restweg bisher und wie lange er schon nicht kuerzer wird.
var _closest := INF
var _no_nearer := 0.0

var water: WaterMap:
	get: return room as WaterMap


func resting_height(at: Vector2) -> float:
	return water.nearest_open(Vector3(at.x, water.in_layer(water.depth * 0.5), at.y)).y if water != null else 0.0


## Schwimmt genau diese Punkte ab.
func swim_along(course: PackedVector3Array, hurry := false) -> void:
	if is_busy():
		_finish(false)
	_course = course
	swim_to(course[-1], NAN, false, hurry)


## Der Weg von swim_along() hat sich verschoben; was schon hinter ihm liegt, bleibt dort.
func bend(course: PackedVector3Array) -> void:
	if _course.is_empty() or _way.size() > course.size():
		return
	_course = course
	_target = course[-1]
	_goal = Vector2(_target.x, _target.z)
	for i in _way.size():
		_way[i] = course[course.size() - _way.size() + i]


## Schwimmt genau dorthin. nose_up = Neigung am Ziel, etwa beim Fressen an der Oberflaeche.
func swim_to(to: Vector3, facing := NAN, exact := true, hurry := false, straight := false, nose_up := 0.0) -> void:
	if is_busy():
		_finish(false)
	_target = to
	_goal = Vector2(to.x, to.z)
	_facing = facing
	_exact = exact
	_hurry = hurry
	_straight = straight
	_nose_up = nose_up
	_time = 0.0
	_tries = 0
	_start()


func go(to: Vector2, facing := NAN, exact := false, hurry := false, straight := false) -> void:
	# Meist ungefaehr auf seiner Hoehe weiter, manchmal ganz woanders
	var height := body.position.y + randf_range(-0.6, 0.6) if randf() < 0.6 else randf_range(water.lowest(), water.highest())
	swim_to(water.nearest_open(Vector3(to.x, water.in_layer(height), to.y)), facing, exact, hurry, straight)


func go_near(toward: Vector3) -> void:
	swim_to(water.nearest_open(water.contain(toward)), NAN, true)


func face(yaw: float) -> void:
	_target = body.position
	_nose_up = 0.0
	super(yaw)


func _start() -> void:
	_fit = 1.0
	if not _course.is_empty():
		_way = _course.duplicate()
		if absf(_error3()) > TURN_IN_PLACE and not life.is_moving():
			_begin_turn(_error3(), Phase.TURN)
		else:
			_set_out()
		return
	_way = PackedVector3Array([_target]) if _straight else water.find_way(body.position, _target)
	if _here().distance_to(_goal) < (0.12 if _exact else CLOSE_ENOUGH) and _way.size() < 2:
		_arrive()
	elif not life.is_moving() and _flat(_way[0]) > 0.3 and absf(_error3()) > TURN_IN_PLACE:
		_begin_turn(_error3(), Phase.TURN)
	else:
		_set_out()


func _set_out() -> void:
	if _needs_lift():
		_begin_lift()
		return
	_phase = Phase.GO
	_closest = INF
	_no_nearer = 0.0
	life.go_to(&"run" if _wants_run(_left()) else &"walk")


## Am Ort, aber vielleicht noch zu hoch oder zu tief.
func _arrive() -> void:
	if absf(_target.y - body.position.y) > LEVEL_ENOUGH:
		_begin_lift()
	else:
		_begin_face()


func _needs_lift() -> bool:
	return _flat(_way[0]) < 0.45 and absf(_way[0].y - body.position.y) > LEVEL_ENOUGH


func _begin_lift() -> void:
	_phase = Phase.LIFT
	_lift = clampf(_way[0].y - body.position.y, -LIFT_AT_ONCE, LIFT_AT_ONCE)
	_lifted = 0.0
	_turn_seen = false
	_turn_wait = 0.0
	life.steer = 0.0
	life.act(&"rise" if _lift > 0.0 else &"dive")


func _process(delta: float) -> void:
	if body == null or room == null:
		return
	life.player.speed_scale = move_toward(life.player.speed_scale, pace, delta)
	var speed := life.current_speed() * life.player.speed_scale
	var wanted_pitch := 0.0
	if speed > 0.0:
		if _phase == Phase.GO:
			var rise := _way[0].y - body.position.y
			wanted_pitch = clampf(atan2(rise, maxf(_flat(_way[0]), 0.15)), -STEEPEST, STEEPEST)
		var ahead := Vector3(sin(body.rotation.y), 0, cos(body.rotation.y)) * cos(_pitch) + Vector3.UP * sin(_pitch)
		body.position += ahead * speed * _fit * delta
	if _phase != Phase.SETTLE:
		_pitch = lerpf(_pitch, wanted_pitch if _phase != Phase.IDLE or not is_zero_approx(speed) else _nose_up, 1.0 - exp(-4.0 * delta))
	if life.heading_for() == &"sleep":
		# Zum Ruhen sinkt er sanft bis kurz ueber den Boden
		var bed := minf(water.floor_below(_here()) + water.lowest() + 0.05, water.highest())
		body.position.y = move_toward(body.position.y, bed, delta * 0.35)
	if _phase != Phase.IDLE:
		_time += delta
		if _time > GIVE_UP:
			stop()
		else:
			_go_on(delta)
	body.rotation.x = -_pitch
	_stay_in_water(delta)


func _go_on(delta: float) -> void:
	match _phase:
		Phase.TURN, Phase.FACE:
			_wait_for_turn(delta)
		Phase.LIFT:
			_go_up_or_down(delta)
		Phase.GO:
			_steer()
			_mind_progress(delta)
		Phase.STOP:
			if life.posture == &"stand" and life.heading_for() == &"stand":
				_fit = 1.0
				if _exact and _here().distance_to(_goal) > CLOSE_ENOUGH and _tries < 2:
					_tries += 1
					_start()
				else:
					_way = [_target]
					_arrive()
		Phase.SETTLE:
			_settle_down(delta)


func _go_up_or_down(delta: float) -> void:
	_turn_wait += delta
	if life.current_act() in [&"rise", &"dive"]:
		_turn_seen = true
		var t := smoothstep(0.08, 0.95, life.player.current_animation_position / life.player.current_animation_length)
		body.position.y += _lift * t - _lifted
		_lifted = _lift * t
	elif _turn_seen or _turn_wait > 6.0:
		if _way.size() > 1:
			_way.remove_at(0)
			_set_out()
		elif _flat(_way[0]) > (0.12 if _exact else CLOSE_ENOUGH):
			_set_out()
		else:
			_arrive()


func _begin_face() -> void:
	super()
	_remember_settle()


func _wait_for_turn(delta: float) -> void:
	super(delta)
	_remember_settle()


func _remember_settle() -> void:
	if _phase == Phase.SETTLE:
		_settle_from3 = body.position
		_settle_pitch = _pitch


func _settle_down(delta: float) -> void:
	_settle += delta / 0.55
	var t := smoothstep(0.0, 1.0, _settle)
	if _exact and _settle_from3.distance_to(_target) <= CLOSE_ENOUGH * 1.4:
		body.position = _settle_from3.lerp(_target, t)
	_pitch = lerpf(_settle_pitch, _nose_up, t)
	if not is_nan(_facing):
		body.rotation.y = lerp_angle(_settle_yaw, _facing, t)
	if _settle >= 1.0:
		_finish(true)


func _steer() -> void:
	while _way.size() > 1 and body.position.distance_to(_way[0]) < (0.6 if life.posture == &"run" else 0.35):
		_way.remove_at(0)
	var flat := _flat(_way[0])
	var error := _error3()
	if flat > 0.3 and absf(error) > LOST and life.current_speed() > 0.0:
		life.steer = 0.0
		if life.posture in [&"walk", &"run"]:
			_begin_turn(error, Phase.TURN)
		return
	if _way.size() > 1 and _needs_lift():
		_begin_lift()
		return
	life.steer = 2.0 * sin(clampf(error, -PI / 2, PI / 2)) / maxf(minf(flat, 0.7), 0.3)
	var left := _left()
	if _wants_run(left):
		if life.heading_for() == &"walk" and absf(error) < 0.5:
			life.go_to(&"run")
	elif life.heading_for() == &"run" and left < WALK_AGAIN_AT:
		life.go_to(&"walk")
	# Bis zum Stillstand kommt er noch so weit
	var brake := 0.5 * life.walk_speed * life.player.get_animation(&"walk_stop").length
	if _way.size() == 1 and life.posture == &"walk" and life.heading_for() == &"walk" and flat <= brake + 0.03:
		life.steer = 0.0
		life.go_to(&"stand")
		_phase = Phase.STOP


## Liegt das Ziel enger neben ihm, als er wenden kann, kreiste er sonst endlos darum oder schwoemme gegen die Scheibe.
func _mind_progress(delta: float) -> void:
	var left := _left()
	if left < _closest - 0.02:
		_closest = left
		_no_nearer = 0.0
	else:
		_no_nearer += delta
	if _no_nearer < PATIENCE or _phase != Phase.GO or not life.posture in [&"walk", &"run"]:
		return
	_no_nearer = 0.0
	life.steer = 0.0
	var error := _error3()
	if absf(error) > 0.4:
		_begin_turn(error, Phase.TURN)
	elif _way.size() == 1 and _flat(_way[0]) < 0.6:
		life.go_to(&"stand")
		_phase = Phase.STOP


func _flat(to: Vector3) -> float:
	return _here().distance_to(Vector2(to.x, to.z))


func _error3() -> float:
	return _error(Vector2(_way[0].x, _way[0].z))


func _left() -> float:
	var at := body.position
	var sum := 0.0
	for point in _way:
		sum += at.distance_to(point)
		at = point
	return sum


func _finish(ok: bool) -> void:
	_course = PackedVector3Array()
	if not ok:
		_nose_up = 0.0
	super(ok)


## Wie weit sich der Koerper in der Animation gerade neigt und verschiebt, etwa beim Salto.
func _body_tilt() -> Transform3D:
	if _skeleton == null:
		_skeleton = body.get_node(animal.skeleton_path)
		_body_bone = _skeleton.find_bone(&"body")
	var to_body := body.global_transform.affine_inverse() * _skeleton.global_transform
	return to_body * _skeleton.get_bone_global_pose(_body_bone) * _skeleton.get_bone_global_rest(_body_bone).affine_inverse() * to_body.affine_inverse()


## Kein Teil des Fischs ragt durch Glas, Boden oder Oberflaeche.
func _stay_in_water(delta: float) -> void:
	var box := animal.body_box
	var low := Vector3.ZERO
	var high := Vector3.ZERO
	var middle := box.get_center()
	var tilt := _body_tilt()
	for point: Vector3 in [Vector3(middle.x, 0, box.end.z), Vector3(box.position.x * 0.6, 0, box.position.z), Vector3(box.end.x * 0.6, 0, box.position.z),
			Vector3(box.position.x, 0, 0.0), Vector3(box.end.x, 0, 0.0), Vector3(0, box.end.y, -0.2), Vector3(0, box.position.y, -0.2)]:
		var turned := body.basis * (tilt * point)
		low = low.min(turned)
		high = high.max(turned)
	var half := water.size / 2.0
	var least := Vector3(-half.x, 0.0, -half.y) - low + Vector3.ONE * 0.04
	var most := Vector3(half.x, water.depth, half.y) - high - Vector3.ONE * 0.04
	var inside := body.position.clamp(least.min(most), most.max(least))
	body.position.x = inside.x
	body.position.z = inside.z
	body.position.y = inside.y
	if life.current_act() == &"joy":
		# Der Salto braucht Platz nach allen Seiten: rechtzeitig abruecken, statt an der Scheibe zurueckzuspringen
		var tall := -box.position.z + 0.2
		var room_x := maxf(half.x - tall, 0.0)
		var room_z := maxf(half.y - tall, 0.0)
		body.position.x = move_toward(body.position.x, clampf(body.position.x, -room_x, room_x), delta * 1.6)
		body.position.z = move_toward(body.position.z, clampf(body.position.z, -room_z, room_z), delta * 1.6)
		body.position.y = move_toward(body.position.y, clampf(body.position.y, minf(tall, water.depth / 2.0), maxf(water.depth - tall, water.depth / 2.0)), delta * 1.6)
