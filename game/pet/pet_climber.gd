class_name PetClimber
extends PetWalker
## Bringt ein Tier, das springen und klettern kann, auch auf Moebel. Verhalten rufen dasselbe auf wie bei anderen
## Tieren: go() springt erst hinunter, wenn es oben sitzt; hinauf geht es mit climb_to(). Die Sitzplaetze eines Moebels
## (FurnitureData.perches) sind der Weg hinauf, vom untersten zum obersten: niedrige Stufen im Sprung, hohe am Stamm.
## Ein Sprung wird immer zu Ende gebracht; es gibt keinen Zustand, in dem es in der Luft stehen bleibt.

## Hoeher springt es nicht, das klettert es.
const JUMP_UP := 1.0
## Zeiten in den Clips jump_up/jump_down und climb (blender_src/cat/catbuild/postures.py).
const LIFT_OFF := 0.42
const LANDING := 0.82
const CLIMB_FROM := 0.5
const CLIMB_TO := 2.15
## So weit vor der Kante setzt es zum Sprung an; am Stamm rueckt es beim Aufrichten bis auf HUG heran.
const RUN_UP := 0.62
const HUG := 0.12
## So gern schaut es sich etwas von oben an statt vom Boden aus.
const LOOKS_FROM_ABOVE := 0.4

## Hier sitzt es; null = am Boden oder im Sprung.
var seat: PetFlyer.Seat
## Alle Moebel in seinem Zuhause.
var pieces: Callable = func() -> Array[Furnishing.Placed]: return [] as Array[Furnishing.Placed]

## Was noch zu tun ist, als Aufrufe nacheinander.
var _plan: Array[Callable] = []
var _leaping := false
## Der Sprung laeuft auf diesen Sitzplatz zu; null = auf den Boden nach _landing.
var _seat_goal: PetFlyer.Seat
## Von diesem Moebel springt es herunter.
var _leaves: Furnishing.Placed
var _landing := Vector3.ZERO
var _from := Vector3.ZERO
var _clip: StringName = &""
var _begun := false
var _wait := 0.0
## Soll nach der Landung anhalten.
var _halt := false
## Ein Auftritt, bei dem es sich vor und zurueck bewegt: Sekunden -> Meter nach vorn.
var _course: Callable
var _gone := 0.0


func is_perched() -> bool:
	return seat != null


func is_leaping() -> bool:
	return _leaping


## Sitzt es auf diesem Moebel, oder springt es gerade hinauf oder hinunter?
func is_using(piece: Furnishing.Placed) -> bool:
	return seat != null and _is(seat.piece, piece) or _leaping and (_seat_goal != null and _is(_seat_goal.piece, piece) or _is(_leaves, piece))


## Im Garten benutzt es das Abbild des echten Stuecks.
static func _is(used: Furnishing.Placed, piece: Furnishing.Placed) -> bool:
	return used != null and (used == piece or used.original == piece)


func go(to: Vector2, facing := NAN, exact := false, hurry := false, straight := false) -> void:
	var walk := func() -> void: _walk(to, facing, exact, hurry, straight)
	if _leaping:
		_halt = false
		_plan = [_descend, walk]
	elif seat != null:
		_begin([_descend, walk])
	else:
		_plan = []
		super(to, facing, exact, hurry, straight)


## Der letzte Teil eines Weges, an dem schon jemand wartet: neu losgehen, ohne vorher Bescheid zu geben.
func _walk(to: Vector2, facing: float, exact: bool, hurry: bool, straight: bool) -> void:
	_phase = Phase.IDLE
	super.go(to, facing, exact, hurry, straight)


## Springt oder klettert auf einen Sitzplatz.
func climb_to(goal: PetFlyer.Seat, toward := Vector2.INF) -> void:
	var up := func() -> void: _ascend(goal, toward)
	if _leaping:
		_halt = false
		_plan = [up]
	else:
		_begin([up])


## Manches schaut es sich am liebsten von oben an.
func go_near(toward: Vector3) -> void:
	var best: PetFlyer.Seat
	var least := INF
	for one in seats():
		var at := one.pose().origin
		var far := Vector2(at.x - toward.x, at.z - toward.z).length() - at.y
		if far < least:
			least = far
			best = one
	if best != null and randf() < LOOKS_FROM_ABOVE:
		climb_to(best, Vector2(toward.x, toward.z))
	else:
		super(toward)


