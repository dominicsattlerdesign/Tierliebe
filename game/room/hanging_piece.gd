class_name HangingPiece
extends Node3D
## Etwas, das an der Decke haengt und pendelt: Schaukel, Gloeckchen, Seil. Der Ursprung liegt am Boden darunter, damit
## Einrichten und Spielstand wie bei allem anderen gehen; gependelt wird um die Decke.

const ROPE := Color(0.89, 0.78, 0.60)
const GRAVITY := 9.8
## So viel vom Schwung bleibt je Sekunde.
const KEEPS := 0.55
const STEEPEST := deg_to_rad(26.0)
## Weiter (Meter) pendelt nichts aus, sonst stiesse es ans Gitter.
const FARTHEST := 0.42

var data: FurnitureData
## Auslenkung nach vorn und zur Seite (Bogenmass) und ihre Geschwindigkeit.
var tilt := Vector2.ZERO
var speed := Vector2.ZERO
var ceiling := 0.0

var _model: Node3D
var _ropes: Array[MeshInstance3D] = []


static func create(from: FurnitureData) -> HangingPiece:
	var piece := HangingPiece.new()
	piece.data = from
	piece._model = PropLook.create(from.model)
	piece.add_child(piece._model)
	return piece


## Haengt es an eine Decke in dieser Hoehe.
func hang(height: float) -> void:
	if is_equal_approx(height, ceiling):
		return
	ceiling = height
	for rope in _ropes:
		rope.queue_free()
	_ropes.clear()
	for hook in data.hooks:
		if ceiling - hook.y < 0.03:
			continue
		var rope := MeshInstance3D.new()
		var shape := CylinderMesh.new()
		shape.top_radius = 0.02
		shape.bottom_radius = 0.02
		shape.height = ceiling - hook.y
		shape.radial_segments = 8
		shape.rings = 1
		var look := StandardMaterial3D.new()
		look.resource_name = "rope"
		look.albedo_color = ROPE * PropLook.CALM
		look.roughness = 1.0
		rope.mesh = shape
		rope.set_surface_override_material(0, look)
		rope.position = Vector3(hook.x, (ceiling + hook.y) / 2.0, hook.z)
		_model.add_child(rope)
		_ropes.append(rope)
		if data.habitat == &"living_room":
			_ropes.append(_rosette(rope, shape))


## Holzscheibe, an der das Seil unter der Zimmerdecke haengt.
func _rosette(rope: MeshInstance3D, string: CylinderMesh) -> MeshInstance3D:
	string.top_radius = 0.008
	string.bottom_radius = 0.008
	var disc := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = 0.075
	shape.bottom_radius = 0.055
	shape.height = 0.035
	shape.radial_segments = 24
	shape.rings = 1
	var look := StandardMaterial3D.new()
	look.resource_name = "rope"
	look.albedo_color = Color("c99260") * PropLook.CALM
	look.roughness = 0.6
	disc.mesh = shape
	disc.set_surface_override_material(0, look)
	disc.position = rope.position + Vector3.UP * string.height / 2.0
	_model.add_child(disc)
	return disc


## Gibt ihm einen Schubs, in Bogenmass je Sekunde.
func push(amount: Vector2) -> void:
	speed += amount


func swing_length() -> float:
	return maxf(ceiling - data.heights().x, 0.5)


## Lage eines Punktes samt Schwung, in den Koordinaten des Zuhauses.
func moved(at: Vector3) -> Transform3D:
	return transform * _model.transform * Transform3D(Basis.IDENTITY, at)


func farthest_tilt() -> float:
	return minf(STEEPEST, FARTHEST / swing_length())


func _process(delta: float) -> void:
	if tilt.is_zero_approx() and speed.is_zero_approx():
		return
	delta = minf(delta, 0.05)
	speed += -tilt * GRAVITY / swing_length() * delta
	speed *= pow(KEEPS, delta)
	tilt = (tilt + speed * delta).limit_length(farthest_tilt())
	if tilt.length() < 0.002 and speed.length() < 0.004:
		tilt = Vector2.ZERO
		speed = Vector2.ZERO
	var turn := Basis(Vector3.RIGHT, -tilt.x) * Basis(Vector3.BACK, tilt.y)
	var up := Vector3.UP * ceiling
	_model.transform = Transform3D(turn, up - turn * up)
