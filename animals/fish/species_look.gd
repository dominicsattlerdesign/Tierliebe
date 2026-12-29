class_name SpeciesLook
extends FishLook
## Wie FishLook, dazu die Farbe, in der das Licht durch die Flossen scheint, und leuchtende Streifen.

@export var fin_glow := Color(1.0, 0.52, 0.2)
## So hell leuchtet, was im Modell leuchtet (Neonfisch).
@export var shine := 0.0


func _ready() -> void:
	super()
	_fin.set_shader_parameter(&"glow", fin_glow)
	for i in body.mesh.get_surface_count():
		var scales := body.get_surface_override_material(i) as StandardMaterial3D
		if scales != null and scales.emission_enabled:
			scales.emission = Color.BLACK
			scales.emission_energy_multiplier = shine
