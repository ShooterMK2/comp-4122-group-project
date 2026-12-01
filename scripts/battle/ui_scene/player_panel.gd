class_name PlayerPanel
extends PanelContainer
# Player HUD at the top-left of the player zone: portrait, HP bar, charge bar, status icons.
# The portrait is the ultimate button; its frame glows while the ultimate can be cast.
# Charge is a blue bar directly under HP. The percent sits on the bar. A gold tick marks
# the ready point (100 of 150), which is about 67%.

signal ultimate_pressed
signal clicked

const GLOW_PULSE_TIME := 0.8            # TUNABLE: seconds per half-pulse of the glow
const HP_TWEEN_TIME := 0.25
const CHARGE_TWEEN_TIME := 0.28
const CHIP_SCENE := preload("res://scenes/battle/ui/status_chip.tscn")
const CHIP_SIZE := Vector2(22, 22)
const READY_CHARGE := 100.0             # must match BattleSession.ULTIMATE_MIN_CHARGE

var _glow_tween: Tween
var _hp_tween: Tween
var _charge_tween: Tween
var _charge_shown := -1.0
var _can_ultimate := false
var _percent: Label
var _tick: ColorRect
var _status_row: HFlowContainer
var _status_sig := "!"

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ignore_mouse(self)
	%PortraitAnchor.mouse_filter = Control.MOUSE_FILTER_STOP
	%PortraitAnchor.gui_input.connect(_on_portrait_input)
	%HpBar.min_value = 0.0
	%HpBar.max_value = 100.0             # percent
	%ChargeBar.max_value = BattleConfig.CHARGE_GAUGE_MAX
	%ChargeBar.custom_minimum_size = Vector2(0, 16)
	%ChargeLabel.visible = false
	%StatusLabel.visible = false
	_style_charge_bar()
	_build_status_row()
	%UltGlow.visible = false

func setup(art_name: String, color: Color) -> void:
	var base := art_name.get_basename()
	var tex: Texture2D = AssetLookup.character(base + "_icon")     # optional dedicated icon
	if tex == null:
		tex = AssetLookup.character(base)
	%PortraitTexture.texture = tex
	%PortraitTexture.visible = tex != null
	%PortraitPlaceholder.visible = tex == null
	%PortraitPlaceholder.color = color

func refresh(c: CombatantState, charge: float, can_ultimate: bool, _ultimate_label: String) -> void:
	var dead := c.is_dead()
	var pct := 100.0 * float(c.hp) / float(maxi(c.max_hp, 1))
	%HpLabel.text = "%d/%d" % [c.hp, c.max_hp]
	if _hp_tween != null:
		_hp_tween.kill()
	_hp_tween = create_tween()
	_hp_tween.tween_property(%HpBar, "value", pct, HP_TWEEN_TIME)
	_present_charge(charge)
	_can_ultimate = can_ultimate and not dead
	_set_glow(_can_ultimate)
	_sync_statuses(c)
	modulate = Color(0.45, 0.45, 0.45) if dead else Color.WHITE

func _present_charge(charge: float) -> void:
	var previous := _charge_shown
	if previous < 0.0:
		_charge_shown = charge
		_apply_charge_visual(charge)
		return
	if is_equal_approx(previous, charge):
		return
	_charge_shown = charge
	if _charge_tween != null:
		_charge_tween.kill()
	var bar := %ChargeBar as ProgressBar
	var from: float = bar.value
	bar.modulate = Color(1.35, 1.45, 1.7) if charge > previous else Color.WHITE
	_charge_tween = create_tween()
	_charge_tween.tween_method(_apply_charge_visual, from, charge, CHARGE_TWEEN_TIME) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_charge_tween.parallel().tween_property(bar, "modulate", Color.WHITE, CHARGE_TWEEN_TIME)
	if charge > previous:
		_popup_charge_gain(charge - previous)


func _apply_charge_visual(value: float) -> void:
	%ChargeBar.value = value
	if _percent == null or BattleConfig.CHARGE_GAUGE_MAX <= 0.0:
		return
	var charge_pct := clampi(roundi(100.0 * value / BattleConfig.CHARGE_GAUGE_MAX), 0, 100)
	_percent.text = "%d%%" % charge_pct


