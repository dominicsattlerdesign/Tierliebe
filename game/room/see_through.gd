class_name SeeThrough
extends Node
## Macht Moebel durchscheinend, die zwischen Kamera und Tier stehen, damit man es nie aus den Augen verliert.

const FADED := 0.16
const SECONDS := 0.3
## Im Aquarium schwimmt der Fisch staendig hinter etwas vorbei: Deko wird dort nur halb durchscheinend, langsamer,
## und bleibt es kurz, damit nichts auftaucht und verschwindet.
const FADED_IN_WATER := 0.5
const SECONDS_IN_WATER := 0.6
const LINGER := 0.8

@export var furnishing: Furnishing
@export var pet: Pet
@export var rig: FollowCamera
@export var decorator: Decorator

## Das Gehege, das gerade besucht wird; sonst null.
var enclosure: Enclosure
var outdoors: Outdoors

## Moebel -> [Deckkraft, eigene Materialien]. Nur, solange es nicht ganz deckend ist.
var _fading: Dictionary[Furnishing.Placed, Array] = {}
static var _depth: StandardMaterial3D
## Moebel -> so lange bleibt es noch blass (nur Aquarium).
var _linger: Dictionary[Furnishing.Placed, float] = {}
## Netz -> seine Dreiecke, um genau zu treffen statt nur den Quader.
var _shapes: Dictionary[Mesh, TriangleMesh] = {}


func _process(delta: float) -> void:
	var in_garden := outdoors != null and outdoors.is_shown
	var pieces := outdoors.garden.furnishing.placed + outdoors.garden.trees if in_garden else furnishing.placed.duplicate()
	var inside := not in_garden and enclosure != null and not enclosure.is_away()
	if inside:
		pieces.append_array(enclosure.furnishing.placed)
		pieces.append_array(enclosure.posts)
		pieces.append_array(enclosure.screens)
	var covering: Array[Furnishing.Placed] = []
	if inside:
		covering = _covering()
	for piece: Furnishing.Placed in pieces:
		var blocks := piece in covering or _in_the_way(piece) if piece.data != null else enclosure.looks_through(piece, rig.camera.global_position) if inside and piece in enclosure.screens else _post_in_the_way(piece)
		# Fisch und Vogel sind staendig unterwegs
		var swims := piece.data != null and _is_airy(piece)
		if swims:
			_linger[piece] = LINGER if blocks else maxf(_linger.get(piece, 0.0) - delta, 0.0)
			blocks = _linger[piece] > 0.0
		var goal := (FADED_IN_WATER if swims else FADED) if blocks else 1.0
		if goal < 1.0 and not _fading.has(piece):
			_fading[piece] = [1.0, fade_materials(piece.node)]
		if not _fading.has(piece):
			continue
		var alpha := move_toward(float(_fading[piece][0]), goal, delta / (SECONDS_IN_WATER if swims else SECONDS))
		_fading[piece][0] = alpha
		if alpha >= 1.0:
			_restore(piece)
			_fading.erase(piece)
			continue
		for material: StandardMaterial3D in _fading[piece][1]:
			material.albedo_color.a = alpha
	for other in _others():
		other.steps_aside = other.piece_in_room() in covering and not other.is_away()
	if enclosure != null:
		for one: PetHome in enclosure.inmates():
			if one is Enclosure:
				one.steps_aside = false
	for piece: Furnishing.Placed in _fading.keys():
		if not piece in pieces:
			if is_instance_valid(piece.node):
				_restore(piece)
			_fading.erase(piece)
	for piece: Furnishing.Placed in _linger.keys():
		if not piece in pieces:
			_linger.erase(piece)


## Gehege, die zwischen der Kamera und dem besuchten stehen: Ihr Inhalt verschwindet, der Rahmen wird blass.
func _covering() -> Array[Furnishing.Placed]:
	var out: Array[Furnishing.Placed] = []
	var visited := enclosure.piece_in_room()
	if outdoors == null or visited == null or decorator.active:
		return out
	var eye := rig.camera.global_position
	for other in _others():
		var piece := other.piece_in_room()
		var to_piece := piece.node.global_transform.affine_inverse()
		var hidden := 0
		for x: float in [0.2, 0.5, 0.8]:
			for z: float in [0.2, 0.5, 0.8]:
				var point := visited.node.global_transform * (visited.bounds.position + visited.bounds.size * Vector3(x, 0.45, z))
				hidden += int(piece.bounds.intersects_segment(to_piece * eye, to_piece * point) != null)
		# Einmal blass, bleibt es das etwas laenger
		if hidden >= (1 if other.steps_aside else 2):
			out.append(piece)
	return out


