class_name Hud
extends CanvasLayer
## Die Oberflaeche ueber dem Raum: Beduerfnisse, Muenzen, Pflegeknoepfe, Shop, Inventar und Einrichten.
## Entscheidet nichts selbst, sondern ruft Care, RoomHand und Decorator auf.

@export var state: GameState
@export var care: Care
@export var hand: RoomHand
@export var decorator: Decorator
@export var rig: FollowCamera
@export var rewards: Rewards
@export var sounds: RoomSounds

## Kleine Bildrate unten links, nur zum Testen auf dem Handy.
var show_frame_rate := false

var tray := ItemTray.new()
var panel := ItemPanel.new()

var _root := MarginContainer.new()
var _badges: Dictionary[StringName, NeedBadge] = {}
var _coins: Label
var _hearts: Label
var _bond_bar: ProgressBar
var _hint: Label
var _hint_box: PanelContainer
var _hint_tween: Tween
var _care_bar: HBoxContainer
var _decor_bar: HBoxContainer
var _side: VBoxContainer
var _buttons: Dictionary[StringName, Button] = {}


func _ready() -> void:
	var base := Control.new()
	base.theme = UiLook.theme()
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(base)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base.add_child(_root)
	_fit_screen()
	get_viewport().size_changed.connect(_fit_screen)
	_build_needs()
	_build_side()
	_build_bottom()
	_build_hint()

	panel.inventory = state.inventory
	panel.shop = state.shop
	panel.furnishing = decorator.furnishing
	base.add_child(panel)
	panel.said.connect(say)
	panel.use_wanted.connect(_use_from_inventory)
	panel.get_parent().move_child(_hint_box.get_parent(), -1)

	state.needs.changed.connect(func(need: StringName, value: float) -> void: _badges[need].show_value(value))
	state.inventory.coins_changed.connect(func(coins: int) -> void: _coins.text = str(coins))
	state.inventory.changed.connect(tray.refresh)
	state.bond.grew.connect(_show_bond.unbind(1))
	state.bond.level_up.connect(func(level: int) -> void: say("Eure Freundschaft wächst: Herz-Stufe %d!" % level, 5.0))
	rewards.earned.connect(func(_amount: int) -> void: UiLook.pop(_coins.get_parent().get_parent()))
	care.said.connect(say)
	decorator.said.connect(say)
	decorator.selected_changed.connect(_show_selected)
	hand.food_bowl_tapped.connect(func() -> void: _open_tray(&"feed"))
	hand.tool_changed.connect(_show_tool)
	_build_frame_rate.call_deferred()


## Nach dem Laden: Werte ohne Animation uebernehmen.
func show_state() -> void:
	for need in _badges:
		_badges[need].show_value(state.needs.value(need), true)
		_badges[need].queue_redraw()
	_coins.text = str(state.inventory.coins)
	_show_bond()


func say(text: String, seconds := 3.0) -> void:
	_hint.text = text
	_hint_box.visible = true
	_hint_box.modulate.a = 1.0
	if _hint_tween != null:
		_hint_tween.kill()
	_hint_tween = create_tween()
	_hint_tween.tween_interval(seconds)
	_hint_tween.tween_property(_hint_box, "modulate:a", 0.0, 0.5)
	_hint_tween.tween_callback(_hint_box.hide)


## Platz fuer Kamera-Loch und runde Ecken lassen.
func _fit_screen() -> void:
	var edge := 18.0
	var margins := [edge, edge, edge, edge]
	if OS.has_feature("mobile"):
		var window := Vector2(DisplayServer.window_get_size())
		var safe := Rect2(DisplayServer.get_display_safe_area())
		var to_ui := get_viewport().get_visible_rect().size.x / maxf(window.x, 1.0)
		margins = [maxf(safe.position.x * to_ui, edge), maxf(safe.position.y * to_ui, edge),
				maxf((window.x - safe.end.x) * to_ui, edge), maxf((window.y - safe.end.y) * to_ui, edge)]
	for i in 4:
		_root.add_theme_constant_override(["margin_left", "margin_top", "margin_right", "margin_bottom"][i], int(margins[i]))


func _corner(horizontal: int, vertical: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = horizontal
	box.size_flags_vertical = vertical
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 12)
	_root.add_child(box)
	return box


func _build_needs() -> void:
	var corner := _corner(Control.SIZE_SHRINK_BEGIN, Control.SIZE_SHRINK_BEGIN)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 2)
	corner.add_child(row)
	for need in state.needs.list:
		_badges[need.id] = NeedBadge.new(need)
		row.add_child(_badges[need.id])


