class_name RoomSounds
extends Node
## Alle Toene des Spiels. Hoert auf die Signale der anderen Teile; ohne diesen Knoten laeuft alles stumm weiter.

signal mode_changed(mode: Mode)

enum Mode { ALL, NO_MUSIC, SILENT }

const FOLDER := "res://game/audio/%s.wav"
const HAPPY := ["voice_happy_1", "voice_happy_2", "voice_happy_3"]
const VOICES := 8
const FADE_SECONDS := 3.0

@export var pet: Pet
@export var brain: PetBrain
@export var care: Care
@export var toys: ToyBox
@export var feeding: FeedingPlace
@export var shop: Shop
@export var bond: Bond
@export var rewards: Rewards
@export var decorator: Decorator
@export var music_db := -17.0

var mode := Mode.ALL:
	set(value):
		mode = value
		_apply_mode()
		mode_changed.emit(mode)

## Spielmusik und Schlafmusik, weich ueberblendet: 0 = wach, 1 = schlaeft.
var _music := AudioStreamPlayer.new()
var _sleep_music := AudioStreamPlayer.new()
var _drowsy := 0.0
var _players: Array[AudioStreamPlayer] = []
## Toene, die sich nicht ueberschlagen sollen: Name -> frueheste naechste Zeit.
var _quiet_until: Dictionary[String, float] = {}
var _clock := 0.0


func _ready() -> void:
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
	_add_music(_music, "music")
	_add_music(_sleep_music, "music_sleep")
	_connect_all.call_deferred()
	_apply_mode()


func _add_music(player: AudioStreamPlayer, file: String) -> void:
	var stream := load(FOLDER % file) as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	player.stream = stream
	add_child(player)


func _connect_all() -> void:
	care.stroked.connect(_on_stroked)
	care.sparkled.connect(func(kind: StringName, _at: Vector3, _count: int) -> void:
		if kind != &"foam":
			play("sparkle", 0.25))
	care.poured.connect(func(what: StringName) -> void: play("pour_" + what))
	toys.bounced.connect(func(strength: float) -> void: play("bounce", 0.06, linear_to_db(clampf(strength / 3.0, 0.08, 1.0))))
	shop.bought.connect(func(_item: ItemData) -> void: play("buy"))
	bond.level_up.connect(func(_level: int) -> void: play("level"))
	rewards.earned.connect(func(_coins: int) -> void: play("coin", 0.4))
	decorator.said.connect(func(_text: String) -> void: play("no"))
	decorator.selected_changed.connect(func(piece: Furnishing.Placed) -> void:
		if piece != null:
			play("tap"))
	decorator.furnishing.changed.connect(func() -> void:
		if decorator.active:
			play("place", 0.1))
	brain.find(^"Beg").asking.connect(func(_need: StringName) -> void: play("voice_sad"))
	pet.life.player.animation_started.connect(_on_animation)
	(pet.life.get_node(^"Gesture") as AnimationPlayer).animation_started.connect(func(clip: StringName) -> void:
		if clip == &"yawn":
			play("voice_yawn"))
	# Jeder Knopf klickt, auch die spaeter erzeugten
	get_tree().node_added.connect(_watch_button)
	for button in get_tree().root.find_children("*", "Button", true, false):
		_watch_button(button)


func _watch_button(node: Node) -> void:
	if node is Button and not node.pressed.is_connected(_click):
		node.pressed.connect(_click)


func _click() -> void:
	play("tap", 0.05)


## pause = so lange (Sekunden) kommt derselbe Ton nicht noch einmal.
func play(sound: String, pause := 0.0, volume_db := 0.0) -> void:
	if mode == Mode.SILENT or _clock < _quiet_until.get(sound, 0.0):
		return
	_quiet_until[sound] = _clock + pause
	for player in _players:
		if not player.playing:
			player.stream = load(FOLDER % sound)
			player.volume_db = volume_db
			player.pitch_scale = randf_range(0.95, 1.06)
			player.play()
			return


func _on_animation(clip: StringName) -> void:
	match clip:
		&"eat_bite":
			play("munch")
		&"drink_lap":
			play("lap")
		&"joy", &"play":
			play(HAPPY.pick_random(), 1.0)


func _on_stroked(tool: ItemData) -> void:
	if tool == null:
		play("pet", 0.35)
	elif tool.is_consumable():
		play("foam", 0.4)
	else:
		play("brush", 0.28)
	if tool == null and randf() < 0.004:
		play(HAPPY.pick_random(), 3.0)


func _process(delta: float) -> void:
	_clock += delta
	var asleep := pet.life != null and pet.life.posture == &"sleep"
	if asleep:
		play("breath", 4.0)
	_drowsy = move_toward(_drowsy, 1.0 if asleep else 0.0, delta / FADE_SECONDS)
	_mix_music()


func _mix_music() -> void:
	for entry: Array in [[_music, cos(_drowsy * PI / 2)], [_sleep_music, sin(_drowsy * PI / 2)]]:
		var player: AudioStreamPlayer = entry[0]
		var audible: bool = mode == Mode.ALL and entry[1] > 0.001
		player.volume_db = music_db + linear_to_db(maxf(entry[1], 0.001))
		if player.playing != audible:
			player.playing = audible


func _apply_mode() -> void:
	if _sleep_music.is_inside_tree():
		_mix_music()
	if mode == Mode.SILENT:
		for player in _players:
			player.stop()


func next_mode() -> void:
	mode = ((mode + 1) % Mode.size()) as Mode


func to_save() -> Dictionary:
	return {"mode": mode}


func from_save(saved: Dictionary) -> void:
	mode = clampi(int(saved.get("mode", 0)), 0, Mode.size() - 1) as Mode