## Alle Gehege, in denen gerade niemand zu Besuch ist.
func _others() -> Array[Enclosure]:
	var out: Array[Enclosure] = []
	if outdoors != null:
		for home in outdoors.homes:
			if home is Enclosure and (enclosure == null or home.host() != enclosure.host()) and home.piece_in_room() != null:
				out.append(home)
	return out


func is_faded(piece: Furnishing.Placed) -> bool:
	return _fading.has(piece)


func _in_the_way(piece: Furnishing.Placed) -> bool:
	# Worauf es sitzt oder gerade springt, bleibt immer zu sehen
	if enclosure != null and enclosure.pet.walker.is_using(piece):
		return false
	# Ein duenner Ast verdeckt nichts
	if piece.data.category == ItemData.Category.CLIMB or piece.data.flat or piece.data.soft or piece.data.floats or piece.data.is_essential() or decorator.active:
		return false
	var to_piece := piece.node.global_transform.affine_inverse()
	var eye := to_piece * rig.camera.global_position
	var up := pet.global_basis.y
	var center := pet.model.global_position
	if piece.data.entrance > 0.0 and piece.bounds.has_point(to_piece * (center + up * 0.4)):
		# Im Laufrad und durch die Haustuer sieht man das Tier auch so
		if piece.data.role == &"wheel" or eye.z > piece.bounds.end.z:
			return false
	# Eine verdeckte Pfote allein zaehlt noch nicht
	var hidden := 0
	# Etwas kleiner als das Ding; ganz Duennes wie eine Wimpelkette darf dabei nicht ins Minus rutschen
	var size := piece.bounds.size
	var bounds := piece.bounds.grow(-minf(0.04, minf(size.x, minf(size.y, size.z)) * 0.4))
	for point in _body_points(0.25):
		var hit := bounds.intersects_segment(eye, to_piece * point) != null
		if hit and _is_airy(piece):
			hit = _really_hit(piece, rig.camera.global_position, point)
		hidden += int(hit)
	return hidden >= 2


## Sitzt und schwimmt das Tier staendig mitten darin? Dann zaehlt nur, was es wirklich verdeckt.
func _is_airy(piece: Furnishing.Placed) -> bool:
	return (pet.animal.swims or pet.animal.flies) and (piece.data.habitat == pet.animal.habitat.id or piece.data.made_for == pet.animal.habitat.id)


## Trifft die Sicht wirklich Stein, oder geht sie durch den Torbogen oder ueber die Mauer hinweg?
func _really_hit(piece: Furnishing.Placed, from: Vector3, to: Vector3) -> bool:
	for mesh in PropLook.meshes(piece.node):
		if not _shapes.has(mesh.mesh):
			_shapes[mesh.mesh] = mesh.mesh.generate_triangle_mesh()
		var inward := mesh.global_transform.affine_inverse()
		if not _shapes[mesh.mesh].intersect_segment(inward * from, inward * to).is_empty():
			return true
	return false


## Ein schmaler Pfosten verdeckt nie viel auf einmal, stoert aber schon vor dem Gesicht. Ist er einmal blass, bleibt er
## es etwas laenger, sonst flackert er, wenn das Tier daran entlanglaeuft.
func _post_in_the_way(post: Furnishing.Placed) -> bool:
	if decorator.active:
		return false
	var to_post := post.node.global_transform.affine_inverse()
	var eye := to_post * rig.camera.global_position
	var bounds := post.bounds.grow(0.05 if _fading.has(post) else 0.02)
	return _body_points(0.32).any(func(point: Vector3) -> bool: return bounds.intersects_segment(eye, to_post * point) != null)


## Kopf, Rumpf und beide Seiten des Tiers; width = halbe Breite in seinen eigenen Metern.
func _body_points(width: float) -> Array[Vector3]:
	var up := pet.global_basis.y
	var center := pet.model.global_position
	var side := rig.camera.global_basis.x * width * up.length()
	# Der Fisch hat seinen Ursprung in der Mitte, nicht an den Pfoten
	var middle := center + up * (0.0 if pet.animal.swims else 0.3)
	return [pet.to_global(pet.head_position()), middle + up * 0.05, middle + side, middle - side]


## Gibt einem Modell eigene, durchscheinende Materialien und liefert sie.
static func fade_materials(node: Node3D) -> Array:
	var out := {}
	for mesh in PropLook.meshes(node):
		for i in mesh.mesh.get_surface_count():
			var shared := mesh.get_surface_override_material(i)
			# Blaetter haben ein eigenes Material und bleiben, wie sie sind
			if not shared is StandardMaterial3D:
				continue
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
static func _front_only() -> StandardMaterial3D:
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
			var own := mesh.get_surface_override_material(i)
			if own != null and own.has_meta("shared"):
				mesh.set_surface_override_material(i, own.get_meta("shared"))
