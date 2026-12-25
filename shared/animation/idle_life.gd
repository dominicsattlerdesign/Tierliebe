class_name IdleLife
extends Node
## Laesst ein Tier in Ruhe lebendig wirken: Ruheschleife, dazu zufaelliges Blinzeln und Zucken.
##
## Reine Darstellung ohne Spiellogik. Blinzeln und Zucken laufen auf eigenen
## AnimationPlayern und duerfen deshalb nur Knochen bewegen, die die Schleife nicht nutzt.

## AnimationPlayer aus dem GLB.
@export var player: AnimationPlayer
@export var idle: StringName = &"idle"
@export var blink: StringName = &"blink"
@export var twitches: Array[StringName] = []
## Kuerzeste und laengste Pause in Sekunden.
@export var blink_pause := Vector2(1.8, 5.5)
@export var twitch_pause := Vector2(4.0, 11.0)
@export_range(0.0, 1.0, 0.05) var double_blink_chance := 0.2
## Schaltet alles ab, etwa wenn spaeter eine andere Animation das Tier steuert.
@export var active := true:
	set(value):
		active = value
		if is_node_ready():
			_apply_active()

var _blink_player: AnimationPlayer
var _twitch_player: AnimationPlayer
var _blink_in := 1.0
var _twitch_in := 3.0


func _ready() -> void:
	_blink_player = _make_overlay("Blink")
	_twitch_player = _make_overlay("Twitch")
	_apply_active()


func _process(delta: float) -> void:
	_blink_in -= delta
	if _blink_in <= 0.0:
		_play(_blink_player, blink)
		var again := randf() < double_blink_chance
		_blink_in = 0.45 if again else randf_range(blink_pause.x, blink_pause.y)
	_twitch_in -= delta
	if _twitch_in <= 0.0 and not twitches.is_empty():
		_play(_twitch_player, twitches.pick_random())
		_twitch_in = randf_range(twitch_pause.x, twitch_pause.y)


func _apply_active() -> void:
	set_process(active)
	if active:
		_play(player, idle)
	else:
		# Angefangenes Blinzeln oder Zucken laeuft zu Ende, damit kein Auge halb offen bleibt
		player.pause()


func _play(target: AnimationPlayer, animation: StringName) -> void:
	if target.has_animation(animation):
		target.play(animation)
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
