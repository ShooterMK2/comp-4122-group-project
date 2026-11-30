extends CanvasLayer
# Exploration Player Card: portrait, vitals, icon stats, gear, ultimate;
# Details = base/level/equip/item breakdown + resistances + pending.

signal closed
signal _motion_tick

const FONT_TITLE := 28
const FONT_BODY := 18
const FONT_SMALL := 16
const SLOT_SIZE := Vector2(88, 88)
const AVATAR_SIZE := Vector2(120, 148)
const PICKER_ROW_H := 44
const PICKER_ICON_MAX := 36
const PANEL_SIZE := Vector2(820, 560)
const DETAILS_SCROLL_H := 220.0
const ACCENT := Color(0.96, 0.92, 0.84, 0.85)
const PANEL_BORDER := Color(0.75, 0.65, 0.4, 1)
const PANEL_BG := Color(0.14, 0.12, 0.1, 0.96)
const MUTED := Color(0.85, 0.8, 0.7, 1)
const PENDING_ACCENT := Color(1.0, 0.82, 0.35, 1)
const OPEN_DURATION := 0.25
const CLOSE_DURATION := 0.18
const OPEN_SCALE := 0.94
const DIM_ALPHA := 0.65

const STAT_META := [
	{"key": "ATK", "label": "Attack", "short": "ATK", "icon": "res://assets/icons/stats/stat_atk.png"},
	{"key": "DEF", "label": "Defence", "short": "DEF", "icon": "res://assets/icons/stats/stat_def.png"},
	{"key": "SPD", "label": "Speed", "short": "SPD", "icon": "res://assets/icons/stats/stat_spd.png"},
	{"key": "MAXHP", "label": "Max HP", "short": "MAX HP", "icon": "res://assets/icons/stats/stat_max_hp.png"},
	{"key": "SHIELD", "label": "Shield", "short": "SHIELD", "icon": "res://assets/icons/stats/stat_shield.png"},
]

var _panel: PanelContainer
var _portrait: TextureRect
var _portrait_plate: TextureRect
var _name_label: Label
var _level_label: Label
var _xp_bar: ProgressBar
var _xp_label: Label
var _hp_bar: ProgressBar
var _hp_fill_style: StyleBoxFlat
var _hp_label: Label
var _gold_label: Label
var _pending_chip: Button
var _atk_chip: Label
var _def_chip: Label
var _spd_chip: Label
var _maxhp_chip: Label
var _shield_chip: Label
var _dmg_chip: Label
var _dmg_chip_wrap: Control
## key -> { total, base, equip, item, mult } — base includes level bonuses.
var _stat_rows: Dictionary = {}
var _resist_label: Label
var _ult_btn: Button
var _ult_icon: TextureRect
var _ult_placeholder: Label
var _ult_label: Label
var _ult_desc: Label
var _details_btn: Button
var _details_scroll: ScrollContainer
var _details_box: VBoxContainer
var _pending_label: Label
var _slot_buttons: Dictionary = {}
var _slot_icons: Dictionary = {}
var _slot_silhouettes: Dictionary = {}
var _slot_labels: Dictionary = {}
var _details_open := false
var _body_scroll: ScrollContainer

var _equip_float: PanelContainer
var _equip_float_label: Label
var _equip_float_slot: int = -1

var _picker: PanelContainer
var _picker_title: Label
var _picker_list: VBoxContainer
var _picker_slot: int = -1
var _picker_mode: StringName = &""  # gear | ultimate
var _ui_root: Control
var _dim: ColorRect
var _close_btn: Button
var _tween: Tween
var _animating := false
var _motion_token := 0


func _ready() -> void:
	layer = 70
	_build()
	visible = false
	if Engine.get_main_loop() != null and Engine.get_main_loop().root != null:
		var run: Node = Engine.get_main_loop().root.get_node_or_null("RunState")
		if run != null and run.has_signal("changed"):
			run.changed.connect(refresh)


func _build() -> void:
	var root := Control.new()
	_ui_root = root
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	_dim = ColorRect.new()
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.color = Color(0, 0, 0, DIM_ALPHA)
	_dim.gui_input.connect(func(ev: InputEvent):
		if _animating:
			return
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			close())
	root.add_child(_dim)

	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.custom_minimum_size = PANEL_SIZE
	_panel.offset_left = -PANEL_SIZE.x * 0.5
	_panel.offset_top = -PANEL_SIZE.y * 0.5
	_panel.offset_right = PANEL_SIZE.x * 0.5
	_panel.offset_bottom = PANEL_SIZE.y * 0.5
	_panel.pivot_offset = PANEL_SIZE * 0.5
	_apply_panel_style(_panel)
	root.add_child(_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_bottom", 12)
	_panel.add_child(margin)

	_body_scroll = ScrollContainer.new()
	_body_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(_body_scroll)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)
	_body_scroll.add_child(col)

	_build_header(col)
	_build_vitals(col)
	_build_stat_chips(col)
	_build_slots(col)
	_build_ultimate_row(col)

	_details_btn = Button.new()
	_details_btn.text = "Details v"
	_details_btn.focus_mode = Control.FOCUS_ALL
	_details_btn.pressed.connect(_toggle_details)
	col.add_child(_details_btn)

	_details_scroll = ScrollContainer.new()
	_details_scroll.visible = false
	_details_scroll.custom_minimum_size = Vector2(0, DETAILS_SCROLL_H)
	_details_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_details_scroll)

	_details_box = VBoxContainer.new()
	_details_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details_box.add_theme_constant_override("separation", 8)
	_details_scroll.add_child(_details_box)
	_build_details_rows()

	_build_picker(root)
	_build_equip_float(root)
	_wire_slot_focus_neighbors()