## Alle Sitzplaetze, zu denen es einen Weg gibt.
func seats() -> Array[PetFlyer.Seat]:
	var out: Array[PetFlyer.Seat] = []
	for piece: Furnishing.Placed in pieces.call():
		if piece.data.perches.is_empty() or _foot_of(piece).is_empty():
			continue
		for i in piece.data.perches.size():
			out.append(PetFlyer.Seat.of(piece, i))
	return out


## Spielt einen Auftritt, bei dem es sich bewegt, etwa schleichen; course(Sekunden) = Meter nach vorn seit dem Beginn.
func move_along(clip: StringName, course: Callable) -> void:
	_begin([])
	_course = course
	_gone = 0.0
	_clip = clip
	_begun = false
	_wait = 0.0
	life.act(clip)


func stop() -> void:
	if _leaping:
		_plan = []
		_halt = true
	elif _course.is_valid():
		return                                                              # der Auftritt geht gleich von selbst zu Ende
	else:
		_plan = []
		super()


## Es wurde woanders hingesetzt.
func was_placed() -> void:
	seat = null
	_seat_goal = null
	_leaping = false
	_course = Callable()
	_plan = []


func _begin(plan: Array[Callable]) -> void:
	if is_busy():
		_finish(false)
	_plan = plan
	_phase = Phase.LIFT
	_facing = NAN
	_time = 0.0


func _process(delta: float) -> void:
	super(delta)
	if body == null or room == null or _phase != Phase.LIFT:
		return
	if _leaping:
		_leap(delta)
	elif _course.is_valid():
		_move(delta)
	elif not _plan.is_empty():
		(_plan.pop_front() as Callable).call()
	else:
		_finish(true)


## Ein Weg zwischendurch (zum Fuss des Moebels) ist zu Ende: Danach geht es mit dem Plan weiter.
func _finish(ok: bool) -> void:
	if ok and not _plan.is_empty():
		_time = 0.0
		life.steer = 0.0
		_fit = 1.0
		_phase = Phase.LIFT
		return
	_plan = []
	super(ok)


func _follow_ground(delta: float) -> void:
	if _leaping:
		return
	if seat != null and not seat.is_there():
		# Das Moebel wurde weggeraeumt
		seat = null
	if seat != null:
		body.position = seat.pose().origin
		return
	var floor_at: float = ground.call(body.position)
	if hop > 0.0:
		body.position.y = floor_at + hop
		return
	body.position.y = move_toward(body.position.y, floor_at, delta * (0.35 if absf(body.position.y - floor_at) < 0.2 else 4.0))


# --- hinauf und hinunter --------------------------------------------------------------------------------------------

## Der Platz am Boden, von dem aus es auf dieses Moebel geht: {spot, yaw}; leer, wenn alles verstellt ist.
func _foot_of(piece: Furnishing.Placed) -> Dictionary:
	var first := piece.data.perches[0]
	var half := piece.data.footprint / 2.0
	var ways: Array[Vector2] = [Vector2(first.x, half.y + RUN_UP), Vector2(half.x + RUN_UP, first.z), Vector2(-half.x - RUN_UP, first.z), Vector2(first.x, -half.y - RUN_UP)]
	if first.y > JUMP_UP:
		# Der Stamm steht vorn
		ways = [ways[0]]
	var best := {}
	var least := INF
	for way in ways:
		var spot := piece.beside(way)
		if not room.is_free(spot):
			continue
		var far := way.distance_to(Vector2(first.x, first.z)) + 0.15 * spot.distance_to(_here())
		if far < least:
			least = far
			best = {"spot": spot, "yaw": yaw_to(spot, piece.beside(Vector2(first.x, first.z)))}
	return best


func _ascend(goal: PetFlyer.Seat, toward: Vector2) -> void:
	if not goal.is_there():
		_finish(false)
		return
	var plan: Array[Callable] = []
	var next := 0
	if seat != null and seat.piece == goal.piece:
		next = seat.index
	else:
		if seat != null:
			plan.append(_descend)
		var foot := _foot_of(goal.piece)
		if foot.is_empty():
			_finish(false)
			return
		plan.append(func() -> void: _walk(foot.spot, foot.yaw, true, false, false))
		plan.append(func() -> void: _leap_to(PetFlyer.Seat.of(goal.piece, 0)))
	while next != goal.index:
		next += signi(goal.index - next)
		var step := PetFlyer.Seat.of(goal.piece, next)
		plan.append(func() -> void: _turn_to(step.pose().origin))
		plan.append(func() -> void: _leap_to(step))
	if toward != Vector2.INF:
		plan.append(func() -> void: _turn_to(Vector3(toward.x, 0, toward.y)))
	_plan = plan


