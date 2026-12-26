class_name SeeThrough
extends Node
## Macht Moebel durchscheinend, die zwischen Kamera und Tier stehen, damit man es nie aus den Augen verliert.

const FADED := 0.16
const SECONDS := 0.3

@export var furnishing: Furnishing
## Einrichtung des Geheges, das gerade besucht wird; sonst null.
var cage: Furnishing

@export var pet: Pet
@export var rig: FollowCamera
@export var decorator: Decorator

## Moebel -> [Deckkraft, eigene Materialien]. Nur, solange es nicht ganz deckend ist.
var _fading: Dictionary[Furnishing.Placed, Array] = {}
var _depth: StandardMaterial3D


func _process(delta: float) -> void:
	var pieces := furnishing.placed.duplicate()
	if cage != null:
		pieces.append_array(cage.placed)
	for piece: Furnishing.Placed in pieces:
		var goal := FADED if _in_the_way(piece) else 1.0
		if goal < 1.0 and not _fading.has(piece):
			_fading[piece] = [1.0, _own_materials(piece)]
		if not _fading.has(piece):
			continue
		var alpha := move_toward(float(_fading[piece][0]), goal, delta / SECONDS)
		_fading[piece][0] = alpha
		if alpha >= 1.0:
			_restore(piece)
			_fading.erase(piece)
			continue
		for material: StandardMaterial3D in _fading[piece][1]:
			material.albedo_color.a = alpha
	for piece: Furnishing.Placed in _fading.keys():
		if not piece in pieces:
			if is_instance_valid(piece.node):
				_restore(piece)
			_fading.erase(piece)


func is_faded(piece: Furnishing.Placed) -> bool:
	return _fading.has(piece)


func _in_the_way(piece: Furnishing.Placed) -> bool:
	if piece.data.flat or piece.data.is_essential() or decorator.active:
		return false
	var to_piece := piece.node.global_transform.affine_inverse()
	var eye := to_piece * rig.camera.global_position
	var up := pet.global_basis.y
	var center := pet.model.global_position
	if piece.data.entrance > 0.0 and piece.bounds.has_point(to_piece * (center + up * 0.4)):
		# Im Laufrad und durch die Haustuer sieht man das Tier auch so
		if piece.data.role == &"wheel" or eye.z > piece.bounds.end.z:
			return false
	# Kopf, Rumpf und beide Seiten: Eine verdeckte Pfote allein zaehlt noch nicht
	var side := rig.camera.global_basis.x * 0.25 * up.length()
	var hidden := 0
	for point: Vector3 in [pet.to_global(pet.head_position()), center + up * 0.35, center + up * 0.3 + side, center + up * 0.3 - side]:
		hidden += int(piece.bounds.grow(-0.04).intersects_segment(eye, to_piece * point) != null)
	return hidden >= 2


func _own_materials(piece: Furnishing.Placed) -> Array:
	var out := {}
	for mesh in PropLook.meshes(piece.node):
		for i in mesh.mesh.get_surface_count():
			var shared := mesh.get_surface_override_material(i)
			if not out.has(shared):
				var own := shared.duplicate() as StandardMaterial3D
				own.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				own.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
				own.render_priority = 2
				own.next_pass = _front_only()
				own.set_meta("shared", shared)
				out[shared] = own
			mesh.set_surface_override_material(i, out[shared])
	return out.values()


## Unsichtbarer Durchgang, der vor der Farbe nur die Tiefe schreibt: So sieht man allein die Vorderseite des
## Moebels, nicht sein Innenleben. Kommt nach allem anderen Durchscheinenden, damit dahinter nichts verschwindet.
func _front_only() -> StandardMaterial3D:
	if _depth == null:
		_depth = StandardMaterial3D.new()
		_depth.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_depth.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_depth.albedo_color = Color(0, 0, 0, 0)
		_depth.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
		_depth.render_priority = 1
	return _depth


func _restore(piece: Furnishing.Placed) -> void:
	for mesh in PropLook.meshes(piece.node):
		for i in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(i, mesh.get_surface_override_material(i).get_meta("shared"))