func _apply_panel_style(panel: PanelContainer) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_BG
	style.border_color = PANEL_BORDER
	style.set_border_width_all(3)
	style.set_corner_radius_all(8)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	var tex := IconLookup.player_card_bg()
	if tex != null:
		var tex_style := StyleBoxTexture.new()
		tex_style.texture = tex
		# Borderless plate — thin UI chrome comes from flat fallback margins only.
		tex_style.content_margin_left = 12
		tex_style.content_margin_right = 12
		tex_style.content_margin_top = 12
		tex_style.content_margin_bottom = 12
		panel.add_theme_stylebox_override("panel", tex_style)
	else:
		panel.add_theme_stylebox_override("panel", style)


func _build_header(col: VBoxContainer) -> void:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	col.add_child(header)

	var avatar := PanelContainer.new()
	avatar.custom_minimum_size = AVATAR_SIZE
	# Thin host chrome only — plate itself is borderless leather fill.
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(0.1, 0.09, 0.08, 0.9)
	frame.border_color = ACCENT
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(4)
	avatar.add_theme_stylebox_override("panel", frame)
	header.add_child(avatar)

	var avatar_host := Control.new()
	avatar_host.custom_minimum_size = AVATAR_SIZE - Vector2(4, 4)
	avatar.add_child(avatar_host)

	_portrait_plate = TextureRect.new()
	_portrait_plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_portrait_plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_plate.stretch_mode = TextureRect.STRETCH_SCALE
	_portrait_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_plate.texture = IconLookup.player_portrait_plate()
	avatar_host.add_child(_portrait_plate)

	_portrait = TextureRect.new()
	_portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avatar_host.add_child(_portrait)

	var head_col := VBoxContainer.new()
	head_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_col.add_theme_constant_override("separation", 6)
	header.add_child(head_col)

	var title_row := HBoxContainer.new()
	head_col.add_child(title_row)
	_name_label = Label.new()
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_label.add_theme_font_size_override("font_size", FONT_TITLE)
	title_row.add_child(_name_label)
	_close_btn = Button.new()
	_close_btn.text = "X"
	_close_btn.focus_mode = Control.FOCUS_ALL
	_close_btn.custom_minimum_size = Vector2(40, 36)
	_close_btn.pressed.connect(close)
	title_row.add_child(_close_btn)

	const LABEL_COL_W := 56.0
	const VALUE_COL_W := 100.0
	const BAR_H := 18.0

	var lv_row := HBoxContainer.new()
	lv_row.add_theme_constant_override("separation", 8)
	head_col.add_child(lv_row)
	_level_label = Label.new()
	_level_label.custom_minimum_size = Vector2(LABEL_COL_W, 0)
	_level_label.add_theme_font_size_override("font_size", FONT_BODY)
	_level_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lv_row.add_child(_level_label)
	_xp_bar = ProgressBar.new()
	_xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_xp_bar.custom_minimum_size = Vector2(0, BAR_H)
	_xp_bar.show_percentage = false
	_style_xp_bar(_xp_bar)
	lv_row.add_child(_xp_bar)
	_xp_label = Label.new()
	_xp_label.custom_minimum_size = Vector2(VALUE_COL_W, 0)
	_xp_label.add_theme_font_size_override("font_size", FONT_SMALL)
	_xp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_xp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lv_row.add_child(_xp_label)

	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 8)
	head_col.add_child(hp_row)
	var hp_tag := Label.new()
	hp_tag.text = "HP"
	hp_tag.custom_minimum_size = Vector2(LABEL_COL_W, 0)
	hp_tag.add_theme_font_size_override("font_size", FONT_BODY)
	hp_tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp_row.add_child(hp_tag)
	_hp_bar = ProgressBar.new()
	_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hp_bar.custom_minimum_size = Vector2(0, BAR_H)
	_hp_bar.show_percentage = false
	_hp_fill_style = _style_hp_bar(_hp_bar)
	hp_row.add_child(_hp_bar)
	_hp_label = Label.new()
	_hp_label.custom_minimum_size = Vector2(VALUE_COL_W, 0)
	_hp_label.add_theme_font_size_override("font_size", FONT_SMALL)
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp_row.add_child(_hp_label)


func _build_vitals(col: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	_gold_label = Label.new()
	_gold_label.add_theme_font_size_override("font_size", FONT_BODY)
	_gold_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_gold_label)
	_pending_chip = Button.new()
	_pending_chip.visible = false
	_pending_chip.focus_mode = Control.FOCUS_ALL
	_pending_chip.add_theme_font_size_override("font_size", FONT_SMALL)
	_pending_chip.add_theme_color_override("font_color", PENDING_ACCENT)
	_pending_chip.pressed.connect(_open_details_to_pending)
	row.add_child(_pending_chip)