func _popup_charge_gain(amount: float) -> void:
	var popup := Label.new()
	popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup.text = "+%d" % roundi(amount)
	popup.z_index = 6
	popup.add_theme_font_size_override("font_size", 14)
	popup.add_theme_color_override("font_color", Color(0.72, 0.9, 1.0))
	popup.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	popup.add_theme_constant_override("outline_size", 4)
	%ChargeBar.add_child(popup)
	popup.position = Vector2(%ChargeBar.size.x * 0.55, -4.0)
	var rise := create_tween()
	rise.tween_property(popup, "position:y", -20.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	rise.parallel().tween_property(popup, "modulate:a", 0.0, 0.45)
	rise.finished.connect(popup.queue_free)


func _style_charge_bar() -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.62, 0.70, 0.82)
	bg.border_color = Color(0.12, 0.16, 0.24)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(2)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.18, 0.45, 0.95)
	fill.set_corner_radius_all(2)
	%ChargeBar.add_theme_stylebox_override("background", bg)
	%ChargeBar.add_theme_stylebox_override("fill", fill)
	_percent = Label.new()
	_percent.name = "ChargePercent"
	_percent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_percent.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_percent.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_percent.add_theme_font_size_override("font_size", 11)
	_percent.add_theme_color_override("font_color", Color.WHITE)
	_percent.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_percent.add_theme_constant_override("outline_size", 3)
	_percent.text = "0%"
	%ChargeBar.add_child(_percent)
	_tick = ColorRect.new()
	_tick.name = "ReadyTick"
	_tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tick.color = Color(1.0, 0.92, 0.45, 0.95)
	%ChargeBar.add_child(_tick)
	if not %ChargeBar.resized.is_connected(_place_ready_tick):
		%ChargeBar.resized.connect(_place_ready_tick)
	_place_ready_tick()


func _place_ready_tick() -> void:
	if _tick == null:
		return
	var bar := %ChargeBar as ProgressBar
	var width: float = bar.size.x
	var ratio := 0.0
	if BattleConfig.CHARGE_GAUGE_MAX > 0.0:
		ratio = clampf(READY_CHARGE / BattleConfig.CHARGE_GAUGE_MAX, 0.0, 1.0)
	_tick.position = Vector2(width * ratio - 1.0, 1.0)
	_tick.size = Vector2(2, maxf(bar.size.y - 2.0, 1.0))


func _build_status_row() -> void:
	var scroll := get_node_or_null("%StatusScroll") as Control
	if scroll == null:
		scroll = %StatusLabel.get_parent() as Control
	scroll.visible = false
	_status_row = HFlowContainer.new()
	_status_row.name = "StatusRow"
	_status_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_row.add_theme_constant_override("h_separation", 2)
	_status_row.add_theme_constant_override("v_separation", 2)
	scroll.get_parent().add_child(_status_row)


func _sync_statuses(c: CombatantState) -> void:
	if _status_row == null:
		return
	var entries := StatusDisplay.entries(c)
	var parts: Array[String] = []
	for e in entries:
		parts.append("%s:%d" % [e["key"], e["count"]])
	var sig := ",".join(parts)
	if sig == _status_sig:
		return
	_status_sig = sig
	for child in _status_row.get_children():
		_status_row.remove_child(child)
		child.queue_free()
	for e in entries:
		var chip := CHIP_SCENE.instantiate() as Control
		chip.custom_minimum_size = CHIP_SIZE
		chip.custom_maximum_size = CHIP_SIZE
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_status_row.add_child(chip)
		chip.call("show_entry", e)
	_status_row.visible = not entries.is_empty()


func _on_portrait_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if _can_ultimate:
		ultimate_pressed.emit()
	else:
		clicked.emit()

func _ignore_mouse(n: Node) -> void:
	for c in n.get_children():
		if c is Control:
			(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ignore_mouse(c)

# Pulsing golden frame around the portrait while the ultimate can be cast.
func _set_glow(on: bool) -> void:
	%PortraitAnchor.mouse_default_cursor_shape = \
		Control.CURSOR_POINTING_HAND if on else Control.CURSOR_ARROW
	if %UltGlow.visible == on:
		return
	%UltGlow.visible = on
	if _glow_tween != null:
		_glow_tween.kill()
	%UltGlow.modulate.a = 1.0
	if on:
		_glow_tween = create_tween().set_loops()
		_glow_tween.tween_property(%UltGlow, "modulate:a", 0.45, GLOW_PULSE_TIME).set_trans(Tween.TRANS_SINE)
		_glow_tween.tween_property(%UltGlow, "modulate:a", 1.0, GLOW_PULSE_TIME).set_trans(Tween.TRANS_SINE)
