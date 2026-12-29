class_name FeatherWand
extends Node3D
## Die Federangel in der Hand: Die Feder haengt an einer Schnur, schwingt der Hand etwas hinterher und flattert.
## Liegt im selben Koordinatensystem wie der Ort, zu dem sie gefuehrt wird.

const STRING := 0.52
const SEGMENTS := 6
const STIFF := 46.0
const DAMPING := 6.5

## In der Voliere: Der Stab kommt von vorn durchs Gitter statt von oben.
var is_low := false
## Sitzt fest am Stab, etwa ein Ring: keine Schnur, der Stab geht senkrecht nach oben aus dem Wasser.
var is_stiff := false
## Dorthin schaut dann die Oeffnung, waagerecht.
var axis := Vector3.RIGHT
## Wo die Feder ist.
var lure := Vector3.ZERO

var _tip := Vector3.ZERO
var _speed := Vector3.ZERO
## 0 = haengt frei, 1 = liegt flach unter einer Pfote.
var _flat := 0.0
var _clock := 0.0
var _feather: Node3D
var _rod: Node3D
var _string: Array[MeshInstance3D] = []


func _init(model: PackedScene) -> void:
	top_level = false
	var both := PropLook.create(model)
	_feather = both.get_node("lure")
	_rod = both.get_node("rod")
	for part: Node3D in [_feather, _rod]:
		both.remove_child(part)
		part.owner = null
		add_child(part)
	both.free()
	var thread := CylinderMesh.new()
	thread.top_radius = 0.005
	thread.bottom_radius = 0.005
	thread.height = 1.0
	thread.radial_segments = 5
	thread.rings = 1
	var look := StandardMaterial3D.new()
	look.albedo_color = Color("efe2cd")
	for i in SEGMENTS:
		var piece := MeshInstance3D.new()
		piece.mesh = thread
		piece.material_override = look
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(piece)
		_string.append(piece)


func start_at(at: Vector3) -> void:
	lure = at
	_tip = at + Vector3.UP * STRING
	_speed = Vector3.ZERO


## Ein Tier hat sie erwischt oder losgelassen: Sie huepft.
func flick(speed: Vector3) -> void:
	_speed += speed


## to = wohin die Hand die Feder fuehrt, toward_child = waagerecht zum Kind hin, held_at = dort haelt eine Pfote sie fest.
func follow(to: Vector3, toward_child: Vector3, delta: float, held_at := Vector3.INF) -> void:
	delta = minf(delta, 0.04)
	_clock += delta
	if is_stiff:
		var before := lure
		lure = lure.lerp(to + Vector3.UP * 0.03 * sin(_clock * 1.7), 1.0 - exp(-12.0 * delta))
		_speed = _speed.lerp((lure - before) / maxf(delta, 0.001), 1.0 - exp(-7.0 * delta))
		# Fast quer zum Blick: So sieht das Kind die Fische hindurchschwimmen und den Ring trotzdem rund
		axis = (toward_child.cross(Vector3.UP) * -0.9 + toward_child * 0.42).normalized()
		# Unter Wasser zieht es den Stab beim Bewegen etwas schraeg
		var up := (Vector3.UP + (_speed * 0.05).limit_length(0.22)).normalized()
		_feather.transform = Transform3D(Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, atan2(axis.x, axis.z)), lure)
		_rod.transform = _feather.transform
		for piece in _string:
			piece.visible = false
		return
	_tip = _tip.lerp(to + Vector3.UP * STRING, 1.0 - exp(-11.0 * delta))
	if held_at != Vector3.INF:
		lure = lure.lerp(held_at, 1.0 - exp(-18.0 * delta))
		_speed = Vector3.ZERO
	else:
		# Sie flattert, je schneller, desto mehr
		var lively := 0.25 + minf(_speed.length(), 3.0) * 0.5
		var flutter := Vector3(sin(_clock * 7.3), 0.5 * sin(_clock * 9.1 + 1.0), cos(_clock * 6.1)) * lively
		var hang := _tip + Vector3.DOWN * STRING
		_speed += ((hang - lure) * STIFF - _speed * DAMPING + flutter * 2.2) * delta
		lure += _speed * delta
		# Die Schnur dehnt sich nicht beliebig
		var line := lure - _tip
		if line.length() > STRING * 1.25:
			lure = _tip + line.normalized() * STRING * 1.25
		# Und durch den Boden haengt sie auch nicht
		lure.y = maxf(lure.y, to.y - 0.08)
	_flat = move_toward(_flat, 0.0 if held_at == Vector3.INF else 1.0, delta * 7.0)
	_place(toward_child)


func _place(toward_child: Vector3) -> void:
	_feather.position = lure
	var up := (_tip - lure).normalized() if _tip.distance_to(lure) > 0.01 else Vector3.UP
	up = (up + Vector3(-_speed.x, 0.0, -_speed.z) * 0.12).normalized()
	if _flat > 0.0:
		# Festgehalten liegen die Federn auf dem Boden, statt darin zu stecken
		var lying := (toward_child.cross(Vector3.UP) + Vector3.UP * 0.12).normalized()
		up = up.lerp(lying, _flat).normalized()
	_feather.basis = Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, _clock * 0.6)
	# Der Stab zeigt schraeg nach oben zur rechten Hand des Kindes
	var along := (toward_child * 0.35 + toward_child.cross(Vector3.UP) * -0.42 + Vector3.UP * 0.8).normalized()
	if is_low:
		along = (toward_child * 0.85 + toward_child.cross(Vector3.UP) * -0.3 + Vector3.UP * 0.4).normalized()
	_rod.transform = Transform3D(Basis(Quaternion(Vector3.UP, along)), _tip)
	var slack := maxf(STRING - _tip.distance_to(lure), 0.0)
	var from := _tip
	for i in SEGMENTS:
		var share := float(i + 1) / SEGMENTS
		var next := _tip.lerp(lure, share) + Vector3.DOWN * slack * 0.6 * 4.0 * share * (1.0 - share) + Vector3(_speed.x, 0, _speed.z) * 0.03 * sin(share * PI)
		var way := next - from
		_string[i].transform = Transform3D(Basis(Quaternion(Vector3.UP, way.normalized() if way.length() > 0.0001 else Vector3.UP)).scaled_local(Vector3(1, maxf(way.length(), 0.001), 1)), (from + next) / 2.0)
		from = next
