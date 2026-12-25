class_name IdleLife
extends Node
## Laesst ein Tier lebendig wirken: Haltungen mit Schleife und Uebergaengen, dazu zufaelliges
## Blinzeln und Zucken.
##
## Reine Darstellung ohne Spiellogik: Wann das Tier sitzt oder schlaeft, entscheidet jemand
## anderes ueber go_to(). Die Haltungen bilden eine Reihe (stehen, sitzen, schlafen); der Weg
## fuehrt immer ueber die Nachbarn. Blinzeln und Zucken laufen auf eigenen AnimationPlayern und
## duerfen nur Knochen bewegen, die die Haltungen nicht nutzen.

## Eine Haltung ist erreicht und ihre Schleife laeuft.
signal posture_reached(posture: StringName)

## AnimationPlayer aus dem GLB.
@export var player: AnimationPlayer
## Haltungen der Reihe nach, von wach zu schlafend.
@export var postures: Array[StringName] = [&"stand", &"sit", &"sleep"]
## Schleife je Haltung.
@export var loops: Array[StringName] = [&"idle", &"sit", &"sleep"]
## Uebergang von jeder Haltung zur naechsten; einer weniger als Haltungen.
@export var transitions_down: Array[StringName] = [&"sit_down", &"lie_down"]
## Derselbe Weg zurueck.
@export var transitions_up: Array[StringName] = [&"stand_up", &"wake_up"]
## In diesen Haltungen sind die Augen zu, es wird also nicht geblinzelt.
@export var eyes_closed_in: Array[StringName] = [&"sleep"]
@export var blink: StringName = &"blink"
@export var twitches: Array[StringName] = []
## Kuerzeste und laengste Pause in Sekunden.
@export var blink_pause := Vector2(1.8, 5.5)
@export var twitch_pause := Vector2(4.0, 11.0)
@export_range(0.0, 1.0, 0.05) var double_blink_chance := 0.2
## Weicher Wechsel zwischen Schleife und Uebergang in Sekunden.
@export_range(0.0, 1.0, 0.05) var blend_time := 0.25
## Schaltet alles ab, etwa wenn spaeter eine andere Animation das Tier steuert.
@export var active := true:
	set(value):
		active = value
		if is_node_ready():
			_apply_active()

## Aktuelle Haltung; waehrend eines Uebergangs noch die alte.
var posture: StringName:
	get:
		return postures[_current]

var _current := 0
var _target := 0
## Haltung, zu der gerade gewechselt wird; -1 = kein Uebergang.
var _next := -1
var _blink_player: AnimationPlayer
var _twitch_player: AnimationPlayer
var _blink_in := 1.0
var _twitch_in := 3.0


func _ready() -> void:
	_blink_player = _make_overlay("Blink")
	_twitch_player = _make_overlay("Twitch")
	player.animation_finished.connect(_on_animation_finished)
	_apply_active()


## Wechselt in eine Haltung. Ein laufender Uebergang wird erst beendet.
func go_to(new_posture: StringName) -> void:
	var index := postures.find(new_posture)
	if index < 0:
		push_warning("IdleLife: Haltung '%s' gibt es nicht." % new_posture)
		return
	_target = index
	if is_node_ready() and active and _next < 0:
		_step()


func _process(delta: float) -> void:
	_blink_in -= delta
	if _blink_in <= 0.0:
		if _eyes_free():
			_play(_blink_player, blink)
		var again := randf() < double_blink_chance
		_blink_in = 0.45 if again else randf_range(blink_pause.x, blink_pause.y)
	_twitch_in -= delta
	if _twitch_in <= 0.0 and not twitches.is_empty():
		_play(_twitch_player, twitches.pick_random())
		_twitch_in = randf_range(twitch_pause.x, twitch_pause.y)


## Einen Schritt Richtung Ziel gehen oder die Schleife der aktuellen Haltung spielen.
func _step() -> void:
	if _current == _target:
		_next = -1
		if player.current_animation != loops[_current]:
			_play(player, loops[_current], blend_time)
			posture_reached.emit(posture)
	elif _target > _current:
		_next = _current + 1
		_play(player, transitions_down[_current], blend_time)
	else:
		_next = _current - 1
		_play(player, transitions_up[_next], blend_time)


func _on_animation_finished(_animation: StringName) -> void:
	if active and _next >= 0:
		_current = _next
		_next = -1
		_step()


func _eyes_free() -> bool:
	if posture in eyes_closed_in:
		return false
	return _next < 0 or not postures[_next] in eyes_closed_in


func _apply_active() -> void:
	set_process(active)
	if not active:
		# Angefangenes Blinzeln oder Zucken laeuft zu Ende, damit kein Auge halb offen bleibt
		player.pause()
	elif _next >= 0:
		player.play()
	else:
		_step()
		if not player.is_playing():
			player.play()


func _play(target: AnimationPlayer, animation: StringName, blend := -1.0) -> void:
	if target.has_animation(animation):
		target.play(animation, blend)
	else:
		push_warning("IdleLife: Animation '%s' fehlt." % animation)


func _make_overlay(overlay_name: String) -> AnimationPlayer:
	var overlay := AnimationPlayer.new()
	overlay.name = overlay_name
	add_child(overlay)
	overlay.root_node = overlay.get_path_to(player.get_node(player.root_node))
	for library in player.get_animation_library_list():
		overlay.add_animation_library(library, player.get_animation_library(library))
	return overlay
