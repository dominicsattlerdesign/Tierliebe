class_name Terrarium
extends Enclosure
## Das Zuhause einer Schlange: ringsum Glas, eine warme Seite unter der Waermelampe und eine kuehle. Die Lampe laesst
## sich verstellen und verstellt sich mit der Zeit ein wenig von selbst; ob es am Sonnenplatz angenehm ist, entscheidet,
## wie gut das Aufwaermen (Bask) tut.

signal heat_changed(degrees: float)

const COOLEST := 24.0
const HOTTEST := 40.0
## Zwischen diesen Graden ist es am Sonnenplatz genau richtig.
const COZY := Vector2(30.0, 34.0)
## Weit weg von der Lampe.
const SHADE := 24.0
## So schnell verstellt sich die Lampe (Grad je Minute).
const DRIFT := 0.45
## Der Kopf reicht so weit nach vorn: Der Weg haelt deshalb Abstand zum Glas.
const NOSE := Vector2(0.8, 0.8)

const GLOW := preload("res://game/terrarium/glow.gdshader")

var heat := 32.0

var _drift_to := 32.0
var _shown := -1.0
var _light := ShaderMaterial.new()
var _cones: Dictionary[Furnishing.Placed, Node3D] = {}


func _make_map() -> RoomMap:
	return RoomMap.new(size - NOSE, animal.walk_radius)


func connect_parts(camera: Camera3D) -> void:
	super(camera)
	_light.shader = GLOW
	_choose_drift()
	_show_heat()
	_light_lamps()


func _process(delta: float) -> void:
	super(delta)
	if shares != null:
		heat = (shares as Terrarium).heat
		_show_heat()
		return
	heat = move_toward(heat, _drift_to, DRIFT / 60.0 * minf(delta, 1.0))
	if is_equal_approx(heat, _drift_to):
		_choose_drift()
	_show_heat()


## Mal wird es dort etwas waermer, mal etwas kuehler.
func _choose_drift() -> void:
	_drift_to = clampf(heat + [-1.0, 1.0].pick_random() * randf_range(3.0, 6.0), COOLEST + 1.0, HOTTEST - 1.0)


## Das Kind dreht an der Lampe.
func turn_heat(degrees: float) -> void:
	if shares != null:
		(shares as Terrarium).turn_heat(degrees)
		heat = (shares as Terrarium).heat
		_show_heat()
		return
	heat = clampf(roundf(heat) + degrees, COOLEST, HOTTEST)
	_choose_drift()
	_show_heat()


## 1 = genau richtig, 0 = viel zu kalt oder viel zu heiss.
func comfort() -> float:
	return clampf(minf(inverse_lerp(COOLEST, COZY.x, heat), inverse_lerp(HOTTEST, COZY.y, heat)), 0.0, 1.0)


func is_too_cold() -> bool:
	return roundf(heat) < COZY.x


func is_too_hot() -> bool:
	return roundf(heat) > COZY.y


## Am kuehlen Ende folgt die Temperatur der Lampe nur ein wenig.
func shade_degrees() -> float:
	return SHADE + (heat - 32.0) * 0.2


## Die Sonnenplatte unter der Lampe: {spot, yaw}; leer, wenn man nicht herankommt.
func sun() -> Dictionary:
	var lamps := world.usable(&"heat")
	return {} if lamps.is_empty() else {"spot": lamps[0].spot, "yaw": lamps[0].yaw}


func _show_heat() -> void:
	if absf(heat - _shown) < 0.05:
		return
	_shown = heat
	# In der Kaelte kuehlt sie schneller aus, in der Hitze bekommt sie mehr Durst
	needs.steady_pace[&"warmth"] = 1.0 + clampf((COZY.x - heat) / 4.0, 0.0, 1.5)
	needs.steady_pace[&"thirst"] = 1.0 + clampf((heat - COZY.y) / 4.0, 0.0, 1.5)
	var share := inverse_lerp(COOLEST, HOTTEST, heat)
	_light.set_shader_parameter(&"glow", Color(1.0, 0.86, 0.55).lerp(Color(1.0, 0.52, 0.22), share) * lerpf(0.22, 0.75, share))
	heat_changed.emit(heat)


func _on_furniture_changed() -> void:
	super()
	_light_lamps()


## Ein sichtbarer Lichtkegel unter jeder Waermelampe; echtes Licht waere fuers Handy zu teuer.
func _light_lamps() -> void:
	if shares != null:
		return
	for lamp: Furnishing.Placed in _cones.keys():
		if not lamp in furnishing.placed:
			_cones.erase(lamp)
	for lamp in furnishing.with_role(&"heat"):
		if _cones.has(lamp):
			continue
		var cone := MeshInstance3D.new()
		var shape := CylinderMesh.new()
		shape.top_radius = 0.34
		shape.bottom_radius = 0.86
		shape.height = 1.55
		shape.cap_top = false
		shape.cap_bottom = false
		shape.radial_segments = 40
		shape.rings = 1
		cone.mesh = shape
		cone.material_override = _light
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cone.position.y = 0.88
		lamp.node.add_child(cone)
		_cones[lamp] = cone


func _show_dirt() -> void:
	super()
	(pet.model.get_node(animal.coat_path) as SnakeLook).show_dust(1.0 - smoothstep(10.0, 60.0, needs.value(&"cleanliness")))


func to_save() -> Dictionary:
	var out := super()
	out["heat"] = snappedf(heat, 0.1)
	return out


func from_save(saved: Dictionary) -> void:
	super(saved)
	var stored: Variant = saved.get("heat")
	if stored is float or stored is int:
		heat = clampf(float(stored), COOLEST, HOTTEST)
	_choose_drift()
	_show_heat()