func _build_stat_chips(col: VBoxContainer) -> void:
	var stats := HBoxContainer.new()
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	stats.add_theme_constant_override("separation", 14)
	col.add_child(stats)
	_atk_chip = _make_face_stat_chip(stats, "res://assets/icons/stats/stat_atk.png", "ATK")
	_def_chip = _make_face_stat_chip(stats, "res://assets/icons/stats/stat_def.png", "DEF")
	_spd_chip = _make_face_stat_chip(stats, "res://assets/icons/stats/stat_spd.png", "SPD")
	_maxhp_chip = _make_face_stat_chip(stats, "res://assets/icons/stats/stat_max_hp.png", "MAX HP")
	_shield_chip = _make_face_stat_chip(stats, "res://assets/icons/stats/stat_shield.png", "SHIELD")
	_dmg_chip_wrap = HBoxContainer.new()
	_dmg_chip_wrap.visible = false
	_dmg_chip_wrap.add_theme_constant_override("separation", 4)
	stats.add_child(_dmg_chip_wrap)
	var dmg_tag := Label.new()
	dmg_tag.text = "DMG"
	dmg_tag.add_theme_font_size_override("font_size", FONT_SMALL)
	dmg_tag.add_theme_color_override("font_color", MUTED)
	_dmg_chip_wrap.add_child(dmg_tag)
	_dmg_chip = Label.new()
	_dmg_chip.add_theme_font_size_override("font_size", FONT_BODY)
	_dmg_chip_wrap.add_child(_dmg_chip)


func _make_face_stat_chip(parent: Control, icon_path: String, tip: String) -> Label:
	var chip := HBoxContainer.new()
	chip.add_theme_constant_override("separation", 4)
	chip.tooltip_text = tip
	parent.add_child(chip)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(22, 22)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = IconLookup.load_tex(icon_path)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(icon)
	var lab := Label.new()
	lab.add_theme_font_size_override("font_size", FONT_BODY)
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chip.add_child(lab)
	return lab


func _build_slots(col: VBoxContainer) -> void:
	var slots_row := HBoxContainer.new()
	slots_row.alignment = BoxContainer.ALIGNMENT_CENTER
	slots_row.add_theme_constant_override("separation", 10)
	col.add_child(slots_row)
	for slot in [EquipmentSlot.Kind.WEAPON, EquipmentSlot.Kind.ARMOUR,
			EquipmentSlot.Kind.ALT_ARMOUR, EquipmentSlot.Kind.ACCESSORY]:
		slots_row.add_child(_make_slot_widget(slot))


func _slot_button_styles(btn: Button) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.11, 0.1, 0.85)
	style.border_color = PANEL_BORDER
	style.set_border_width_all(3)
	style.set_corner_radius_all(6)
	btn.add_theme_stylebox_override("normal", style)
	var hover := style.duplicate() as StyleBoxFlat
	hover.border_color = Color(1.0, 0.86, 0.4, 1)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_stylebox_override("focus", hover)


func _build_ultimate_row(col: VBoxContainer) -> void:
	const ULT_ICON := 72.0
	const ULT_ROW_H := 118.0

	var tag := Label.new()
	tag.text = "Ultimate"
	tag.add_theme_font_size_override("font_size", FONT_BODY)
	col.add_child(tag)

	_ult_btn = Button.new()
	_ult_btn.text = ""
	_ult_btn.custom_minimum_size = Vector2(0, ULT_ROW_H)
	_ult_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ult_btn.focus_mode = Control.FOCUS_ALL
	_ult_btn.clip_contents = false
	_ult_btn.pressed.connect(_open_ultimate_picker)
	_ult_btn.gui_input.connect(_on_ult_gui_input)
	_slot_button_styles(_ult_btn)
	col.add_child(_ult_btn)

	var inner := HBoxContainer.new()
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inner.offset_left = 10
	inner.offset_top = 8
	inner.offset_right = -10
	inner.offset_bottom = -8
	inner.add_theme_constant_override("separation", 12)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ult_btn.add_child(inner)

	var icon_host := Control.new()
	icon_host.custom_minimum_size = Vector2(ULT_ICON, ULT_ICON)
	icon_host.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(icon_host)

	_ult_placeholder = Label.new()
	_ult_placeholder.text = "—"
	_ult_placeholder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ult_placeholder.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ult_placeholder.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_ult_placeholder.add_theme_font_size_override("font_size", FONT_TITLE)
	_ult_placeholder.add_theme_color_override("font_color", MUTED)
	_ult_placeholder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_host.add_child(_ult_placeholder)

	_ult_icon = TextureRect.new()
	_ult_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ult_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ult_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_ult_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_host.add_child(_ult_icon)

	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", 4)
	text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(text_col)

	_ult_label = Label.new()
	_ult_label.add_theme_font_size_override("font_size", FONT_BODY)
	_ult_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ult_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_col.add_child(_ult_label)

	_ult_desc = Label.new()
	_ult_desc.add_theme_font_size_override("font_size", FONT_SMALL)
	_ult_desc.add_theme_color_override("font_color", MUTED)
	_ult_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ult_desc.max_lines_visible = 4
	_ult_desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ult_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Autowrap labels need an explicit min height or they collapse inside a Button.
	_ult_desc.custom_minimum_size = Vector2(0, 64)
	_ult_desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_col.add_child(_ult_desc)


func _build_details_rows() -> void:
	var char_icon := IconLookup.load_tex("res://assets/icons/stats/base_character.png")
	var gear_icon := IconLookup.load_tex("res://assets/icons/stats/equip_gear.png")
	var item_icon := IconLookup.load_tex("res://assets/icons/stats/item_permanent.png")
	for meta in STAT_META:
		_details_box.add_child(_make_stat_row(meta, char_icon, gear_icon, item_icon))
	_resist_label = Label.new()
	_resist_label.add_theme_font_size_override("font_size", FONT_SMALL)
	_resist_label.add_theme_color_override("font_color", MUTED)
	_resist_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details_box.add_child(_resist_label)
	_pending_label = Label.new()
	_pending_label.add_theme_font_size_override("font_size", FONT_SMALL)
	_pending_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details_box.add_child(_pending_label)


func _style_xp_bar(bar: ProgressBar) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.35, 0.32, 0.22, 0.95)
	bg.set_corner_radius_all(4)
	bg.set_content_margin_all(2)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.72, 0.58, 0.22, 1.0)
	fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)


