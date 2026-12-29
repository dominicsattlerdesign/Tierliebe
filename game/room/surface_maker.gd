class_name SurfaceMaker
## Baut Waende und Boeden aus einer SurfaceData.

const PANEL := 1.05
const PLANK := 0.34
## Abstand der Muster auf der Tapete.
const STEP := 0.52


## Wand in eigenen Koordinaten: X von -width/2 bis width/2, Y nach oben, Z in den Raum. holes = Oeffnungen fuer Fenster und Tueren.
static func wall(data: SurfaceData, width: float, height: float, holes: Array[Rect2] = []) -> MeshInstance3D:
	var sketch := MeshSketch.new()
	var left := -width / 2
	var striped := data.pattern == SurfaceData.Pattern.STRIPES
	var stripes := roundi(width / 0.44) if striped else 1
	for i in stripes:
		_paper(sketch, left + width * i / stripes, left + width * (i + 1) / stripes, height, holes, data.colors[i % data.colors.size()] if striped else data.colors[0])
	if not striped and data.pattern != SurfaceData.Pattern.PLAIN:
		_motifs(sketch, data, width, height, holes)
	# Holztaefelung unten: helle Bretter mit Fuge, dazu Leisten
	var boards := roundi(width / 0.3)
	for i in boards:
		for part in _around(left + width * i / boards, left + width * (i + 1) / boards, holes, PANEL):
			if part.y - part.x > 0.05:
				sketch.board(part.x, part.y, 0.0, PANEL, 0.012, data.panel_color)
	for part in _around(left, left + width, holes, PANEL):
		sketch.bar(part.x, part.y, 0.0, 0.17, 0.045, data.panel_color)
		sketch.bar(part.x, part.y, PANEL - 0.03, PANEL + 0.05, 0.05, data.panel_color)
	sketch.bar(left, left + width, height - 0.12, height, 0.06, data.panel_color)
	return _finish(sketch, &"plain")


static func floor_mesh(data: SurfaceData, size: Vector2) -> MeshInstance3D:
	var sketch := MeshSketch.new()
	match data.pattern:
		SurfaceData.Pattern.CARPET:
			var corners := [Vector3(-size.x / 2, 0, size.y / 2), Vector3(size.x / 2, 0, size.y / 2), Vector3(size.x / 2, 0, -size.y / 2), Vector3(-size.x / 2, 0, -size.y / 2)]
			sketch.add(corners, data.colors[0], Vector3.UP, corners.map(func(p: Vector3) -> Vector2: return Vector2(p.x, p.z)))
			return _finish(sketch, &"plush")
		SurfaceData.Pattern.TILES:
			_squares(size, 0.62, func(x0: float, x1: float, z0: float, z1: float, column: int, row: int) -> void:
				sketch.plank(x0, x1, z0, z1, data.colors[(column + row) % data.colors.size()], 0.0))
			return _finish(sketch, &"plain")
		SurfaceData.Pattern.PARQUET:
			_parquet(sketch, data, size)
		_:
			_planks(sketch, data, size)
	return _finish(sketch, &"wood")


static func _finish(sketch: MeshSketch, material: StringName) -> MeshInstance3D:
	var mesh := sketch.build(PropLook.material(material))
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh


static func _paper(sketch: MeshSketch, x0: float, x1: float, height: float, holes: Array[Rect2], color: Color) -> void:
	for part in _around(x0, x1, holes, height):
		sketch.quad(part.x, part.y, PANEL, height, 0.0, color)
	for hole in holes:
		var m0 := maxf(x0, hole.position.x)
		var m1 := minf(x1, hole.end.x)
		if m1 > m0:
			if hole.position.y > PANEL:
				sketch.quad(m0, m1, PANEL, hole.position.y, 0.0, color)
			sketch.quad(m0, m1, hole.end.y, height, 0.0, color)


## Was von der Strecke x0 bis x1 neben den Oeffnungen uebrig bleibt, die unter below beginnen: [von, bis].
static func _around(x0: float, x1: float, holes: Array[Rect2], below: float) -> Array[Vector2]:
	var parts: Array[Vector2] = [Vector2(x0, x1)]
	for hole in holes:
		if hole.position.y >= below:
			continue
		var next: Array[Vector2] = []
		for part in parts:
			for piece: Vector2 in [Vector2(part.x, minf(part.y, hole.position.x)), Vector2(maxf(part.x, hole.end.x), part.y)]:
				if piece.y > piece.x:
					next.append(piece)
		parts = next
	return parts


