class_name GazeLayer
extends SkeletonModifier3D
## Dreht den Kopf zu einem anderen Tier. Kommt von aussen auf jedes Skelett und benutzt die Knochen, mit denen auch
## die Stimmungen den Kopf wenden (MoodLayer.look_bones); die Tierszenen bleiben unveraendert.

const TO_SIDE := deg_to_rad(58.0)
const UP_DOWN := deg_to_rad(30.0)
## Weiter hinten schaut es nicht mehr hin.
const TOO_FAR_BACK := deg_to_rad(135.0)

var pet: Pet
## 0 = schaut, wohin es will, 1 = ganz beim anderen.
var amount := 0.0

var _watched: Pet
## Oder ein Ding: liefert, wo es gerade ist (in der Welt).
var _thing: Callable
var _seconds := INF
var _yaw := 0.0
var _pitch := 0.0


## Schaut dieses Tier an, bis rest() kommt oder die Zeit um ist.
func watch(other: Pet, seconds := INF) -> void:
	_watched = other
	_thing = Callable()
	_seconds = seconds


## Schaut einem Ding nach; where() liefert seinen Ort in der Welt.
func watch_thing(where: Callable) -> void:
	_watched = null
	_thing = where
	_seconds = INF


func rest() -> void:
	_seconds = 0.0


func is_watching() -> bool:
	return (is_instance_valid(_watched) or _thing.is_valid()) and _seconds > 0.0


## Die Zeit laeuft auch, wenn das Tier nicht im Bild ist und der Blick ruht (Pet.is_in_view).
func _process(delta: float) -> void:
	_seconds -= delta


func _process_modification_with_delta(delta: float) -> void:
	var life := pet.life
	var head_free := life.posture in [&"stand", &"sit", &"walk"] and not life.is_eating() and not life.is_drinking()
	var wanted := 0.0
	var skeleton := get_skeleton()
	if is_watching() and head_free:
		var there: Vector3 = skeleton.global_transform.affine_inverse() * (_thing.call() if _thing.is_valid() else _head_of(_watched))
		var way := there - skeleton.get_bone_global_pose(skeleton.find_bone(&"head")).origin
		var yaw := atan2(way.x, way.z)
		if absf(yaw) < TOO_FAR_BACK:
			wanted = 1.0
			var limit := 0.55 if pet.animal.swims else 1.0
			var t := 1.0 - exp(-5.0 * delta)
			_yaw = lerpf(_yaw, clampf(yaw, -TO_SIDE * limit, TO_SIDE * limit), t)
			_pitch = lerpf(_pitch, clampf(atan2(way.y, Vector2(way.x, way.z).length()), -UP_DOWN * limit, UP_DOWN * limit), t)
	# Bei Auftritten fuehrt der Clip; ein Rest vom Blick bleibt
	if life.is_acting():
		wanted *= 0.45
	amount = move_toward(amount, wanted, delta / 0.6)
	if amount <= 0.0:
		return
	var turn := smoothstep(0.0, 1.0, amount)
	for bone_name in pet.moods.look_bones:
		var bone := skeleton.find_bone(bone_name)
		var share: float = pet.moods.look_bones[bone_name] * turn
		var parent := skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone)).basis.get_rotation_quaternion()
		var look := Quaternion(Vector3.UP, _yaw * share) * Quaternion(Vector3.RIGHT, -_pitch * share)
		skeleton.set_bone_pose_rotation(bone, parent.inverse() * look * parent * skeleton.get_bone_pose_rotation(bone))


static func _head_of(other: Pet) -> Vector3:
	return other.skeleton.global_transform * other.skeleton.get_bone_global_pose(other.skeleton.find_bone(&"head")).origin