func _style_hp_bar(bar: ProgressBar) -> StyleBoxFlat:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.72, 0.55, 0.52, 0.95)
	bg.set_corner_radius_all(4)
	bg.set_content_margin_all(2)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.28, 0.55, 0.32, 1.0)
	fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	return fill


func _update_hp_fill_color(ratio: float) -> void:
	if _hp_fill_style == null:
		return
	if ratio >= 0.60:
		_hp_fill_style.bg_color = Color(0.28, 0.55, 0.32, 1.0)
	elif ratio >= 0.30:
		_hp_fill_style.bg_color = Color(0.78, 0.58, 0.18, 1.0)
	else:
		_hp_fill_style.bg_color = Color(0.72, 0.18, 0.16, 1.0)


func _build_equip_float(root: Control) -> void:
	_equip_float = PanelContainer.new()
	_equip_float.visible = false
	_equip_float.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_equip_float.z_index = 20
	_equip_float.custom_minimum_size = Vector2(240, 0)
	_apply_panel_style(_equip_float)
	root.add_child(_equip_float)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 10)
	pad.add_theme_constant_override("margin_top", 8)
	pad.add_theme_constant_override("margin_right", 10)
	pad.add_theme_constant_override("margin_bottom", 8)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_equip_float.add_child(pad)
	_equip_float_label = Label.new()
	_equip_float_label.add_theme_font_size_override("font_size", FONT_SMALL)
	_equip_float_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_equip_float_label.custom_minimum_size = Vector2(220, 0)
	_equip_float_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(_equip_float_label)


func _make_stat_row(meta: Dictionary, char_icon: Texture2D,
		gear_icon: Texture2D, item_icon: Texture2D) -> Control:
	var key: String = meta["key"]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var title_slot := Control.new()
	title_slot.custom_minimum_size = Vector2(150, 28)
	row.add_child(title_slot)
	var title := HBoxContainer.new()
	title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title.add_theme_constant_override("separation", 6)
	title_slot.add_child(title)
	var type_icon := TextureRect.new()
	type_icon.custom_minimum_size = Vector2(24, 24)
	type_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	type_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	type_icon.texture = IconLookup.load_tex(meta["icon"])
	type_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_child(type_icon)
	var name_lab := Label.new()
	name_lab.text = "%s =" % meta["label"]
	name_lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lab.add_theme_font_size_override("font_size", FONT_BODY)
	name_lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_child(name_lab)
	var total := Label.new()
	total.add_theme_font_size_override("font_size", FONT_BODY)
	total.custom_minimum_size = Vector2(56, 0)
	total.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(total)
	var base_val := _stat_icon_value(row, char_icon, "Base + level")
	var equip_val := _stat_icon_value(row, gear_icon, "Equipped gear", 120)
	var item_val := _stat_icon_value(row, item_icon, "Items / permanents")
	_stat_rows[key] = {
		"total": total,
		"base": base_val,
		"equip": equip_val,
		"item": item_val,
	}
	return row


func _stat_icon_value(parent: Control, tex: Texture2D, tip: String,
		value_min_w: float = 56.0) -> Label:
	var chip := HBoxContainer.new()
	chip.custom_minimum_size = Vector2(32.0 + value_min_w, 0)
	chip.add_theme_constant_override("separation", 4)
	chip.tooltip_text = tip
	parent.add_child(chip)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(20, 20)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = tex
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(icon)
	var lab := Label.new()
	lab.add_theme_font_size_override("font_size", FONT_BODY)
	lab.custom_minimum_size = Vector2(value_min_w, 0)
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(lab)
	return lab


func _format_equip_value(equip: int, mult: float) -> String:
	if is_zero_approx(mult):
		return str(equip)
	var factor := 1.0 + mult
	var s := "%.2f" % factor
	while s.ends_with("0"):
		s = s.substr(0, s.length() - 1)
	if s.ends_with("."):
		s = s.substr(0, s.length() - 1)
	return "%d (x%s)" % [equip, s]


func _fill_stat_row(key: String, total: int, base_incl_level: int, equip: int,
		item: int, mult: float = 0.0) -> void:
	var row: Dictionary = _stat_rows.get(key, {})
	if row.is_empty():
		return
	(row["total"] as Label).text = str(total)
	(row["base"] as Label).text = str(base_incl_level)
	(row["equip"] as Label).text = _format_equip_value(equip, mult)
	(row["item"] as Label).text = str(item)


func _make_slot_widget(slot: int) -> Control:
	var slot_box := VBoxContainer.new()
	slot_box.alignment = BoxContainer.ALIGNMENT_CENTER
	slot_box.custom_minimum_size = Vector2(SLOT_SIZE.x + 8, SLOT_SIZE.y + 36)
	slot_box.add_theme_constant_override("separation", 4)

	var btn := Button.new()
	btn.custom_minimum_size = SLOT_SIZE
	btn.focus_mode = Control.FOCUS_ALL
	btn.clip_contents = true
	btn.pressed.connect(_open_gear_picker.bind(slot))
	btn.mouse_entered.connect(_on_slot_hover.bind(slot))
	btn.mouse_exited.connect(_on_slot_unhover.bind(slot))
	btn.gui_input.connect(_on_slot_gui_input.bind(slot))
	_slot_button_styles(btn)

	var silhouette := TextureRect.new()
	silhouette.set_anchors_preset(Control.PRESET_FULL_RECT)
	silhouette.offset_left = 16
	silhouette.offset_top = 16
	silhouette.offset_right = -16
	silhouette.offset_bottom = -16
	silhouette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	silhouette.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	silhouette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	silhouette.texture = IconLookup.for_equipment_slot(slot)
	silhouette.modulate = Color(0, 0, 0, 0.62)
	btn.add_child(silhouette)

	var icon := TextureRect.new()
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon.offset_left = 10
	icon.offset_top = 10
	icon.offset_right = -10
	icon.offset_bottom = -10
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(icon)

	slot_box.add_child(btn)
	var lab := Label.new()
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.add_theme_font_size_override("font_size", FONT_SMALL)
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lab.max_lines_visible = 2
	lab.custom_minimum_size = Vector2(SLOT_SIZE.x, 32)
	lab.text = EquipmentSlot.display_name(slot)
	slot_box.add_child(lab)

	_slot_buttons[slot] = btn
	_slot_icons[slot] = icon
	_slot_silhouettes[slot] = silhouette
	_slot_labels[slot] = lab
	return slot_box


