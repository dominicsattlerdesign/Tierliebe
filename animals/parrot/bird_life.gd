class_name BirdLife
extends IdleLife
## IdleLife fuer Voegel: Neben Laufen, Stehen, Sitzen und Schlafen gibt es das Fliegen.
##
## Laufen und Fliegen teilen sich den ersten Platz der Reihe, beide fuehren ueber den Stand. In der Luft gehoert der
## Vogel allein dem, der ihn fliegt (take_off, touch_down); was andere ihm dann auftragen, tut er nach der Landung.

signal landed

const FLY: StringName = &"fly"
const WALK: StringName = &"walk"
const WAYS := {FLY: [&"fly", &"land", &"take_off"], WALK: [&"walk", &"walk_stop", &"walk_start"]}

## Gerade in der Luft, vom Absprung bis zur Landung.
var airborne := false

var _wish: Callable
var _landing := false


func _ready() -> void:
	super()
	posture_reached.connect(_on_posture_reached)


## Hebt ab; geht erst, wenn der Vogel steht. Gibt false zurueck, solange er noch etwas anderes tut.
func take_off() -> bool:
	if airborne:
		return true
	if posture != act_posture or _next >= 0 or _acting:
		super.go_to(act_posture)
		return false
	_choose(FLY)
	airborne = true
	_landing = false
	super.go_to(FLY)
	return true


## Landet auf der Stelle; landed meldet, wenn er sicher steht.
func touch_down() -> void:
	if airborne and not _landing:
		_landing = true
		super.go_to(act_posture)


func is_flying() -> bool:
	return airborne and posture == FLY and _next < 0


func go_to(new_posture: StringName) -> void:
	if airborne:
		if new_posture != FLY:
			_wish = go_to.bind(new_posture)
		return
	if new_posture == WALK:
		if postures[0] != WALK and (_current == 0 or _next == 0):
			_wish = go_to.bind(WALK)
			return
		_choose(WALK)
	super(new_posture)


func act(animation: StringName) -> void:
	if airborne:
		_wish = act.bind(animation)
	else:
		super(animation)


func turn(degrees: float) -> void:
	if not airborne:
		super(degrees)


func _consume(clips: Array[StringName], times: int) -> void:
	if airborne:
		_wish = _consume.bind(clips, times)
	else:
		super(clips, times)


func _choose(way: StringName) -> void:
	postures[0] = way
	loops[0] = WAYS[way][0]
	transitions_down[0] = WAYS[way][1]
	transitions_up[0] = WAYS[way][2]


func _on_posture_reached(reached: StringName) -> void:
	if airborne and _landing and reached == act_posture:
		airborne = false
		_landing = false
		landed.emit()
		if _wish.is_valid():
			var wish := _wish
			_wish = Callable()
			wish.call()
