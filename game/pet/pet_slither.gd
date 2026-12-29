class_name PetSlither
extends PetWalker
## Bringt eine Schlange ans Ziel. Am Boden schlaengelt sie wie jeder andere dorthin; ihren Koerper legt SnakeBody hinter
## den Kopf. Hinauf auf einen Ast geht es mit climb_to(): Sie gleitet auf einer Linie vom Boden ueber die Punkte in
## FurnitureData.perches bis zum Boden auf der anderen Seite und darf unterwegs liegen bleiben. Ein Ast hat deshalb zwei
## freie Enden; umkehren muss sie nie.

## So weit vor den Enden des Astes sucht sie Platz am Boden.
const FOOT := Vector2(0.45, 1.5)
## So viel weiter als bis zum hoechsten Punkt schiebt sie sich, damit der Koerper gut aufliegt.
const PAST_THE_TOP := 0.5
## Beim Hinaufkommen und Heruntergehen darf sie hoechstens so steil liegen.
const STEEPEST := deg_to_rad(52.0)

## Alle Moebel in ihrem Zuhause.
var pieces: Callable = func() -> Array[Furnishing.Placed]: return [] as Array[Furnishing.Placed]

var snake: SnakeBody
## Hier liegt sie; null = am Boden.
var branch: Furnishing.Placed

var _plan: Array[Callable] = []
var _curve: Curve3D
## Zurueckgelegter Weg auf der Linie und wo sie liegen bleibt; INF = bis ganz hinunter.
var _along := 0.0
var _rest_at := INF
var _backwards := false
var _start_point := Vector3.ZERO
## So lag der Ast, als sie hinaufging; wird er verschoben, faellt sie nicht aus der Luft, sondern liegt daneben.
var _branch_pose := Transform3D.IDENTITY


func _ready() -> void:
	snake = body.get_node(^"SnakeBody")
	snake.follows = true
	life.bite_taken.connect(func(_left: int) -> void: snake.swallow())


func is_perched() -> bool:
	return branch != null


func is_using(piece: Furnishing.Placed) -> bool:
	return branch != null and branch == piece


func zone_position(zone: StringName) -> Vector3:
	var prefix := snake.spine_prefix
	if not String(zone).begins_with(prefix) or snake.spots().is_empty():
		return Vector3.INF
	return snake.spots()[mini(int(String(zone).trim_prefix(prefix)), snake.spots().size() - 1)]


func was_placed() -> void:
	branch = null
	treadmill = false
	_plan = []
	body.rotation = Vector3(0.0, body.rotation.y, 0.0)
	snake.on_ground = 1.0
	snake.settle()


func go(to: Vector2, facing := NAN, exact := false, hurry := false, straight := false) -> void:
	if branch != null:
		_begin([_descend, func() -> void: _walk(to, facing, exact, hurry, straight)])
	else:
		_plan = []
		super(to, facing, exact, hurry, straight)


## Auf dem Ast dreht sie sich nicht um; dort schaut nur der Kopf.
func face(yaw: float) -> void:
	super(yaw if branch == null else NAN)


func stop() -> void:
	_plan = []
	super()


## Schlaengelt sich auf einen Ast.
func climb_to(piece: Furnishing.Placed) -> void:
	var plan: Array[Callable] = [func() -> void: _approach(piece)]
	if branch != null:
		plan.push_front(_descend)
	_begin(plan)


## Alle Aeste, auf die sie hinauf und auf der anderen Seite wieder hinunter kann.
func branches() -> Array[Furnishing.Placed]:
	var out: Array[Furnishing.Placed] = []
	for piece: Furnishing.Placed in pieces.call():
		if piece.data.perches.size() > 2 and foot_of(piece, false) != Vector2.INF and foot_of(piece, true) != Vector2.INF:
			out.append(piece)
	return out


## Freier Platz am Boden vor einem Ende des Astes, in seiner Verlaengerung; INF, wenn dort etwas im Weg ist.
func foot_of(piece: Furnishing.Placed, at_end: bool) -> Vector2:
	var points := piece.data.perches
	var last := points[-1] if at_end else points[0]
	var before := points[-2] if at_end else points[1]
	var out := Vector2(last.x - before.x, last.z - before.z).normalized()
	for turn: float in [0.0, 0.35, -0.35, 0.7, -0.7]:
		var far := FOOT.x
		while far <= FOOT.y:
			var spot := piece.beside(Vector2(last.x, last.z) + out.rotated(turn) * far)
			if room.is_free(spot):
				return spot
			far += 0.1
	return Vector2.INF


func _begin(plan: Array[Callable]) -> void:
	if is_busy():
		_finish(false)
	_plan = plan
	_phase = Phase.LIFT
	_facing = NAN
	_exact = false
	_time = 0.0


func _walk(to: Vector2, facing: float, exact: bool, hurry: bool, straight: bool) -> void:
	_phase = Phase.IDLE
	super.go(to, facing, exact, hurry, straight)


func _approach(piece: Furnishing.Placed) -> void:
	var near := foot_of(piece, false)
	var far := foot_of(piece, true)
	if near == Vector2.INF or far == Vector2.INF:
		_finish(false)
		return
	_backwards = _here().distance_to(far) < _here().distance_to(near)
	var foot := far if _backwards else near
	var end := piece.data.perches[-1 if _backwards else 0]
	var yaw := yaw_to(foot, piece.beside(Vector2(end.x, end.z)))
	_plan = [func() -> void: _walk(foot, yaw, true, false, false), func() -> void: _mount(piece)]