func _wire_slot_focus_neighbors() -> void:
	var order: Array = [
		EquipmentSlot.Kind.WEAPON, EquipmentSlot.Kind.ARMOUR,
		EquipmentSlot.Kind.ALT_ARMOUR, EquipmentSlot.Kind.ACCESSORY,
	]
	for i in order.size():
		var btn: Button = _slot_buttons[order[i]]
		var prev: Button = _slot_buttons[order[(i - 1 + order.size()) % order.size()]]
		var next: Button = _slot_buttons[order[(i + 1) % order.size()]]
		btn.focus_neighbor_left = btn.get_path_to(prev)
		btn.focus_neighbor_right = btn.get_path_to(next)
		btn.focus_neighbor_top = btn.get_path_to(_close_btn)
		btn.focus_neighbor_bottom = btn.get_path_to(_ult_btn)
	_ult_btn.focus_neighbor_top = _ult_btn.get_path_to(
			_slot_buttons[EquipmentSlot.Kind.WEAPON] as Control)
	_ult_btn.focus_neighbor_bottom = _ult_btn.get_path_to(_details_btn)


func _on_ult_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_RIGHT:
		if RunState.equipped_ultimate() != null:
			RunState.equip_ultimate(&"")
			refresh()
			get_viewport().set_input_as_handled()


func _on_slot_gui_input(event: InputEvent, slot: int) -> void:
	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_RIGHT:
		if RunState.loadout.get_equipped(slot) != null:
			RunState.unequip_slot(slot)
			refresh()
			get_viewport().set_input_as_handled()


func _on_slot_hover(slot: int) -> void:
	if _picker != null and _picker.visible:
		return
	var eq: EquipmentDefinition = RunState.loadout.get_equipped(slot)
	if eq == null:
		_hide_equip_float()
		return
	_show_equip_float(eq, _slot_buttons.get(slot) as Control, slot)


func _on_slot_unhover(slot: int) -> void:
	if _equip_float_slot == slot:
		_hide_equip_float()


func _on_picker_equip_hover(eq: EquipmentDefinition, row: Control) -> void:
	if eq == null:
		return
	_show_equip_float(eq, row, -100 - hash(eq.id) % 10000)


func _on_picker_equip_unhover(token: int) -> void:
	if _equip_float_slot == token:
		_hide_equip_float()


func _show_equip_float(eq: EquipmentDefinition, anchor: Control, token: int) -> void:
	_equip_float_slot = token
	_equip_float_label.text = _format_equipment_float(eq)
	_equip_float.visible = true
	_equip_float.reset_size()
	call_deferred("_place_equip_float_at", anchor)


func _hide_equip_float() -> void:
	_equip_float_slot = -1
	if _equip_float != null:
		_equip_float.visible = false


func _place_equip_float_at(anchor: Control) -> void:
	if not _equip_float.visible or anchor == null or not is_instance_valid(anchor):
		return
	var rect := anchor.get_global_rect()
	var size := _equip_float.get_combined_minimum_size()
	_equip_float.size = size
	var vp := get_viewport().get_visible_rect().size
	var x := rect.position.x + rect.size.x + 8.0
	var y := rect.position.y
	if x + size.x > vp.x - 8.0:
		x = rect.position.x - size.x - 8.0
	if y + size.y > vp.y - 8.0:
		y = maxf(8.0, vp.y - size.y - 8.0)
	if y < 8.0:
		y = 8.0
	if x < 8.0:
		x = clampf(rect.position.x + (rect.size.x - size.x) * 0.5, 8.0, maxf(8.0, vp.x - size.x - 8.0))
		y = rect.position.y - size.y - 8.0
		if y < 8.0:
			y = rect.position.y + rect.size.y + 8.0
	x = clampf(x, 8.0, maxf(8.0, vp.x - size.x - 8.0))
	y = clampf(y, 8.0, maxf(8.0, vp.y - size.y - 8.0))
	_equip_float.global_position = Vector2(x, y)


func _format_equipment_float(eq: EquipmentDefinition) -> String:
	var lines: Array[String] = []
	var item_name := eq.display_name.strip_edges()
	if not item_name.is_empty():
		lines.append(item_name)
	var blurb := eq.description.strip_edges().trim_suffix(".")
	if not blurb.is_empty():
		lines.append(blurb)
	var stats := ", ".join(eq.ui_stat_bits())
	if not stats.is_empty():
		lines.append(stats)
	var effects := ", ".join(eq.ui_effect_bits())
	if not effects.is_empty():
		lines.append(effects)
	return "\n".join(lines)


func _element_label(element: int) -> String:
	return Elements.name_of(element) if Elements.is_valid(element) else "Element"


