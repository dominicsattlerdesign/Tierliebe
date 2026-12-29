class_name PerchGrip
extends SkeletonModifier3D
## Sitzt der Vogel auf einer Stange, legen sich die Zehen darum und der Schwanz haengt nach unten.

const TOES := {"toes_front_L": 34.0, "toes_front_R": 34.0, "toes_front_tip_L": 48.0, "toes_front_tip_R": 48.0,
	"toes_back_L": -34.0, "toes_back_R": -34.0, "toes_back_tip_L": -44.0, "toes_back_tip_R": -44.0}
const TAIL := {"tail_01": -34.0, "tail_02": -10.0}

var flyer: PetFlyer
var amount := 0.0


func _process_modification_with_delta(delta: float) -> void:
	amount = move_toward(amount, 1.0 if flyer.seat != null and not flyer.seat.piece.data.perches_flat else 0.0, delta / 0.25)
	if amount <= 0.0:
		return
	var t := smoothstep(0.0, 1.0, amount)
	for bone: String in TOES:
		_bend(bone, TOES[bone] * t)
	for bone: String in TAIL:
		_bend(bone, TAIL[bone] * t)


## Dreht um die Querachse des Vogels; positiv = nach vorn unten.
func _bend(bone_name: String, degrees: float) -> void:
	var skeleton := get_skeleton()
	var bone := skeleton.find_bone(bone_name)
	var parent := skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone)).basis.get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(bone, parent.inverse() * Quaternion(Vector3.RIGHT, deg_to_rad(degrees)) * parent * skeleton.get_bone_pose_rotation(bone))