func _descend() -> void:
	if seat == null:
		return
	var plan: Array[Callable] = []
	for i in range(seat.index - 1, -1, -1):
		var step := PetFlyer.Seat.of(seat.piece, i)
		plan.append(func() -> void: _turn_to(step.pose().origin))
		plan.append(func() -> void: _leap_to(step))
	var foot := _foot_of(seat.piece)
	var spot: Vector2 = foot.spot if not foot.is_empty() else room.nearest_free(_here())
	plan.append(func() -> void: _turn_to(Vector3(spot.x, 0, spot.y)))
	plan.append(func() -> void: _leap_to(null, spot))
	plan.append_array(_plan)
	_plan = plan


func _turn_to(at: Vector3) -> void:
	_goal = _here()
	_exact = false
	_facing = yaw_to(_here(), Vector2(at.x, at.z))
	_begin_face()


func _leap_to(goal: PetFlyer.Seat, spot := Vector2.ZERO) -> void:
	if goal != null and not goal.is_there():
		_finish(false)
		return
	_seat_goal = goal
	_landing = Vector3(spot.x, ground.call(Vector3(spot.x, 0, spot.y)), spot.y)
	_from = body.position
	_leaves = seat.piece if seat != null else null
	var rise := _target().y - _from.y
	_clip = &"climb" if rise > JUMP_UP else &"jump_up" if rise > 0.0 else &"jump_down"
	_leaping = true
	_begun = false
	_wait = 0.0
	life.act(_clip)


func _target() -> Vector3:
	if _seat_goal != null and not _seat_goal.is_there():
		_seat_goal = null
		var spot := room.nearest_free(_here())
		_landing = Vector3(spot.x, ground.call(Vector3(spot.x, 0, spot.y)), spot.y)
	return _seat_goal.pose().origin if _seat_goal != null else _landing


func _leap(delta: float) -> void:
	_wait += delta
	if life.current_act() == _clip:
		_begun = true
		seat = null
		var to := _target()
		var t := life.player.current_animation_position
		if _clip == &"climb":
			_climb(t, to)
		else:
			var share := clampf((t - LIFT_OFF) / (LANDING - LIFT_OFF), 0.0, 1.0)
			var at := _from.lerp(to, share)
			# Bogen: Er liegt nach oben wie nach unten knapp ueber der hoeheren Kante
			at.y = lerpf(_from.y, to.y, share) + (0.16 + 0.35 * absf(to.y - _from.y)) * 4.0 * share * (1.0 - share)
			body.position = at
	elif not _begun and _wait < 12.0:
		# Ein anderer Auftritt lief noch
		if not life.is_acting():
			life.act(_clip)
	else:
		body.position = _target()
		seat = _seat_goal
		_seat_goal = null
		_leaping = false
		if _halt:
			_halt = false
			_plan = []
			_finish(false)


## Rueckt beim Aufrichten an den Stamm, steigt daran hoch und schwingt sich ueber die Kante.
func _climb(t: float, to: Vector3) -> void:
	var way := Vector3(to.x - _from.x, 0, to.z - _from.z)
	var near := _from + way.normalized() * (RUN_UP - HUG)
	var rise := smoothstep(CLIMB_FROM, CLIMB_TO, t)
	var flat := _from.lerp(near, smoothstep(0.05, CLIMB_FROM, t)).lerp(to, smoothstep(CLIMB_TO - 0.3, CLIMB_TO + 0.15, t))
	body.position = Vector3(flat.x, lerpf(_from.y, to.y, rise), flat.z)


func _move(delta: float) -> void:
	_wait += delta
	if life.current_act() == _clip:
		_begun = true
		var gone: float = _course.call(life.player.current_animation_position)
		var next := _here() + Vector2(body.basis.z.x, body.basis.z.z) * (gone - _gone)
		_gone = gone
		next = room.keep_inside(next)
		body.position.x = next.x
		body.position.z = next.y
	elif not _begun and _wait < 12.0:
		if not life.is_acting():
			life.act(_clip)
	else:
		_course = Callable()
		_finish(true)