func _mount(piece: Furnishing.Placed) -> void:
	if not _stands(piece):
		_finish(false)
		return
	branch = piece
	_branch_pose = piece.node.transform
	_start_point = body.position
	_draw_line()
	_along = 0.0
	var top := Vector3(0, -INF, 0)
	for point in piece.data.perches:
		top = point if point.y > top.y else top
	_rest_at = minf(_curve.get_closest_offset(piece.node.transform * top) + PAST_THE_TOP, _curve.get_baked_length() - 0.8)
	treadmill = true
	life.steer = 0.0
	life.go_to(&"walk")


## Die Linie vom Boden ueber den Ast und wieder hinunter.
func _draw_line() -> void:
	var points: PackedVector3Array = [_start_point]
	var over := branch.data.perches.duplicate()
	if _backwards:
		over.reverse()
	for point in over:
		points.append(branch.node.transform * point)
	var foot := foot_of(branch, not _backwards)
	if foot == Vector2.INF:
		foot = room.nearest_free(Vector2(points[-1].x, points[-1].z))
	points.append(Vector3(foot.x, 0.0, foot.y))
	_curve = Curve3D.new()
	_curve.bake_interval = 0.05
	for i in points.size():
		var way := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]) / 6.0
		if i == 0 or i == points.size() - 1:
			# Unten laeuft sie flach auf den Boden aus
			way = Vector3(way.x, 0.0, way.z)
		_curve.add_point(points[i], -way, way)


## Weiter nach vorn und auf der anderen Seite hinunter.
func _descend() -> void:
	if branch == null:
		return
	# Drueben kann inzwischen etwas stehen
	_draw_line()
	_rest_at = INF


func _stands(piece: Furnishing.Placed) -> bool:
	return is_instance_valid(piece.node) and not piece.node.is_queued_for_deletion() and piece in pieces.call()


func _process(delta: float) -> void:
	super(delta)
	if body == null or room == null:
		return
	if branch != null:
		if not _stands(branch) or not branch.node.transform.is_equal_approx(_branch_pose):
			_fall_off()
			return
		_glide(delta)
	snake.on_ground = move_toward(snake.on_ground, 1.0 if branch == null else 0.0, delta * 1.5)
	if _phase != Phase.LIFT:
		return
	if branch != null and (_rest_at == INF or _along < _rest_at):
		_push_on()
	elif life.is_moving() and branch != null:
		pass                                                                # laeuft gerade aus
	elif not _plan.is_empty():
		_time = 0.0
		(_plan.pop_front() as Callable).call()
	else:
		_finish(true)


## Haelt sie auf der Linie in Bewegung, bis sie dort ist, wo sie liegen will.
func _push_on() -> void:
	_time = 0.0
	if _rest_at != INF and _rest_at - _along <= _brake_distance():
		if life.heading_for() != &"stand":
			life.go_to(&"stand")
		elif not life.is_moving():
			_rest_at = _along
	elif life.heading_for() != &"walk" and not life.is_acting():
		life.go_to(&"walk")


func _brake_distance() -> float:
	return super() if life.posture == &"walk" else 0.0


## Rueckt auf der Linie vor, so schnell, wie der Clip gerade ist. Unten angekommen ist sie wieder am Boden.
func _glide(delta: float) -> void:
	_along += life.current_speed() * life.player.speed_scale * delta
	var long := _curve.get_baked_length()
	var at := _curve.sample_baked(minf(_along, long), true)
	var way := _curve.sample_baked(minf(_along + 0.12, long), true) - _curve.sample_baked(clampf(_along - 0.12, 0.0, long - 0.05), true)
	var flat := Vector2(way.x, way.z).length()
	var pitch := clampf(atan2(way.y, flat), -STEEPEST, STEEPEST)
	body.position = at
	var goal := Basis(Vector3.UP, atan2(way.x, way.z)) * Basis(Vector3.RIGHT, -pitch)
	body.basis = Basis(body.basis.get_rotation_quaternion().slerp(goal.get_rotation_quaternion(), 1.0 - exp(-delta * 9.0)))
	if _along >= long - 0.03:
		_leave()


func _leave() -> void:
	branch = null
	treadmill = false
	body.rotation = Vector3(0.0, atan2(body.basis.z.x, body.basis.z.z), 0.0)
	if _phase != Phase.LIFT and life.is_moving():
		life.go_to(&"stand")


func _fall_off() -> void:
	var spot := room.nearest_free(_here())
	var yaw := atan2(body.basis.z.x, body.basis.z.z)
	var was_busy := _phase == Phase.LIFT
	body.position = Vector3(spot.x, 0.0, spot.y)
	body.rotation = Vector3(0.0, yaw, 0.0)
	was_placed()
	if was_busy:
		if life.is_moving():
			life.go_to(&"stand")
		_finish(false)


func _follow_ground(delta: float) -> void:
	if branch == null:
		super(delta)


## Ein Weg zwischendurch ist zu Ende: Danach geht es mit dem Plan weiter.
func _finish(ok: bool) -> void:
	if ok and not _plan.is_empty():
		_time = 0.0
		life.steer = 0.0
		_fit = 1.0
		_phase = Phase.LIFT
		return
	_plan = []
	super(ok)