func _build_picker(root: Control) -> void:
	_picker = PanelContainer.new()
	_picker.visible = false
	_picker.set_anchors_preset(Control.PRESET_CENTER)
	_picker.custom_minimum_size = Vector2(400, 360)
	_picker.offset_left = -200
	_picker.offset_top = -180
	_picker.offset_right = 200
	_picker.offset_bottom = 180
	_picker.z_index = 10
	_apply_panel_style(_picker)
	root.add_child(_picker)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 10)
	pad.add_theme_constant_override("margin_top", 8)
	pad.add_theme_constant_override("margin_right", 10)
	pad.add_theme_constant_override("margin_bottom", 8)
	_picker.add_child(pad)
	var v := VBoxContainer.new()
	pad.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	_picker_title = Label.new()
	_picker_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_picker_title.add_theme_font_size_override("font_size", FONT_BODY)
	head.add_child(_picker_title)
	var back := Button.new()
	back.text = "Back"
	back.focus_mode = Control.FOCUS_ALL
	back.pressed.connect(_close_picker)
	head.add_child(back)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 280)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_picker_list = VBoxContainer.new()
	_picker_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_picker_list)


func is_animating() -> bool:
	return _animating


func open() -> void:
	if visible and not _animating:
		return
	_details_open = false
	_details_scroll.visible = false
	_details_btn.text = "Details v"
	_details_btn.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	_close_picker()
	_hide_equip_float()
	_motion_token += 1
	var token := _motion_token
	_interrupt_tween()
	_animating = true
	visible = true
	refresh()
	_dim.color.a = 0.0
	_panel.modulate.a = 0.0
	_panel.scale = Vector2(OPEN_SCALE, OPEN_SCALE)
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.set_ease(Tween.EASE_OUT)
	_tween.set_trans(Tween.TRANS_CUBIC)
	_tween.tween_property(_dim, "color:a", DIM_ALPHA, OPEN_DURATION)
	_tween.tween_property(_panel, "modulate:a", 1.0, OPEN_DURATION)
	_tween.tween_property(_panel, "scale", Vector2.ONE, OPEN_DURATION)
	_tween.finished.connect(func(): _motion_tick.emit(), CONNECT_ONE_SHOT)
	await _motion_tick
	if token != _motion_token:
		while _animating:
			await _motion_tick
		return
	_animating = false
	if _slot_buttons.has(EquipmentSlot.Kind.WEAPON):
		(_slot_buttons[EquipmentSlot.Kind.WEAPON] as Button).grab_focus()


func close() -> void:
	if not visible and not _animating:
		return
	_close_picker()
	_hide_equip_float()
	_motion_token += 1
	var token := _motion_token
	_interrupt_tween()
	_animating = true
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.set_ease(Tween.EASE_IN)
	_tween.set_trans(Tween.TRANS_CUBIC)
	_tween.tween_property(_dim, "color:a", 0.0, CLOSE_DURATION)
	_tween.tween_property(_panel, "modulate:a", 0.0, CLOSE_DURATION)
	_tween.tween_property(_panel, "scale", Vector2(OPEN_SCALE, OPEN_SCALE), CLOSE_DURATION)
	_tween.finished.connect(func(): _motion_tick.emit(), CONNECT_ONE_SHOT)
	await _motion_tick
	if token != _motion_token:
		return
	visible = false
	_dim.color.a = DIM_ALPHA
	_panel.modulate.a = 1.0
	_panel.scale = Vector2.ONE
	_animating = false
	closed.emit()


func _interrupt_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
		_tween = null
		_motion_tick.emit()
	else:
		_tween = null