## Versetzte Reihen; nichts wird von Ecken, Leisten oder dem Fenster angeschnitten.
static func _motifs(sketch: MeshSketch, data: SurfaceData, width: float, height: float, holes: Array[Rect2]) -> void:
	var columns := roundi(width / STEP)
	var step := width / columns
	var rows := roundi((height - PANEL - 0.25) / (STEP * 0.8))
	var tones := maxi(data.colors.size() - 1, 1)
	for row in rows:
		var y := PANEL + 0.12 + (height - PANEL - 0.29) * (row + 0.5) / rows
		var shifted := row % 2
		for column in columns - shifted:
			var at := Vector2(-width / 2 + step * (column + 0.5 + shifted * 0.5), y)
			if holes.any(func(hole: Rect2) -> bool: return hole.grow(0.1).has_point(at)):
				continue
			var color := data.colors[1 + (column + row) % tones] if data.colors.size() > 1 else data.colors[0]
			_motif(sketch, data.pattern, at, column + row, color)


static func _motif(sketch: MeshSketch, pattern: SurfaceData.Pattern, at: Vector2, number: int, color: Color) -> void:
	const Z := 0.005
	match pattern:
		SurfaceData.Pattern.DOTS:
			sketch.shape(at, _ring(18), 0.062, 0.0, Z, color)
		SurfaceData.Pattern.HEARTS:
			var heart := PackedVector2Array()
			for i in 28:
				var t := TAU * i / 28
				heart.append(Vector2(-pow(sin(t), 3), (13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t)) / 16.0))
			sketch.shape(at, heart, 0.085, deg_to_rad(10.0 if number % 2 else -10.0), Z, color)
		SurfaceData.Pattern.STARS:
			var star := PackedVector2Array()
			for i in 40:
				star.append(Vector2.from_angle(PI / 2 + TAU * i / 40) * (0.76 + 0.24 * cos(5 * TAU * i / 40)))
			sketch.shape(at, star, 0.095 if number % 3 else 0.065, deg_to_rad(number * 25.0), Z, color)
		SurfaceData.Pattern.PAWS:
			var turn := deg_to_rad(18.0 if number % 2 else -18.0)
			sketch.shape(at + Vector2(0, -0.022).rotated(turn), _ring(18, Vector2(1.0, 0.8)), 0.055, turn, Z, color)
			for toe: Vector2 in [Vector2(-0.066, 0.03), Vector2(-0.024, 0.066), Vector2(0.024, 0.066), Vector2(0.066, 0.03)]:
				sketch.shape(at + toe.rotated(turn), _ring(12, Vector2(0.8, 1.0)), 0.022, turn, Z, color)
		SurfaceData.Pattern.LEAVES:
			var leaf := PackedVector2Array()
			for i in 20:
				var t := TAU * i / 20
				leaf.append(Vector2(cos(t), sin(t) * 0.42 * (1.0 - 0.35 * cos(t))))
			for side: float in [-1.0, 1.0]:
				var turn := PI / 2 + side * 0.62 + (0.2 if number % 2 else -0.2)
				sketch.shape(at + Vector2.from_angle(turn) * 0.062, leaf, 0.066, turn, Z, color.lightened(0.0 if side > 0 else 0.12))


static func _ring(corners: int, stretch := Vector2.ONE) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in corners:
		points.append(Vector2.from_angle(TAU * i / corners) * stretch)
	return points


static func _planks(sketch: MeshSketch, data: SurfaceData, size: Vector2) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var rows := roundi(size.y / PLANK)
	for row in rows:
		var z0 := -size.y / 2 + size.y * row / rows
		var x := -size.x / 2 - random.randf_range(0.2, 1.8)
		while x < size.x / 2:
			var next := x + random.randf_range(1.5, 2.6)
			if next > -size.x / 2:
				sketch.plank(maxf(x, -size.x / 2), minf(next, size.x / 2), z0, z0 + size.y / rows, data.colors[random.randi() % data.colors.size()], random.randf())
			x = next


## Wuerfelparkett: Felder aus vier Staeben, abwechselnd laengs und quer.
static func _parquet(sketch: MeshSketch, data: SurfaceData, size: Vector2) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 7
	_squares(size, 0.72, func(x0: float, x1: float, z0: float, z1: float, column: int, row: int) -> void:
		for i in 4:
			var color := data.colors[random.randi() % data.colors.size()]
			var a := i / 4.0
			var b := (i + 1) / 4.0
			if (column + row) % 2:
				sketch.plank(x0, x1, lerpf(z0, z1, a), lerpf(z0, z1, b), color, random.randf())
			else:
				sketch.plank(lerpf(x0, x1, a), lerpf(x0, x1, b), z0, z1, color, random.randf(), true))


static func _squares(size: Vector2, side: float, lay: Callable) -> void:
	var columns := roundi(size.x / side)
	var rows := roundi(size.y / side)
	for row in rows:
		for column in columns:
			lay.call(-size.x / 2 + size.x * column / columns, -size.x / 2 + size.x * (column + 1) / columns,
					-size.y / 2 + size.y * row / rows, -size.y / 2 + size.y * (row + 1) / rows, column, row)
