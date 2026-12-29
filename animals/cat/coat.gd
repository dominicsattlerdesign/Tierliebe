class_name Coat
extends PetLook
## Kleidet das Tier in ein Fell und eine Augenfarbe ein (LookData). Ohne Aufruf bleibt es, wie das Modell ist.

@export var body: DyedFur
@export var lids: DyedFur
@export var eyes: Array[MeshInstance3D] = []


func wear(looks: Dictionary[StringName, LookData]) -> void:
	var fur: LookData = looks.get(&"coat")
	var eye: LookData = looks.get(&"eyes")
	if fur != null:
		body.dye(fur.texture(), Color.TRANSPARENT, fur.is_dark)
		lids.dye(null, fur.lid, fur.is_dark)
	if eye != null:
		for ball in eyes:
			_paint(ball, eye.texture())


func _paint(part: MeshInstance3D, texture: Texture2D) -> void:
	var material: BaseMaterial3D = null
	if texture != null:
		material = part.mesh.surface_get_material(0).duplicate() as BaseMaterial3D
		material.albedo_texture = texture
	part.set_surface_override_material(0, material)