func refresh() -> void:
	if not is_inside_tree() or not visible:
		return
	var snap: PlayerStatSnapshot = RunState.snapshot()
	_name_label.text = snap.display_name
	_refresh_portrait(snap)
	_level_label.text = "Lv %d" % RunState.player_level
	var need := RunState.xp_to_next()
	if need <= 0:
		_xp_bar.max_value = 1
		_xp_bar.value = 1
		_xp_label.text = "MAX"
	else:
		_xp_bar.max_value = need
		_xp_bar.value = RunState.player_xp
		_xp_label.text = "%d / %d" % [RunState.player_xp, need]
	var max_hp := snap.max_hp()
	_hp_bar.max_value = max_hp
	_hp_bar.value = RunState.run_hp
	_hp_label.text = "%d / %d" % [RunState.run_hp, max_hp]
	_update_hp_fill_color(float(RunState.run_hp) / float(maxi(1, max_hp)))
	_gold_label.text = "Gold  $%d" % RunState.gold

	var pending_parts := _pending_parts()
	if pending_parts.is_empty():
		_pending_chip.visible = false
		_details_btn.remove_theme_color_override("font_color")
	else:
		_pending_chip.visible = true
		_pending_chip.text = "Next-battle · %d" % pending_parts.size()
		_details_btn.add_theme_color_override("font_color", PENDING_ACCENT)

	_atk_chip.text = str(snap.attack())
	_def_chip.text = str(snap.defence())
	_spd_chip.text = "%.0f" % snap.speed()
	_maxhp_chip.text = str(snap.max_hp())
	_shield_chip.text = str(snap.start_shield)
	if is_zero_approx(snap.damage_dealt_bonus):
		_dmg_chip_wrap.visible = false
	else:
		_dmg_chip_wrap.visible = true
		_dmg_chip.text = "%+.0f%%" % (snap.damage_dealt_bonus * 100.0)

	_fill_stat_row("ATK", snap.attack(),
		snap.base_attack + snap.level_attack, snap.equip_attack, snap.item_attack)
	_fill_stat_row("DEF", snap.defence(),
		snap.base_defence + snap.level_defence, snap.equip_defence, snap.item_defence)
	_fill_stat_row("SPD", int(round(snap.speed())),
		int(round(snap.base_speed + snap.level_speed)),
		int(round(snap.equip_speed)), int(round(snap.item_speed)),
		snap.speed_mult)
	_fill_stat_row("MAXHP", snap.max_hp(),
		snap.base_max_hp + snap.level_max_hp, snap.equip_max_hp, snap.item_max_hp,
		snap.max_hp_mult)
	_fill_stat_row("SHIELD", snap.start_shield,
		0, snap.equip_start_shield, snap.item_start_shield)

	_resist_label.text = _equipment_bonus_summary()

	for slot in _slot_buttons.keys():
		var eq: EquipmentDefinition = RunState.loadout.get_equipped(slot)
		var btn: Button = _slot_buttons[slot]
		var icon: TextureRect = _slot_icons[slot]
		var sil: TextureRect = _slot_silhouettes[slot]
		var lab: Label = _slot_labels[slot]
		btn.text = ""
		if eq != null:
			icon.texture = IconLookup.for_item_id(eq.id)
			icon.visible = true
			sil.visible = false
			lab.text = "%s\n%s" % [EquipmentSlot.display_name(slot), eq.display_name]
			btn.tooltip_text = "Left-click: change · Right-click: unequip"
		else:
			icon.texture = null
			icon.visible = false
			sil.visible = true
			sil.modulate = Color(0, 0, 0, 0.62)
			lab.text = EquipmentSlot.display_name(slot)
			btn.tooltip_text = "Equip %s" % EquipmentSlot.display_name(slot)

	var ult: UltimateDefinition = RunState.equipped_ultimate()
	if ult != null:
		_ult_label.text = ult.display_name
		var flavor := ult.description.strip_edges()
		_ult_desc.text = flavor if not flavor.is_empty() else "(no description)"
		var tex: Texture2D = ult.icon if ult.icon != null else IconLookup.for_item_id(ult.id)
		_ult_icon.texture = tex
		_ult_icon.visible = tex != null
		_ult_placeholder.visible = tex == null
		_ult_btn.tooltip_text = "Left-click: change · Right-click: unequip"
	else:
		_ult_label.text = "(none)"
		_ult_desc.text = "No ultimate equipped. Charge still builds, but cannot activate."
		_ult_icon.texture = null
		_ult_icon.visible = false
		_ult_placeholder.visible = true
		_ult_btn.tooltip_text = "Choose an ultimate"

	_pending_label.text = "Next-battle Bonus: %s" % (
		", ".join(pending_parts) if not pending_parts.is_empty() else "(none)")


func _refresh_portrait(snap: PlayerStatSnapshot) -> void:
	var tex: Texture2D = null
	if not snap.art_name.is_empty():
		tex = AssetLookup.character(snap.art_name)
	if tex == null:
		tex = AssetLookup.character(PlayerDefinition.default_player().art_name)
	if tex != null:
		# Character sheets often ship with a solid black matte — key it out.
		tex = IconLookup.clear_corner_matte(tex)
	_portrait.texture = tex
	_portrait.visible = tex != null
	_portrait_plate.visible = true


## Qualitative gear effects only (no percents / flat numbers) — from equipped items.
func _equipment_bonus_summary() -> String:
	var seen: Dictionary = {}
	var parts: Array[String] = []
	for item in RunState.loadout.all_equipped():
		if item == null:
			continue
		for bit in item.ui_effect_bits():
			if seen.has(bit):
				continue
			seen[bit] = true
			parts.append(bit)
	return "Equipment Bonus: %s" % (", ".join(parts) if not parts.is_empty() else "(none)")


func _pending_parts() -> Array[String]:
	var p: PendingBattleModifiers = RunState.pending
	if p == null or p.is_empty():
		return []
	var parts: Array[String] = []
	if p.temp_max_hp != 0:
		parts.append("Max HP Boost" if p.temp_max_hp > 0 else "Max HP Reduced")
	if p.item_attack != 0:
		parts.append("Attack Boost" if p.item_attack > 0 else "Attack Reduced")
	if p.item_defence != 0:
		parts.append("Defence Boost" if p.item_defence > 0 else "Defence Reduced")
	if not is_zero_approx(p.item_speed):
		parts.append("Speed Boost" if p.item_speed > 0.0 else "Speed Reduced")
	if p.start_shield != 0:
		parts.append("Start Shield" if p.start_shield > 0 else "Start Shield Reduced")
	if p.heal_amount != 0:
		parts.append("Restore HP" if p.heal_amount > 0 else "Lose HP")
	for el in p.element_spell_damage_mult.keys():
		var pct := float(p.element_spell_damage_mult[el])
		if is_zero_approx(pct):
			continue
		var slight := absf(pct) <= 0.30
		var head := "Slight " if slight else ""
		var noun := "%s Damage" % _element_label(int(el))
		var tail := "Boost" if pct > 0.0 else "Reduced"
		parts.append(("%s%s %s" % [head, noun, tail]).strip_edges())
	return parts


func _toggle_details() -> void:
	_details_open = not _details_open
	_details_scroll.visible = _details_open
	_details_btn.text = "Details ^" if _details_open else "Details v"
	if _details_open:
		call_deferred("_scroll_details_to_top")


func _open_details_to_pending() -> void:
	_details_open = true
	_details_scroll.visible = true
	_details_btn.text = "Details ^"
	call_deferred("_scroll_details_to_pending")


func _scroll_details_to_top() -> void:
	_details_scroll.scroll_vertical = 0


