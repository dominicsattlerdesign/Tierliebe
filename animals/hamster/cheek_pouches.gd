class_name CheekPouches
extends Node
## Hamsterbacken: Bei jedem Bissen werden sie dicker, danach leeren sie sich langsam wieder.
##
## Reine Darstellung ueber den Formschluessel cheeks_full; hoert nur auf IdleLife.

@export var life: IdleLife
@export var body: MeshInstance3D
@export var shape: StringName = &"cheeks_full"
@export_range(0.0, 1.0, 0.05) var per_bite := 0.34
## So lange bleiben sie voll und so lange dauert das Leeren (Sekunden).
@export var keep_seconds := 8.0
@export var empty_seconds := 12.0

var _index := -1
var _full := 0.0
var _shown := 0.0
var _keep := 0.0


func _ready() -> void:
	_index = body.find_blend_shape_by_name(shape)
	life.bite_taken.connect(func(_left: int) -> void:
		_full = minf(_full + per_bite, 1.0)
		_keep = keep_seconds)


func _process(delta: float) -> void:
	_keep -= delta
	if _keep <= 0.0:
		_full = move_toward(_full, 0.0, delta / empty_seconds)
	if _index >= 0 and _shown != _full:
		_shown = move_toward(_shown, _full, delta * 0.8)
		body.set_blend_shape_value(_index, _shown)
