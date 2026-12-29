class_name CoatPainter
extends PetLook
## Malt das Fell eines Tiers aus einzelnen Farben: ein Grundmuster (CoatColors), eine Fleckenzeichnung und Bereiche, die
## man eigens faerben kann. So reichen vier Masken fuer beliebig viele Kombinationen. Dazu jedes Auge fuer sich.
##
## Kennt keine Tierart; Masken, Bereiche und Teile stehen in der Tierszene. Gemalt wird einmal auf der Grafikkarte, danach
## ist das Fell eine gewoehnliche Textur. Gleiche Felle teilen sich ein Bild.

const SHADER := preload("res://game/pet/coat_paint.gdshader")
const SIZE := 1024
## Ab hier braucht das Fell den Shader fuer dunkles Fell (DyedFur).
const DARK := 0.30
const LID_SHADE := 0.80

## Das Fell ist fertig gemalt und zu sehen.
signal painted

@export var body: DyedFur
@export var lids: DyedFur
@export var nose: MeshInstance3D
## Bereich in AnimalData.looks -> Auge. "eyes:L" und "eyes:R" gehoeren beide zum Bereich "eyes".
@export var eyes: Dictionary[StringName, NodePath] = {}
@export_group("Masken")
@export var merle: Texture2D
@export var marks: Texture2D
@export var areas_a: Texture2D
@export var areas_b: Texture2D
@export_group("Bereiche")
## LookPart.id fuer das Grundmuster und die Fleckenzeichnung.
@export var pattern_part: StringName = &"coat"
@export var layout_part: StringName = &"spots"
## LookPart.id zu den sechs Bereichen der Masken; leer = gibt es bei diesem Tier nicht. "face:star" gilt nur, wenn im
## Bereich "face" die Wahl "star" getroffen ist: So hat ein Bereich mehrere Zeichnungen.
@export var area_parts: Array[StringName] = [&"back", &"head", &"face", &"chest", &"legs", &"paws"]
## Diese Bereiche haben ohne eigene Wahl die Haarfarbe des Grundmusters (CoatColors.hair).
@export var hair_parts: Array[StringName] = []

static var _done: Dictionary[String, WeakRef] = {}

var _texture: ImageTexture
var _wanted := ""


func wear(looks: Dictionary[StringName, LookData]) -> void:
	for part in eyes:
		var look := looks.get(StringName(part.get_slice(":", 0))) as LookData
		if look != null:
			_paint_eye(get_node(eyes[part]) as MeshInstance3D, look.texture())
	var pattern := looks.get(pattern_part) as CoatColors
	if pattern == null:
		return
	var recipe := recipe_of(looks)
	_color_nose(pattern.nose)
	var darkest := pattern.darkest()
	var lid := pattern.ground
	for i in area_parts.size():
		var own := _own(area_parts[i], looks)
		if own != null and own.is_painted():
			darkest = minf(darkest, own.darkest())
			if area_parts[i] in [&"head", &"face"]:
				lid = own.ground
	var dark := darkest < DARK
	lids.dye(null, Color(lid.r * LID_SHADE, lid.g * LID_SHADE, lid.b * LID_SHADE), dark)
	var key := var_to_str(recipe) + str(merle.resource_path)
	if key == _wanted:
		return
	_wanted = key
	if DisplayServer.get_name() == "headless":
		return
	var ready: ImageTexture = _done[key].get_ref() if _done.has(key) else null
	if ready == null:
		ready = await _paint(recipe)
		if ready == null:
			return
		_done[key] = weakref(ready)
	if _wanted == key:
		_texture = ready
		body.dye(ready, Color.TRANSPARENT, dark)
		painted.emit()


func is_painted() -> bool:
	return _wanted == "" or _texture != null or DisplayServer.get_name() == "headless"


## Alles, was auf das Fell kommt, als Werte fuer den Shader.
func recipe_of(looks: Dictionary[StringName, LookData]) -> Dictionary[StringName, Variant]:
	var pattern := looks[pattern_part] as CoatColors
	var layout := looks.get(layout_part) as CoatColors
	var way := Vector3.ZERO
	way[layout.layout if layout != null else 0] = 1.0
	var grounds := PackedColorArray()
	var spots := PackedColorArray()
	for part in area_parts:
		var own := _own(part, looks)
		var hair := pattern.hair if part in hair_parts else Color.TRANSPARENT
		grounds.append(own.ground if own != null and own.is_painted() else hair)
		spots.append(own.spots if own != null else Color.TRANSPARENT)
	return {&"ground": pattern.ground, &"spots": pattern.spots, &"copper": pattern.copper, &"white": pattern.white, &"layout": way,
			&"area_ground": grounds, &"area_spots": spots}


## Was in diesem Bereich ausgesucht ist; null = nichts, oder eine andere seiner Zeichnungen.
func _own(area: StringName, looks: Dictionary[StringName, LookData]) -> CoatColors:
	var own := looks.get(StringName(area.get_slice(":", 0))) as CoatColors
	return own if own == null or not ":" in area or own.id == area.get_slice(":", 1) else null


func _paint(recipe: Dictionary[StringName, Variant]) -> ImageTexture:
	var view := SubViewport.new()
	view.size = Vector2i(SIZE, SIZE)
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var sheet := ColorRect.new()
	sheet.size = Vector2(SIZE, SIZE)
	var paint := ShaderMaterial.new()
	paint.shader = SHADER
	paint.set_shader_parameter("fur", (body.target.mesh.surface_get_material(body.surface) as BaseMaterial3D).albedo_texture)
	for sheet_name: StringName in [&"merle", &"marks", &"areas_a", &"areas_b"]:
		paint.set_shader_parameter(sheet_name, get(sheet_name))
	for value in recipe:
		paint.set_shader_parameter(value, recipe[value])
	sheet.material = paint
	view.add_child(sheet)
	add_child(view)
	await RenderingServer.frame_post_draw
	if not is_inside_tree():
		return null
	var image := view.get_texture().get_image()
	view.queue_free()
	image.convert(Image.FORMAT_RGB8)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _paint_eye(ball: MeshInstance3D, texture: Texture2D) -> void:
	var material: BaseMaterial3D = null
	if texture != null:
		material = ball.mesh.surface_get_material(0).duplicate() as BaseMaterial3D
		material.albedo_texture = texture
	ball.set_surface_override_material(0, material)


func _color_nose(color: Color) -> void:
	if nose == null:
		return
	var material: BaseMaterial3D = null
	if color.a > 0.0:
		material = nose.mesh.surface_get_material(0).duplicate() as BaseMaterial3D
		material.albedo_color = color
	nose.set_surface_override_material(0, material)