func _pill(icon: String, size: float) -> HBoxContainer:
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", UiLook.box(UiLook.CREAM, 30, 8))
	pill.size_flags_horizontal = Control.SIZE_SHRINK_END
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(UiLook.picture(UiLook.icon(icon), size))
	pill.add_child(row)
	return row


func _build_side() -> void:
	_side = _corner(Control.SIZE_SHRINK_END, Control.SIZE_SHRINK_BEGIN)
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_END
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 10)
	_side.add_child(top)
	var bond := _pill("heart", 36)
	_hearts = UiLook.label("1", 24, UiLook.BROWN, true)
	bond.add_child(_hearts)
	_bond_bar = ProgressBar.new()
	_bond_bar.show_percentage = false
	_bond_bar.max_value = 1.0
	_bond_bar.step = 0.001
	_bond_bar.custom_minimum_size = Vector2(76, 14)
	_bond_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bond_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bond_bar.add_theme_stylebox_override("background", UiLook.box(UiLook.SAND, 7, 0, 0))
	_bond_bar.add_theme_stylebox_override("fill", UiLook.box(Color("f0708a"), 7, 0, 0))
	bond.add_child(_bond_bar)
	top.add_child(bond.get_parent())
	var money := _pill("coin", 36)
	_coins = UiLook.label("0", 24, UiLook.BROWN, true)
	_coins.custom_minimum_size.x = 44
	money.add_child(_coins)
	top.add_child(money.get_parent())
	for entry: Array in [["bag", "Shop", func() -> void: _open_panel(true)], ["chest", "Meine Sachen", func() -> void: _open_panel(false)],
			["sofa", "Einrichten", _toggle_decorating]]:
		var button := _round_button(entry[0], entry[1], 84)
		button.size_flags_horizontal = Control.SIZE_SHRINK_END
		button.pressed.connect(entry[2])
		_side.add_child(button)
	var sound := _round_button("note", "", 58)
	sound.size_flags_horizontal = Control.SIZE_SHRINK_END
	sound.pressed.connect(sounds.next_mode)
	_side.add_child(sound)
	var show_mode := func(mode: RoomSounds.Mode) -> void:
		sound.text = ["Ton an", "Nur Töne", "Ton aus"][mode]
		sound.add_theme_color_override("icon_normal_color", Color.WHITE if mode == RoomSounds.Mode.ALL else Color(1, 1, 1, 0.65) if mode == RoomSounds.Mode.NO_MUSIC else Color(0.6, 0.55, 0.5, 0.35))
	sounds.mode_changed.connect(show_mode)
	show_mode.call(sounds.mode)


func _round_button(icon: String, text: String, size: float) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(size + 18, size + 14)
	button.text = text
	button.icon = UiLook.icon(icon)
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	button.add_theme_font_override("font", UiLook.bold())
	button.add_theme_font_size_override("font_size", 15)
	button.add_theme_constant_override("h_separation", 2)
	UiLook.tint(button, UiLook.CREAM, UiLook.BROWN, 28, 8)
	button.pressed.connect(func() -> void: UiLook.pop(button))
	return button


func _build_bottom() -> void:
	var bottom := _corner(Control.SIZE_SHRINK_CENTER, Control.SIZE_SHRINK_END)
	tray.inventory = state.inventory
	tray.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tray.picked.connect(_pick)
	tray.shop_wanted.connect(func(category: ItemData.Category) -> void:
		_close_tray()
		panel.open(true, category))
	bottom.add_child(tray)
	_care_bar = HBoxContainer.new()
	_care_bar.add_theme_constant_override("separation", 10)
	bottom.add_child(_care_bar)
	for entry: Array in [[&"feed", "bowl_dry", "Füttern"], [&"drink", "drop", "Trinken"], [&"pet", "hand", "Streicheln"],
			[&"brush", "brush", "Pflegen"], [&"play", "toy_ball", "Spielen"], [&"sleep", "moon", "Schlafen"]]:
		var button := _round_button(entry[1], entry[2], 92)
		button.pressed.connect(_care_pressed.bind(entry[0]))
		_buttons[entry[0]] = button
		_care_bar.add_child(button)
	_decor_bar = HBoxContainer.new()
	_decor_bar.add_theme_constant_override("separation", 12)
	_decor_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_decor_bar.visible = false
	bottom.add_child(_decor_bar)
	for entry: Array in [[&"turn", "Drehen", decorator.rotate_selected], [&"store", "Wegräumen", _store_selected], [&"done", "Fertig", _toggle_decorating]]:
		var button := Button.new()
		button.text = entry[1]
		button.custom_minimum_size = Vector2(160, 64)
		button.add_theme_font_override("font", UiLook.bold())
		UiLook.tint(button, UiLook.TEAL if entry[0] == &"done" else UiLook.CREAM, Color.WHITE if entry[0] == &"done" else UiLook.BROWN)
		button.pressed.connect(entry[2])
		_buttons[entry[0]] = button
		_decor_bar.add_child(button)