func _scroll_details_to_pending() -> void:
	if _pending_label == null:
		return
	_details_scroll.ensure_control_visible(_pending_label)


func _open_gear_picker(slot: int) -> void:
	_hide_equip_float()
	_picker_mode = &"gear"
	_picker_slot = slot
	_picker_title.text = EquipmentSlot.display_name(slot)
	for c in _picker_list.get_children():
		c.queue_free()

	var cur: EquipmentDefinition = RunState.loadout.get_equipped(slot)
	if cur != null:
		var unequip := Button.new()
		unequip.focus_mode = Control.FOCUS_ALL
		unequip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		unequip.custom_minimum_size = Vector2(0, PICKER_ROW_H)
		unequip.alignment = HORIZONTAL_ALIGNMENT_LEFT
		unequip.text = "Unequip  (%s)" % cur.display_name
		unequip.pressed.connect(_on_unequip_pressed.bind(slot))
		_picker_list.add_child(unequip)

	var any := false
	var first_row: Button = null
	for entry in RunState.list_entries(ItemCategory.Kind.EQUIPMENT):
		var eq := entry.ref as EquipmentDefinition
		if eq == null or eq.slot != slot:
			continue
		any = true
		var row := Button.new()
		row.focus_mode = Control.FOCUS_ALL
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.custom_minimum_size = Vector2(0, PICKER_ROW_H)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.add_theme_constant_override("icon_max_width", PICKER_ICON_MAX)
		var equipped := RunState.is_equipped(entry.id)
		var mark := " [E]" if equipped else ""
		var diff := eq.ui_diff_bits(cur if not equipped else null)
		var diff_txt := ("  " + ", ".join(diff)) if not diff.is_empty() and not equipped else ""
		row.text = "%s%s%s" % [entry.display_name(), mark, diff_txt]
		row.icon = IconLookup.for_item_id(entry.id)
		if equipped:
			row.disabled = true
			row.tooltip_text = "Currently equipped — use Unequip above"
		else:
			row.pressed.connect(_on_gear_picked.bind(entry.id, slot))
		var token := -100 - hash(eq.id) % 10000
		row.mouse_entered.connect(_on_picker_equip_hover.bind(eq, row))
		row.mouse_exited.connect(_on_picker_equip_unhover.bind(token))
		_picker_list.add_child(row)
		if first_row == null:
			first_row = row
	if not any:
		var empty := Label.new()
		empty.text = "(no gear for this slot)"
		_picker_list.add_child(empty)
	_picker.visible = true
	if cur != null and _picker_list.get_child_count() > 0:
		var first := _picker_list.get_child(0)
		if first is Button:
			(first as Button).grab_focus()
	elif first_row != null:
		first_row.grab_focus()


func _on_unequip_pressed(slot: int) -> void:
	_hide_equip_float()
	RunState.unequip_slot(slot)
	_close_picker()
	refresh()


func _on_gear_picked(id: StringName, _slot: int) -> void:
	_hide_equip_float()
	RunState.equip_item(id)
	_close_picker()
	refresh()


func _open_ultimate_picker() -> void:
	_hide_equip_float()
	_picker_mode = &"ultimate"
	_picker_slot = -1
	_picker_title.text = "Ultimates"
	for c in _picker_list.get_children():
		c.queue_free()
	var none_row := Button.new()
	none_row.focus_mode = Control.FOCUS_ALL
	none_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	none_row.custom_minimum_size = Vector2(0, 48)
	none_row.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var none_active := RunState.equipped_ultimate() == null
	none_row.text = "None%s" % (" [Active]" if none_active else "")
	none_row.disabled = none_active
	none_row.pressed.connect(_on_ultimate_picked.bind(&""))
	_picker_list.add_child(none_row)
	var none_desc := Label.new()
	none_desc.text = "No ultimate equipped. Charge still builds, but cannot activate."
	none_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	none_desc.add_theme_font_size_override("font_size", FONT_SMALL)
	_picker_list.add_child(none_desc)
	for entry in RunState.list_entries(ItemCategory.Kind.ULTIMATE):
		var row := Button.new()
		row.focus_mode = Control.FOCUS_ALL
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.custom_minimum_size = Vector2(0, PICKER_ROW_H)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.add_theme_constant_override("icon_max_width", PICKER_ICON_MAX)
		var active := RunState.is_ultimate_equipped(entry.id)
		row.text = "%s%s" % [entry.display_name(), " [Active]" if active else ""]
		row.disabled = active
		var ult := entry.ref as UltimateDefinition
		if ult != null:
			row.icon = IconLookup.for_item_id(ult.id) if ult.icon == null else ult.icon
		row.pressed.connect(_on_ultimate_picked.bind(entry.id))
		_picker_list.add_child(row)
		var desc := Label.new()
		# Flavor only — no mechanical effect_label (e.g. fixed damage ranges).
		var flavor := ""
		if ult != null:
			flavor = ult.description.strip_edges()
		desc.text = flavor if not flavor.is_empty() else "(no description)"
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", FONT_SMALL)
		_picker_list.add_child(desc)
	_picker.visible = true
	none_row.grab_focus()


func _on_ultimate_picked(id: StringName) -> void:
	RunState.equip_ultimate(id)
	_close_picker()
	refresh()


func _close_picker() -> void:
	_hide_equip_float()
	_picker.visible = false
	_picker_slot = -1
	_picker_mode = &""


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _animating:
		return
	if event.is_action_pressed("ui_cancel"):
		if _picker.visible:
			_close_picker()
		else:
			close()
		get_viewport().set_input_as_handled()