func _build_hint() -> void:
	var holder := CenterContainer.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	holder.offset_top = 132
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.get_parent().add_child(holder)
	_hint_box = PanelContainer.new()
	_hint_box.add_theme_stylebox_override("panel", UiLook.box(UiLook.CREAM, 26, 14, 10))
	_hint_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_box.visible = false
	_hint = UiLook.label("", 24, UiLook.BROWN, true)
	_hint_box.add_child(_hint)
	holder.add_child(_hint_box)


func _build_frame_rate() -> void:
	if not show_frame_rate:
		return
	var rate := UiLook.label("", 15, Color(UiLook.BROWN, 0.7))
	_corner(Control.SIZE_SHRINK_BEGIN, Control.SIZE_SHRINK_END).add_child(rate)
	while is_inside_tree():
		rate.text = "%d Bilder/s" % roundi(Engine.get_frames_per_second())
		await get_tree().create_timer(0.5).timeout


func _care_pressed(what: StringName) -> void:
	match what:
		&"feed", &"brush", &"play":
			_open_tray(what)
		&"drink":
			_close_tray()
			care.give_water()
		&"pet":
			_close_tray()
			rig.set_close(true)
			say("Streichle %s mit dem Finger übers Fell." % care.pet_name)
			if not care.brain.is_doing(^"Enjoy") and not care.is_asleep():
				care.call_to_player()
		&"sleep":
			_close_tray()
			care.send_to_bed()


func _open_tray(what: StringName) -> void:
	var category: ItemData.Category = {&"feed": ItemData.Category.FOOD, &"brush": ItemData.Category.CARE, &"play": ItemData.Category.TOY}[what]
	var was_open := tray.visible and tray.category == category
	_close_tray()
	if not was_open:
		tray.amount_of = func(item: ItemData) -> int: return state.inventory.count(item.id)
		tray.open(category)


func _close_tray() -> void:
	tray.visible = false
	hand.hold(null)


func _pick(item: ItemData) -> void:
	if decorator.active:
		decorator.bring(item as FurnitureData, Vector2(rig.position.x, rig.position.z))
		tray.refresh.call_deferred()
	elif hand.tool == item:
		hand.hold(null)
	else:
		hand.hold(item, true)


func _show_tool(item: ItemData) -> void:
	if item == null:
		return
	match item.category:
		ItemData.Category.FOOD:
			say("Tippe auf den Napf oder zieh das Futter hinein.")
		ItemData.Category.TOY:
			say("Tippe auf den Boden, wo es hinfliegen soll.")
		ItemData.Category.CARE:
			say("Streich damit übers Fell.")


func _open_panel(selling: bool) -> void:
	_hint_box.hide()
	_close_tray()
	if decorator.active:
		_toggle_decorating()
	panel.open(selling)


func _use_from_inventory(item: ItemData) -> void:
	panel.close()
	if item is FurnitureData:
		if not decorator.active:
			_toggle_decorating()
		_pick(item)
	else:
		_open_tray({ItemData.Category.FOOD: &"feed", ItemData.Category.CARE: &"brush", ItemData.Category.TOY: &"play"}[item.category])
		hand.hold(item)


func _toggle_decorating() -> void:
	_close_tray()
	decorator.active = not decorator.active
	_care_bar.visible = not decorator.active
	_decor_bar.visible = decorator.active
	_show_selected(null)
	if decorator.active:
		tray.amount_of = decorator.in_storage
		tray.open(ItemData.Category.FURNITURE)
		rig.set_view(rig.start_yaw_deg, 48.0, 9.5)
		say("Tippe ein Möbel an und zieh es an seinen Platz.")
	else:
		rig.reset_view()
		state.save_soon()


func _store_selected() -> void:
	decorator.store_selected()
	tray.refresh()


func _show_selected(piece: Furnishing.Placed) -> void:
	_buttons[&"turn"].disabled = piece == null
	_buttons[&"store"].disabled = piece == null


func _show_bond() -> void:
	_hearts.text = str(state.bond.level())
	_bond_bar.value = state.bond.progress()
