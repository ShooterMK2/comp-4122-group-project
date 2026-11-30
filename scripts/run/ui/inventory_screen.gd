extends CanvasLayer
# Tabbed inventory overlay. List tabs use list + fixed detail pane;
# Equipments uses paper-doll + picker; Spells/Fragments use Deck|Owned cards.

signal closed
signal _motion_tick

const TABS := [
	{"name": "All", "filter": -1},
	{"name": "Equipments", "filter": ItemCategory.Kind.EQUIPMENT},
	{"name": "Consumables", "filter": ItemCategory.Kind.CONSUMABLE},
	{"name": "Spells", "filter": ItemCategory.Kind.SPELL},
	{"name": "Fragments", "filter": ItemCategory.Kind.FRAGMENT},
	{"name": "Importants", "filter": ItemCategory.Kind.IMPORTANT},
]

const EQUIP_TAB := 1
const SPELL_TAB := 3
const FRAGMENT_TAB := 4
const SLOT_SIZE := Vector2(108, 108)
const AVATAR_SIZE := Vector2(140, 176)
const FONT_TAB := 22
const FONT_GOLD := 33
const FONT_TITLE := 33
const FONT_BODY := 22
const FONT_SMALL := 18
const ROW_MIN_HEIGHT := 56
const TAB_WIDTH := 180
const DETAIL_HEIGHT := 132
const SHAPE_CELL := 18
const SHAPE_GAP := 2
const LAYER_INDEX := 65
# Shared content inset for All / Equipments / Spells / Fragments (max usable space).
const CONTENT_MARGIN_X := 10
const CONTENT_MARGIN_Y := 10
const CONTENT_TOP_ROW_H := 40
const OPEN_DURATION := 0.25
const CLOSE_DURATION := 0.18
const SLIDE_PX := 48.0
const DIM_ALPHA := 0.55

var _tab := 0
var _selected: InventoryEntry = null
var _selected_index: int = -1
var _picker_slot: int = -1
var _list_entries: Array[InventoryEntry] = []

var _ui_root: Control
var _dim: ColorRect
var _shell: MarginContainer
var _tween: Tween
var _animating := false
var _motion_token := 0
var _list_gold_label: Label
var _equip_gold_label: Label
var _deck_gold_label: Label
var _equip_hp_label: Label
var _equip_hp_bar: ProgressBar
## key -> { total: Label, base: Label, equip: Label, item: Label }
var _equip_stat_rows: Dictionary = {}
var _slot_buttons: Dictionary = {}
var _slot_icons: Dictionary = {}
var _slot_silhouettes: Dictionary = {}
var _slot_labels: Dictionary = {}
var _slot_label_min_h := 44.0

var _list: VBoxContainer
var _list_scroll: ScrollContainer
var _deck_footer: Label
var _tab_buttons: Array[Button] = []
var _row_buttons: Array[Button] = []
var _row_badge_labels: Array[Label] = []

var _list_mode: Control
var _equip_mode: Control
var _deck_mode: Control
var _deck_zone: DeckDropZone
var _owned_zone: DeckDropZone
var _owned_element_filter: int = -1  # -1 = All
var _deck_element_filter: int = -1  # -1 = All
var _content_host: Control
var _picker: PanelContainer
var _picker_list: VBoxContainer
var _picker_title: Label
var _picker_dim: ColorRect

var _detail_panel: PanelContainer
var _detail_title: Label
var _detail_icon: TextureRect
var _detail_blurb: Label
var _detail_hint: Label
var _detail_shape_host: Control
var _use_btn: Button
var _deck_btn: Button
var _equip_btn: Button
var _action_bar: HBoxContainer

func _ready() -> void:
	layer = LAYER_INDEX
	_build()
	visible = false
	RunState.changed.connect(_on_run_changed)
	# Standalone run of this scene (F6): open immediately.
	if get_tree() != null and get_tree().current_scene == self:
		open()

func _on_run_changed() -> void:
	if visible:
		_refresh()

func is_animating() -> bool:
	return _animating


func open() -> void:
	if visible and not _animating:
		return
	_close_picker()
	_clear_selection()
	_motion_token += 1
	var token := _motion_token
	_interrupt_tween()
	_animating = true
	visible = true
	_refresh()
	_ui_root.modulate.a = 0.0
	if _dim != null:
		_dim.color.a = 0.0
	if _shell != null:
		_shell.offset_top = SLIDE_PX
		_shell.offset_bottom = SLIDE_PX
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.set_ease(Tween.EASE_OUT)
	_tween.set_trans(Tween.TRANS_CUBIC)
	_tween.tween_property(_ui_root, "modulate:a", 1.0, OPEN_DURATION)
	if _dim != null:
		_tween.tween_property(_dim, "color:a", DIM_ALPHA, OPEN_DURATION)
	if _shell != null:
		_tween.tween_property(_shell, "offset_top", 0.0, OPEN_DURATION)
		_tween.tween_property(_shell, "offset_bottom", 0.0, OPEN_DURATION)
	_tween.finished.connect(func(): _motion_tick.emit(), CONNECT_ONE_SHOT)
	await _motion_tick
	if token != _motion_token:
		while _animating:
			await _motion_tick
		return
	_animating = false


func close() -> void:
	if not visible and not _animating:
		return
	_close_picker()
	_clear_selection()
	_motion_token += 1
	var token := _motion_token
	_interrupt_tween()
	_animating = true
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.set_ease(Tween.EASE_IN)
	_tween.set_trans(Tween.TRANS_CUBIC)
	_tween.tween_property(_ui_root, "modulate:a", 0.0, CLOSE_DURATION)
	if _dim != null:
		_tween.tween_property(_dim, "color:a", 0.0, CLOSE_DURATION)
	if _shell != null:
		_tween.tween_property(_shell, "offset_top", SLIDE_PX, CLOSE_DURATION)
		_tween.tween_property(_shell, "offset_bottom", SLIDE_PX, CLOSE_DURATION)
	_tween.finished.connect(func(): _motion_tick.emit(), CONNECT_ONE_SHOT)
	await _motion_tick
	if token != _motion_token:
		return
	visible = false
	_ui_root.modulate.a = 1.0
	if _dim != null:
		_dim.color.a = DIM_ALPHA
	if _shell != null:
		_shell.offset_top = 0.0
		_shell.offset_bottom = 0.0
	_animating = false
	# F6 / standalone: return to the map instead of leaving a blank layer.
	if get_tree() != null and get_tree().current_scene == self:
		get_tree().change_scene_to_file("res://scenes/exploration/exploration_scene.tscn")
		return
	closed.emit()


func _interrupt_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
		_tween = null
		_motion_tick.emit()
	else:
		_tween = null


func _build() -> void:
	_ui_root = Control.new()
	_ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_ui_root)

	var bg := TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel_tex := IconLookup.panel_bg()
	if panel_tex:
		bg.texture = panel_tex
	else:
		var fallback := ColorRect.new()
		fallback.set_anchors_preset(Control.PRESET_FULL_RECT)
		fallback.color = Color(0.12, 0.1, 0.09, 1)
		fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ui_root.add_child(fallback)
	_ui_root.add_child(bg)

	_dim = ColorRect.new()
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.color = Color(0.05, 0.04, 0.03, DIM_ALPHA)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(_dim)

	_shell = MarginContainer.new()
	_shell.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shell.add_theme_constant_override("margin_left", 20)
	_shell.add_theme_constant_override("margin_top", 16)
	_shell.add_theme_constant_override("margin_right", 20)
	_shell.add_theme_constant_override("margin_bottom", 16)
	_ui_root.add_child(_shell)

	var main := HBoxContainer.new()
	main.add_theme_constant_override("separation", 18)
	_shell.add_child(main)

	main.add_child(_build_tabs())
	_content_host = Control.new()
	_content_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_child(_content_host)

	_list_mode = _build_list_mode()
	_list_mode.set_anchors_preset(Control.PRESET_FULL_RECT)
	_content_host.add_child(_list_mode)

	_equip_mode = _build_equip_mode()
	_equip_mode.set_anchors_preset(Control.PRESET_FULL_RECT)
	_equip_mode.visible = false
	_content_host.add_child(_equip_mode)

	_deck_mode = _build_deck_mode()
	_deck_mode.set_anchors_preset(Control.PRESET_FULL_RECT)
	_deck_mode.visible = false
	_content_host.add_child(_deck_mode)

	_build_picker()

func _build_tabs() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(TAB_WIDTH, 0)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_bottom", 12)
	panel.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	margin.add_child(col)
	for i in TABS.size():
		var btn := Button.new()
		btn.text = TABS[i]["name"]
		btn.toggle_mode = true
		btn.button_pressed = i == 0
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(0, 44)
		btn.add_theme_font_size_override("font_size", FONT_TAB)
		btn.pressed.connect(_on_tab.bind(i))
		col.add_child(btn)
		_tab_buttons.append(btn)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spacer)
	var back := Button.new()
	back.text = "Back"
	back.focus_mode = Control.FOCUS_NONE
	back.custom_minimum_size = Vector2(0, 44)
	back.add_theme_font_size_override("font_size", FONT_TAB)
	back.pressed.connect(close)
	col.add_child(back)
	return panel

func _apply_content_panel(panel: PanelContainer) -> void:
	# Keep a visible panel fill, but zero theme content margins so every
	# tab shares the same inset (CONTENT_MARGIN_* only).
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.1, 0.09, 0.78)
	style.border_color = Color(0.55, 0.48, 0.35, 0.85)
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	style.content_margin_left = 0
	style.content_margin_top = 0
	style.content_margin_right = 0
	style.content_margin_bottom = 0
	panel.add_theme_stylebox_override("panel", style)

func _make_content_margin() -> MarginContainer:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", CONTENT_MARGIN_X)
	margin.add_theme_constant_override("margin_top", CONTENT_MARGIN_Y)
	margin.add_theme_constant_override("margin_right", CONTENT_MARGIN_X)
	margin.add_theme_constant_override("margin_bottom", CONTENT_MARGIN_Y)
	return margin

func _make_gold_top_row(gold_label: Label) -> HBoxContainer:
	var top := HBoxContainer.new()
	top.custom_minimum_size = Vector2(0, CONTENT_TOP_ROW_H)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	gold_label.add_theme_font_size_override("font_size", FONT_GOLD)
	gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	gold_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	gold_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(gold_label)
	return top

func _build_list_mode() -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_apply_content_panel(panel)
	var margin := _make_content_margin()
	panel.add_child(margin)

	# List on top, short detail strip under it (same content column).
	var list_col := VBoxContainer.new()
	list_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_col.add_theme_constant_override("separation", 10)
	margin.add_child(list_col)

	_list_gold_label = Label.new()
	list_col.add_child(_make_gold_top_row(_list_gold_label))

	_list_scroll = ScrollContainer.new()
	_list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_col.add_child(_list_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	_list_scroll.add_child(_list)

	_deck_footer = Label.new()
	_deck_footer.visible = false
	_deck_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_deck_footer.add_theme_font_size_override("font_size", FONT_BODY)
	list_col.add_child(_deck_footer)

	# ---- bottom: short horizontal detail strip ----
	_detail_panel = PanelContainer.new()
	_detail_panel.visible = false
	_detail_panel.custom_minimum_size = Vector2(0, DETAIL_HEIGHT)
	_detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_panel.size_flags_vertical = Control.SIZE_SHRINK_END
	_detail_panel.clip_contents = true
	var detail_style := StyleBoxFlat.new()
	detail_style.bg_color = Color(0.1, 0.09, 0.08, 0.92)
	detail_style.border_color = Color(0.85, 0.72, 0.35, 1)
	detail_style.set_border_width_all(2)
	detail_style.set_corner_radius_all(4)
	detail_style.content_margin_left = 12
	detail_style.content_margin_right = 12
	detail_style.content_margin_top = 8
	detail_style.content_margin_bottom = 8
	_detail_panel.add_theme_stylebox_override("panel", detail_style)
	list_col.add_child(_detail_panel)

	var detail_row := HBoxContainer.new()
	detail_row.add_theme_constant_override("separation", 14)
	detail_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_detail_panel.add_child(detail_row)

	_detail_icon = TextureRect.new()
	_detail_icon.custom_minimum_size = Vector2(56, 56)
	_detail_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_detail_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	detail_row.add_child(_detail_icon)

	_detail_shape_host = VBoxContainer.new()
	_detail_shape_host.visible = false
	_detail_shape_host.alignment = BoxContainer.ALIGNMENT_CENTER
	_detail_shape_host.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_detail_shape_host.add_theme_constant_override("separation", SHAPE_GAP)
	detail_row.add_child(_detail_shape_host)

	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text_col.add_theme_constant_override("separation", 4)
	detail_row.add_child(text_col)

	_detail_title = Label.new()
	_detail_title.clip_text = true
	_detail_title.add_theme_font_size_override("font_size", FONT_BODY)
	text_col.add_child(_detail_title)

	_detail_blurb = Label.new()
	_detail_blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_blurb.max_lines_visible = 2
	_detail_blurb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_blurb.add_theme_font_size_override("font_size", FONT_SMALL)
	text_col.add_child(_detail_blurb)

	_detail_hint = Label.new()
	_detail_hint.visible = false
	_detail_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_hint.max_lines_visible = 1
	_detail_hint.add_theme_font_size_override("font_size", FONT_SMALL)
	_detail_hint.add_theme_color_override("font_color", Color(0.95, 0.55, 0.4, 1))
	text_col.add_child(_detail_hint)

	_action_bar = HBoxContainer.new()
	_action_bar.visible = false
	_action_bar.alignment = BoxContainer.ALIGNMENT_END
	_action_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_action_bar.add_theme_constant_override("separation", 10)
	detail_row.add_child(_action_bar)
	_use_btn = Button.new()
	_use_btn.text = "Use"
	_use_btn.focus_mode = Control.FOCUS_NONE
	_use_btn.visible = false
	_use_btn.custom_minimum_size = Vector2(100, 40)
	_use_btn.add_theme_font_size_override("font_size", FONT_TAB)
	_use_btn.pressed.connect(_on_use)
	_action_bar.add_child(_use_btn)
	_equip_btn = Button.new()
	_equip_btn.text = "Equip"
	_equip_btn.focus_mode = Control.FOCUS_NONE
	_equip_btn.visible = false
	_equip_btn.custom_minimum_size = Vector2(120, 40)
	_equip_btn.add_theme_font_size_override("font_size", FONT_TAB)
	_equip_btn.pressed.connect(_on_equip_toggle)
	_action_bar.add_child(_equip_btn)
	_deck_btn = Button.new()
	_deck_btn.text = "Add to Deck"
	_deck_btn.focus_mode = Control.FOCUS_NONE
	_deck_btn.visible = false
	_deck_btn.custom_minimum_size = Vector2(160, 40)
	_deck_btn.add_theme_font_size_override("font_size", FONT_TAB)
	_deck_btn.pressed.connect(_on_deck)
	_action_bar.add_child(_deck_btn)

	return panel

func _build_deck_mode() -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_apply_content_panel(panel)
	var margin := _make_content_margin()
	panel.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	margin.add_child(col)

	_deck_gold_label = Label.new()
	col.add_child(_make_gold_top_row(_deck_gold_label))

	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)

	_deck_zone = DeckDropZone.new()
	_deck_zone.configure("Deck", &"deck", true)
	_deck_zone.card_dropped.connect(_on_deck_card_dropped.bind(&"deck"))
	_deck_zone.filter_changed.connect(_on_deck_filter_changed)
	row.add_child(_deck_zone)

	_owned_zone = DeckDropZone.new()
	_owned_zone.configure("Owned", &"owned", true)
	_owned_zone.card_dropped.connect(_on_deck_card_dropped.bind(&"owned"))
	_owned_zone.filter_changed.connect(_on_owned_filter_changed)
	row.add_child(_owned_zone)
	return panel

func _build_equip_mode() -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_apply_content_panel(panel)
	var margin := _make_content_margin()
	panel.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	margin.add_child(col)

	_equip_gold_label = Label.new()
	col.add_child(_make_gold_top_row(_equip_gold_label))

	var doll := VBoxContainer.new()
	doll.alignment = BoxContainer.ALIGNMENT_CENTER
	doll.add_theme_constant_override("separation", 18)
	col.add_child(doll)

	# Top: Armour | Alt Armour. Mid: Weapon | Avatar | Accessory.
	var row_top := HBoxContainer.new()
	row_top.alignment = BoxContainer.ALIGNMENT_CENTER
	row_top.add_theme_constant_override("separation", 36)
	doll.add_child(row_top)
	row_top.add_child(_make_slot_widget(EquipmentSlot.Kind.ARMOUR))
	row_top.add_child(_make_slot_widget(EquipmentSlot.Kind.ALT_ARMOUR))

	var row_mid := HBoxContainer.new()
	row_mid.alignment = BoxContainer.ALIGNMENT_CENTER
	row_mid.add_theme_constant_override("separation", 36)
	doll.add_child(row_mid)
	row_mid.add_child(_make_slot_widget(EquipmentSlot.Kind.WEAPON))
	var avatar := PanelContainer.new()
	avatar.name = "EquipAvatarHost"
	avatar.custom_minimum_size = AVATAR_SIZE
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(0, 0, 0, 0)
	frame.set_border_width_all(2)
	frame.border_color = Color(0.96, 0.92, 0.84, 0.85)
	frame.set_corner_radius_all(4)
	avatar.add_theme_stylebox_override("panel", frame)
	var avatar_tex := TextureRect.new()
	avatar_tex.name = "EquipAvatar"
	avatar_tex.custom_minimum_size = AVATAR_SIZE - Vector2(4, 4)
	avatar_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	avatar_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	avatar_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art_name := PlayerDefinition.default_player().art_name
	var tex: Texture2D = AssetLookup.character(art_name)
	if tex != null:
		avatar_tex.texture = tex
	avatar.add_child(avatar_tex)
	row_mid.add_child(avatar)
	row_mid.add_child(_make_slot_widget(EquipmentSlot.Kind.ACCESSORY))

	var hp_host := Control.new()
	hp_host.custom_minimum_size = Vector2(0, 32)
	hp_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(hp_host)

	_equip_hp_bar = ProgressBar.new()
	_equip_hp_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_equip_hp_bar.show_percentage = false
	_equip_hp_bar.max_value = 100.0
	_equip_hp_bar.value = 100.0
	_equip_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Darker fill = current HP; lighter track = remaining toward Max HP.
	var hp_bg := StyleBoxFlat.new()
	hp_bg.bg_color = Color(0.72, 0.55, 0.52, 0.95)
	hp_bg.set_corner_radius_all(4)
	hp_bg.set_content_margin_all(2)
	var hp_fill := StyleBoxFlat.new()
	hp_fill.bg_color = Color(0.42, 0.12, 0.12, 1.0)
	hp_fill.set_corner_radius_all(3)
	_equip_hp_bar.add_theme_stylebox_override("background", hp_bg)
	_equip_hp_bar.add_theme_stylebox_override("fill", hp_fill)
	hp_host.add_child(_equip_hp_bar)

	_equip_hp_label = Label.new()
	_equip_hp_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_equip_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_equip_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_equip_hp_label.add_theme_font_size_override("font_size", FONT_BODY)
	_equip_hp_label.add_theme_color_override("font_color", Color(0.98, 0.95, 0.90, 1.0))
	_equip_hp_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	_equip_hp_label.add_theme_constant_override("outline_size", 3)
	_equip_hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_host.add_child(_equip_hp_label)

	var stats := VBoxContainer.new()
	stats.add_theme_constant_override("separation", 14)
	col.add_child(stats)
	var char_icon := IconLookup.load_tex("res://assets/icons/stats/base_character.png")
	var gear_icon := IconLookup.load_tex("res://assets/icons/stats/equip_gear.png")
	var item_icon := IconLookup.load_tex("res://assets/icons/stats/item_permanent.png")
	const STAT_META := [
		{"key": "ATK", "label": "Attack", "icon": "res://assets/icons/stats/stat_atk.png"},
		{"key": "DEF", "label": "Defence", "icon": "res://assets/icons/stats/stat_def.png"},
		{"key": "SPD", "label": "Speed", "icon": "res://assets/icons/stats/stat_spd.png"},
		{"key": "MAXHP", "label": "Max HP", "icon": "res://assets/icons/stats/stat_max_hp.png"},
		{"key": "SHIELD", "label": "Shield", "icon": "res://assets/icons/stats/stat_shield.png"},
	]
	for meta in STAT_META:
		stats.add_child(_make_equip_stat_row(meta, char_icon, gear_icon, item_icon))
	return panel

func _make_equip_stat_row(meta: Dictionary, char_icon: Texture2D, gear_icon: Texture2D,
		item_icon: Texture2D) -> Control:
	var key: String = meta["key"]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	# Fixed-width title slot so totals/attributes share one column start.
	var title_slot := Control.new()
	title_slot.custom_minimum_size = Vector2(200, 32)
	row.add_child(title_slot)
	var title := HBoxContainer.new()
	title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title.add_theme_constant_override("separation", 8)
	title_slot.add_child(title)
	var type_icon := TextureRect.new()
	type_icon.custom_minimum_size = Vector2(28, 28)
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
	# Wide enough for 5-digit totals; left-aligned so columns share one start edge.
	total.custom_minimum_size = Vector2(84, 0)
	total.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	total.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(total)
	var base_val := _equip_stat_icon_value(row, char_icon, "Base + level")
	var equip_val := _equip_stat_icon_value(row, gear_icon, "Equipped gear", 130)
	var item_val := _equip_stat_icon_value(row, item_icon, "Items / permanents")
	_equip_stat_rows[key] = {
		"total": total,
		"base": base_val,
		"equip": equip_val,
		"item": item_val,
	}
	return row

func _equip_stat_icon_value(parent: Control, tex: Texture2D, tip: String,
		value_min_w: float = 84.0) -> Label:
	var chip := HBoxContainer.new()
	# Icon + value (may include gear mult suffix), left-aligned number.
	chip.custom_minimum_size = Vector2(36.0 + value_min_w, 0)
	chip.add_theme_constant_override("separation", 6)
	chip.tooltip_text = tip
	parent.add_child(chip)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(28, 28)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = tex
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(icon)
	var lab := Label.new()
	lab.add_theme_font_size_override("font_size", FONT_BODY)
	lab.custom_minimum_size = Vector2(value_min_w, 0)
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(lab)
	return lab

func _make_slot_widget(slot: int) -> Control:
	# Fixed outer size so equipping never resizes the doll layout.
	var slot_box := VBoxContainer.new()
	slot_box.alignment = BoxContainer.ALIGNMENT_CENTER
	slot_box.custom_minimum_size = Vector2(SLOT_SIZE.x + 12, SLOT_SIZE.y + _slot_label_min_h + 8)
	slot_box.add_theme_constant_override("separation", 6)

	var btn := Button.new()
	btn.custom_minimum_size = SLOT_SIZE
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.focus_mode = Control.FOCUS_NONE
	btn.clip_contents = true
	btn.pressed.connect(_on_slot_pressed.bind(slot))
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.11, 0.1, 0.85)
	style.border_color = Color(0.75, 0.65, 0.4, 1)
	style.set_border_width_all(3)
	style.set_corner_radius_all(6)
	btn.add_theme_stylebox_override("normal", style)
	var hover := style.duplicate() as StyleBoxFlat
	hover.border_color = Color(1.0, 0.86, 0.4, 1)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)

	# Black type silhouette sits behind the equipped item icon.
	var silhouette := TextureRect.new()
	silhouette.set_anchors_preset(Control.PRESET_FULL_RECT)
	silhouette.offset_left = 18
	silhouette.offset_top = 18
	silhouette.offset_right = -18
	silhouette.offset_bottom = -18
	silhouette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	silhouette.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	silhouette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	silhouette.texture = _slot_type_silhouette(slot)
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
	var name_lab := Label.new()
	name_lab.text = EquipmentSlot.display_name(slot)
	name_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lab.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	name_lab.custom_minimum_size = Vector2(SLOT_SIZE.x, _slot_label_min_h)
	name_lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_lab.max_lines_visible = 2
	name_lab.clip_text = true
	name_lab.add_theme_font_size_override("font_size", FONT_SMALL)
	slot_box.add_child(name_lab)

	_slot_buttons[slot] = btn
	_slot_icons[slot] = icon
	_slot_silhouettes[slot] = silhouette
	_slot_labels[slot] = name_lab
	return slot_box

func _slot_type_silhouette(slot: int) -> Texture2D:
	return IconLookup.for_equipment_slot(slot)

func _build_picker() -> void:
	_picker_dim = ColorRect.new()
	_picker_dim.visible = false
	_picker_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_picker_dim.color = Color(0, 0, 0, 0.45)
	_picker_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_picker_dim.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_close_picker())
	_ui_root.add_child(_picker_dim)

	_picker = PanelContainer.new()
	_picker.visible = false
	_picker.z_index = 20
	_picker.custom_minimum_size = Vector2(460, 400)
	_picker.set_anchors_preset(Control.PRESET_CENTER)
	_picker.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_picker.grow_vertical = Control.GROW_DIRECTION_BOTH
	_ui_root.add_child(_picker)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	_picker.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	margin.add_child(col)

	var head := HBoxContainer.new()
	_picker_title = Label.new()
	_picker_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_picker_title.add_theme_font_size_override("font_size", FONT_TITLE)
	head.add_child(_picker_title)
	var close_btn := Button.new()
	close_btn.text = "X"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.custom_minimum_size = Vector2(44, 44)
	close_btn.add_theme_font_size_override("font_size", FONT_TAB)
	close_btn.pressed.connect(_close_picker)
	head.add_child(close_btn)
	col.add_child(head)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 280)
	col.add_child(scroll)
	_picker_list = VBoxContainer.new()
	_picker_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_picker_list.add_theme_constant_override("separation", 10)
	scroll.add_child(_picker_list)

func _on_tab(index: int) -> void:
	_tab = index
	for i in _tab_buttons.size():
		_tab_buttons[i].button_pressed = i == index
	_owned_element_filter = -1
	_deck_element_filter = -1
	if _owned_zone != null:
		_owned_zone.reset_filter_ui()
	if _deck_zone != null:
		_deck_zone.reset_filter_ui()
	_clear_selection()
	_close_picker()
	_apply_mode_visibility()
	_refresh()

func _is_deck_tab() -> bool:
	return _tab == SPELL_TAB or _tab == FRAGMENT_TAB

func _apply_mode_visibility() -> void:
	var equip := _tab == EQUIP_TAB
	var deck := _is_deck_tab()
	_list_mode.visible = not equip and not deck
	_equip_mode.visible = equip
	_deck_mode.visible = deck
	if deck and _detail_panel:
		_detail_panel.visible = false

func _refresh() -> void:
	_apply_mode_visibility()
	_refresh_stats_common()
	if _tab == EQUIP_TAB:
		_refresh_equip_slots()
	elif _is_deck_tab():
		_refresh_deck_mode()
	else:
		_refresh_list()
		_refresh_detail()
	if _picker.visible and _picker_slot >= 0:
		_populate_picker(_picker_slot)

func _refresh_stats_common() -> void:
	var snap: PlayerStatSnapshot = RunState.snapshot()
	var gold := "$%d" % RunState.gold
	_list_gold_label.text = gold
	_equip_gold_label.text = gold
	if _deck_gold_label:
		_deck_gold_label.text = gold
	var cur_hp := RunState.run_hp
	var max_hp := snap.max_hp()
	_equip_hp_label.text = "HP: %d / %d" % [cur_hp, max_hp]
	if _equip_hp_bar:
		_equip_hp_bar.max_value = maxi(1, max_hp)
		_equip_hp_bar.value = clampi(cur_hp, 0, max_hp)
	_fill_equip_stat_row("ATK", snap.attack(),
		snap.base_attack + snap.level_attack, snap.equip_attack, snap.item_attack)
	_fill_equip_stat_row("DEF", snap.defence(),
		snap.base_defence + snap.level_defence, snap.equip_defence, snap.item_defence)
	_fill_equip_stat_row("SPD", int(round(snap.speed())),
		int(round(snap.base_speed + snap.level_speed)),
		int(round(snap.equip_speed)), int(round(snap.item_speed)),
		snap.speed_mult)
	_fill_equip_stat_row("MAXHP", snap.max_hp(),
		snap.base_max_hp + snap.level_max_hp, snap.equip_max_hp, snap.item_max_hp,
		snap.max_hp_mult)
	_fill_equip_stat_row("SHIELD", snap.start_shield,
		0, snap.equip_start_shield, snap.item_start_shield)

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

func _fill_equip_stat_row(key: String, total: int, base_incl_level: int, equip: int,
		item: int, mult: float = 0.0) -> void:
	var row: Dictionary = _equip_stat_rows.get(key, {})
	if row.is_empty():
		return
	(row["total"] as Label).text = str(total)
	(row["base"] as Label).text = str(base_incl_level)
	(row["equip"] as Label).text = _format_equip_value(equip, mult)
	(row["item"] as Label).text = str(item)

func _refresh_equip_slots() -> void:
	for slot in _slot_icons.keys():
		var icon: TextureRect = _slot_icons[slot]
		var silhouette: TextureRect = _slot_silhouettes.get(slot)
		var eq: EquipmentDefinition = RunState.loadout.get_equipped(slot)
		if eq != null:
			icon.texture = IconLookup.for_item_id(eq.id)
			icon.modulate = Color.WHITE
			if silhouette:
				silhouette.visible = false
			# Fixed 2-line label height prevents slot boxes from resizing.
			_slot_labels[slot].text = "%s\n%s" % [EquipmentSlot.display_name(slot), eq.display_name]
		else:
			icon.texture = null
			if silhouette:
				silhouette.visible = true
				silhouette.modulate = Color(0, 0, 0, 0.62)
			_slot_labels[slot].text = "%s\n " % EquipmentSlot.display_name(slot)

func _refresh_list() -> void:
	for c in _list.get_children():
		c.queue_free()
	_row_buttons.clear()
	_row_badge_labels.clear()
	_list_entries.clear()
	var filter: int = TABS[_tab]["filter"]
	var last_group := -999
	var keep_id: StringName = _selected.id if _selected != null else &""
	var keep_cat := _selected.category if _selected != null else -1
	var new_index := -1
	var any := false
	var pending_spells: Array[SpellDefinition] = []
	var pending_frags: Array[FragmentDefinition] = []

	for entry in RunState.list_entries(filter):
		if entry.category == ItemCategory.Kind.ULTIMATE:
			continue
		any = true
		# All tab: spells/fragments render as mini-cards (not list rows).
		if filter < 0 and entry.category == ItemCategory.Kind.SPELL:
			if last_group != entry.category:
				_flush_all_mini_cards(pending_spells, pending_frags)
				pending_spells.clear()
				pending_frags.clear()
				last_group = entry.category
				_list.add_child(_make_group_header(entry.category))
			pending_spells.append(entry.ref as SpellDefinition)
			_list_entries.append(entry)
			_row_buttons.append(null)
			if entry.id == keep_id and entry.category == keep_cat:
				new_index = _list_entries.size() - 1
			continue
		if filter < 0 and entry.category == ItemCategory.Kind.FRAGMENT:
			if last_group != entry.category:
				_flush_all_mini_cards(pending_spells, pending_frags)
				pending_spells.clear()
				pending_frags.clear()
				last_group = entry.category
				_list.add_child(_make_group_header(entry.category))
			pending_frags.append(entry.ref as FragmentDefinition)
			_list_entries.append(entry)
			_row_buttons.append(null)
			if entry.id == keep_id and entry.category == keep_cat:
				new_index = _list_entries.size() - 1
			continue

		_flush_all_mini_cards(pending_spells, pending_frags)
		pending_spells.clear()
		pending_frags.clear()

		if filter < 0 and entry.category != last_group:
			last_group = entry.category
			_list.add_child(_make_group_header(entry.category))
		var row := _make_list_row(entry)
		var idx := _list_entries.size()
		row.pressed.connect(_on_select_index.bind(idx))
		_list.add_child(row)
		_row_buttons.append(row)
		_list_entries.append(entry)
		if entry.id == keep_id and entry.category == keep_cat:
			new_index = idx

	_flush_all_mini_cards(pending_spells, pending_frags)

	if not any:
		var empty := Label.new()
		empty.text = "No items in this category."
		empty.add_theme_font_size_override("font_size", FONT_BODY)
		empty.add_theme_color_override("font_color", Color(0.7, 0.65, 0.55, 0.85))
		_list.add_child(empty)
	_update_deck_footer(filter)
	if new_index >= 0:
		_select_index(new_index, false)
	else:
		_clear_selection()

func _make_group_header(category: int) -> Label:
	var header := Label.new()
	header.text = ItemCategory.display_name(category)
	header.add_theme_font_size_override("font_size", FONT_BODY)
	header.add_theme_color_override("font_color", Color(0.85, 0.78, 0.55, 1))
	return header

func _flush_all_mini_cards(spells: Array[SpellDefinition], frags: Array[FragmentDefinition]) -> void:
	if not spells.is_empty():
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 8)
		flow.add_theme_constant_override("v_separation", 8)
		for spell in _sorted_spells(spells):
			flow.add_child(_make_spell_card(spell, &"all", false))
		_list.add_child(flow)
	if not frags.is_empty():
		var flow_f := HFlowContainer.new()
		flow_f.add_theme_constant_override("h_separation", 8)
		flow_f.add_theme_constant_override("v_separation", 8)
		for frag in _sorted_fragments(frags):
			flow_f.add_child(_make_fragment_card(frag, &"all", false))
		_list.add_child(flow_f)

func _make_list_row(entry: InventoryEntry) -> Button:
	var row := Button.new()
	row.focus_mode = Control.FOCUS_NONE
	row.toggle_mode = true
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.custom_minimum_size = Vector2(0, ROW_MIN_HEIGHT)
	row.clip_text = true

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.14, 0.12, 0.1, 0.55)
	normal.set_corner_radius_all(4)
	normal.content_margin_left = 10
	normal.content_margin_right = 10
	normal.content_margin_top = 6
	normal.content_margin_bottom = 6
	var selected := normal.duplicate() as StyleBoxFlat
	selected.bg_color = Color(0.28, 0.22, 0.12, 0.92)
	selected.border_color = Color(0.95, 0.8, 0.4, 1)
	selected.set_border_width_all(2)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.2, 0.17, 0.12, 0.75)
	row.add_theme_stylebox_override("normal", normal)
	row.add_theme_stylebox_override("hover", hover)
	row.add_theme_stylebox_override("pressed", selected)
	row.add_theme_stylebox_override("focus", selected)

	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(h)

	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(40, 40)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.texture = _icon_for_entry(entry)
	h.add_child(icon)

	var name_lab := Label.new()
	name_lab.text = entry.display_name()
	name_lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lab.add_theme_font_size_override("font_size", FONT_BODY)
	name_lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lab.clip_text = true
	h.add_child(name_lab)

	var badge := Label.new()
	badge.add_theme_font_size_override("font_size", FONT_SMALL)
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.text = _badge_for_entry(entry)
	if badge.text.is_empty():
		badge.visible = false
	else:
		badge.add_theme_color_override("font_color", Color(0.95, 0.82, 0.4, 1))
	h.add_child(badge)
	_row_badge_labels.append(badge)

	var qty := Label.new()
	qty.text = "x%d" % entry.quantity
	qty.add_theme_font_size_override("font_size", FONT_BODY)
	qty.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	qty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	qty.custom_minimum_size = Vector2(48, 0)
	qty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(qty)
	return row

func _badge_for_entry(entry: InventoryEntry) -> String:
	if entry.category == ItemCategory.Kind.EQUIPMENT and RunState.is_equipped(entry.id):
		return "Equipped"
	if entry.category == ItemCategory.Kind.FRAGMENT and RunState.is_in_fragment_deck(entry.id):
		return "Deck"
	if entry.category == ItemCategory.Kind.SPELL and RunState.is_in_spell_deck(entry.id):
		return "Deck"
	return ""

func _update_deck_footer(filter: int) -> void:
	if filter == ItemCategory.Kind.FRAGMENT:
		_deck_footer.visible = true
		_deck_footer.text = "Deck %d / %d" % [
			RunState.fragment_deck_count(), RunConfig.FRAGMENT_DECK_SIZE]
	elif filter == ItemCategory.Kind.SPELL:
		_deck_footer.visible = true
		_deck_footer.text = "Deck %d / %d" % [
			RunState.spell_deck_count(), RunConfig.SPELL_DECK_SIZE]
	else:
		_deck_footer.visible = false

func _icon_for_entry(entry: InventoryEntry) -> Texture2D:
	if entry.ref is ItemDefinition:
		return IconLookup.for_item_id(entry.id)
	if entry.category == ItemCategory.Kind.SPELL:
		return IconLookup.spell()
	if entry.category == ItemCategory.Kind.FRAGMENT:
		return IconLookup.fragment()
	return entry.icon()

func _on_select_index(index: int) -> void:
	_select_index(index, true)

func _select_index(index: int, scroll: bool) -> void:
	if index < 0 or index >= _list_entries.size():
		_clear_selection()
		return
	_selected_index = index
	_selected = _list_entries[index]
	for i in _row_buttons.size():
		var row = _row_buttons[i]
		if row != null and is_instance_valid(row):
			row.button_pressed = i == index
	if scroll and index < _row_buttons.size():
		var focus_row = _row_buttons[index]
		if focus_row != null and is_instance_valid(focus_row):
			_list_scroll.ensure_control_visible(focus_row)
	_refresh_detail()

func _clear_selection() -> void:
	_selected = null
	_selected_index = -1
	for b in _row_buttons:
		if b != null and is_instance_valid(b):
			b.button_pressed = false
	_refresh_detail()

func _refresh_detail() -> void:
	if _tab == EQUIP_TAB:
		if _detail_panel:
			_detail_panel.visible = false
		return
	var has := _selected != null and _selected_index >= 0 \
			and _selected_index < _list_entries.size()
	_detail_shape_host.visible = false
	_detail_hint.visible = false
	_use_btn.visible = false
	_equip_btn.visible = false
	_deck_btn.visible = false
	_action_bar.visible = false
	_clear_shape_host()
	if not has:
		_detail_panel.visible = false
		return

	_detail_panel.visible = true
	_detail_title.visible = true
	_detail_icon.visible = true
	_detail_blurb.visible = true
	_detail_title.text = _selected.display_name()
	_detail_icon.texture = _icon_for_entry(_selected)
	_detail_blurb.text = _detail_text(_selected)
	_populate_shape_preview(_selected)
	# Prefer shape in the short strip; hide icon when a grid is shown.
	if _detail_shape_host.visible:
		_detail_icon.visible = false

	var use_err := PreBattleUse.can_use(_selected, RunState)
	var show_use := PreBattleUse.is_usable_kind(_selected) and use_err.is_empty()
	_use_btn.visible = show_use
	_detail_hint.visible = use_err != "" and use_err != "—"
	_detail_hint.text = use_err if _detail_hint.visible else ""

	var show_equip := _selected.category == ItemCategory.Kind.EQUIPMENT \
			and _selected.ref is EquipmentDefinition
	_equip_btn.visible = show_equip
	if show_equip:
		_equip_btn.text = "Unequip" if RunState.is_equipped(_selected.id) else "Equip"

	var show_deck := _selected.category == ItemCategory.Kind.FRAGMENT \
			or _selected.category == ItemCategory.Kind.SPELL
	_deck_btn.visible = show_deck
	if _selected.category == ItemCategory.Kind.FRAGMENT:
		if RunState.is_in_fragment_deck(_selected.id):
			_deck_btn.text = "In Deck — Remove"
		else:
			_deck_btn.text = "Add to Deck"
	elif _selected.category == ItemCategory.Kind.SPELL:
		if RunState.is_in_spell_deck(_selected.id):
			_deck_btn.text = "In Deck — Remove"
		else:
			_deck_btn.text = "Add to Deck"
	_action_bar.visible = show_use or show_equip or show_deck

func _on_owned_filter_changed(element: int) -> void:
	_owned_element_filter = element
	_refresh_deck_mode()

func _on_deck_filter_changed(element: int) -> void:
	_deck_element_filter = element
	_refresh_deck_mode()

func _refresh_deck_mode() -> void:
	if _deck_zone == null or _owned_zone == null:
		return
	_deck_zone.clear_cards()
	_owned_zone.clear_cards()
	_deck_zone.set_hint("")
	_owned_zone.set_hint("")
	var is_spell := _tab == SPELL_TAB
	if is_spell:
		var deck_spells := _sorted_spells(RunState.spell_deck())
		for spell in deck_spells:
			if _deck_element_filter >= 0 and spell.primary_element() != _deck_element_filter:
				continue
			_deck_zone.add_card(_make_spell_card(spell, &"deck", true))
		var empty := RunConfig.SPELL_DECK_SIZE - RunState.spell_deck_count()
		if empty > 0:
			_deck_zone.add_empty_slots(empty)
		var owned_spells: Array[SpellDefinition] = []
		for entry in RunState.list_entries(ItemCategory.Kind.SPELL):
			var spell := entry.ref as SpellDefinition
			if spell == null:
				continue
			if RunState.is_in_spell_deck(spell.id):
				continue
			if _owned_element_filter >= 0 and spell.primary_element() != _owned_element_filter:
				continue
			owned_spells.append(spell)
		owned_spells = _sorted_spells(owned_spells)
		for spell in owned_spells:
			_owned_zone.add_card(_make_spell_card(spell, &"owned", true))
		_deck_zone.set_count_text("%d / %d" % [
			RunState.spell_deck_count(), RunConfig.SPELL_DECK_SIZE])
		_owned_zone.set_count_text("%d" % owned_spells.size())
		_deck_zone.set_title("Deck")
		_owned_zone.set_title("Owned Spells")
	else:
		var deck_frags := _sorted_fragments(RunState.fragment_deck_defs())
		for frag in deck_frags:
			if _deck_element_filter >= 0 \
					and _fragment_primary_element(frag) != _deck_element_filter:
				continue
			_deck_zone.add_card(_make_fragment_card(frag, &"deck", true))
		var empty_f := RunConfig.FRAGMENT_DECK_SIZE - RunState.fragment_deck_count()
		if empty_f > 0:
			_deck_zone.add_empty_slots(empty_f)
		var owned_frags: Array[FragmentDefinition] = []
		for frag in RunState.fragment_bag():
			if RunState.is_in_fragment_deck(frag.id):
				continue
			if _owned_element_filter >= 0 \
					and _fragment_primary_element(frag) != _owned_element_filter:
				continue
			owned_frags.append(frag)
		owned_frags = _sorted_fragments(owned_frags)
		for frag in owned_frags:
			_owned_zone.add_card(_make_fragment_card(frag, &"owned", true))
		_deck_zone.set_count_text("%d / %d" % [
			RunState.fragment_deck_count(), RunConfig.FRAGMENT_DECK_SIZE])
		_owned_zone.set_count_text("%d" % owned_frags.size())
		_deck_zone.set_title("Deck")
		_owned_zone.set_title("Owned Fragments")

func _make_spell_card(spell: SpellDefinition, zone: StringName,
		draggable: bool) -> DeckItemCard:
	var card := DeckItemCard.new()
	var cells: Array[Vector2i] = []
	var elements: Array[int] = []
	var el := spell.primary_element()
	if spell.pattern != null:
		cells.assign(spell.pattern.cells)
		for _i in cells.size():
			elements.append(el)
	var tier := DeckItemCard.tier_from_cell_count(cells.size())
	card.setup(spell.id, &"spell", zone, spell.display_name, cells, elements,
			el, tier, draggable)
	if draggable:
		card.toggle_requested.connect(_on_card_toggle_requested)
	else:
		card.selected.connect(_on_all_card_selected)
	return card

func _make_fragment_card(frag: FragmentDefinition, zone: StringName,
		draggable: bool) -> DeckItemCard:
	var card := DeckItemCard.new()
	var cells: Array[Vector2i] = []
	var elements: Array[int] = []
	var el := _fragment_primary_element(frag)
	if frag.fragment != null:
		cells.assign(frag.fragment.cells)
		elements.assign(frag.fragment.elements)
	var tier := DeckItemCard.tier_from_cell_count(cells.size())
	card.setup(frag.id, &"fragment", zone, frag.display_name, cells, elements,
			el, tier, draggable)
	if draggable:
		card.toggle_requested.connect(_on_card_toggle_requested)
	else:
		card.selected.connect(_on_all_card_selected)
	return card

func _on_card_toggle_requested(kind: StringName, id: StringName, from_zone: StringName) -> void:
	# Toggle toward the other pane.
	var to_zone: StringName = &"owned" if from_zone == &"deck" else &"deck"
	_on_deck_card_dropped(kind, id, from_zone, to_zone)

func _on_all_card_selected(kind: StringName, id: StringName) -> void:
	for i in _list_entries.size():
		var e := _list_entries[i]
		if e.id != id:
			continue
		if kind == &"spell" and e.category != ItemCategory.Kind.SPELL:
			continue
		if kind == &"fragment" and e.category != ItemCategory.Kind.FRAGMENT:
			continue
		_select_index(i, true)
		return

func _sorted_spells(spells: Array[SpellDefinition]) -> Array[SpellDefinition]:
	var out := spells.duplicate()
	out.sort_custom(func(a: SpellDefinition, b: SpellDefinition) -> bool:
		var ea := a.primary_element()
		var eb := b.primary_element()
		if ea != eb:
			return ea < eb
		var la := a.pattern.cells.size() if a.pattern != null else 0
		var lb := b.pattern.cells.size() if b.pattern != null else 0
		if la != lb:
			return la < lb
		# Same element + level: newest acquisition first.
		var sa := RunState.spell_acquired_at(a.id)
		var sb := RunState.spell_acquired_at(b.id)
		if sa != sb:
			return sa > sb
		return a.display_name < b.display_name)
	return out

func _sorted_fragments(frags: Array[FragmentDefinition]) -> Array[FragmentDefinition]:
	var out := frags.duplicate()
	out.sort_custom(func(a: FragmentDefinition, b: FragmentDefinition) -> bool:
		var ea := _fragment_primary_element(a)
		var eb := _fragment_primary_element(b)
		if ea != eb:
			return ea < eb
		var la := a.fragment.cells.size() if a.fragment != null else 0
		var lb := b.fragment.cells.size() if b.fragment != null else 0
		if la != lb:
			return la < lb
		# Same element + level: newest acquisition first.
		var sa := RunState.fragment_acquired_at(a.id)
		var sb := RunState.fragment_acquired_at(b.id)
		if sa != sb:
			return sa > sb
		return a.display_name < b.display_name)
	return out

func _fragment_primary_element(frag: FragmentDefinition) -> int:
	if frag.fragment == null or frag.fragment.elements.is_empty():
		return Elements.Element.NONE
	var counts: Dictionary = {}
	for e in frag.fragment.elements:
		counts[e] = int(counts.get(e, 0)) + 1
	var best := frag.fragment.elements[0]
	var best_n := 0
	for e in counts.keys():
		var n: int = int(counts[e])
		if n > best_n or (n == best_n and int(e) < int(best)):
			best = int(e)
			best_n = n
	return best

func _on_deck_card_dropped(kind: StringName, id: StringName, from_zone: StringName,
		to_zone: StringName) -> void:
	if from_zone == to_zone:
		return
	var err := ""
	if kind == &"spell":
		if to_zone == &"deck":
			err = RunState.add_to_spell_deck(id)
		else:
			err = RunState.remove_from_spell_deck(id)
	elif kind == &"fragment":
		if to_zone == &"deck":
			err = RunState.add_to_fragment_deck(id)
		else:
			err = RunState.remove_from_fragment_deck(id)
	else:
		return
	if err != "":
		_deck_zone.set_hint(err if to_zone == &"deck" else "")
		_owned_zone.set_hint(err if to_zone == &"owned" else "")
		return
	# RunState.changed refreshes; keep an immediate refresh if signal is delayed.
	_refresh_deck_mode()

func _detail_text(entry: InventoryEntry) -> String:
	if entry.ref is EquipmentDefinition:
		return (entry.ref as EquipmentDefinition).ui_detail_text()
	if entry.ref is ItemDefinition:
		return (entry.ref as ItemDefinition).description.strip_edges()
	if entry.ref is FragmentDefinition:
		return (entry.ref as FragmentDefinition).description.strip_edges()
	if entry.ref is SpellDefinition:
		# Inventory omits base damage; battle UI still shows projected DMG.
		var spell := entry.ref as SpellDefinition
		var parts: Array[String] = [spell.requirement_text()]
		var fx: Array[String] = []
		for e in spell.effects:
			fx.append(e.describe())
		if not fx.is_empty():
			parts.append(", ".join(fx))
		return " · ".join(parts)
	return entry.description().strip_edges()

func _clear_shape_host() -> void:
	for c in _detail_shape_host.get_children():
		c.queue_free()

func _populate_shape_preview(entry: InventoryEntry) -> void:
	_clear_shape_host()
	var cells: Array[Vector2i] = []
	var elements: Array[int] = []
	if entry.ref is FragmentDefinition:
		var frag := (entry.ref as FragmentDefinition).fragment
		if frag == null or frag.cells.is_empty():
			_detail_shape_host.visible = false
			return
		cells.assign(frag.cells)
		elements.assign(frag.elements)
	elif entry.ref is SpellDefinition:
		var spell := entry.ref as SpellDefinition
		if spell.pattern == null or spell.pattern.cells.is_empty():
			_detail_shape_host.visible = false
			return
		cells.assign(spell.pattern.cells)
		var el := spell.primary_element()
		for _i in cells.size():
			elements.append(el)
	else:
		_detail_shape_host.visible = false
		return

	var max_x := 0
	var max_y := 0
	for c in cells:
		max_x = maxi(max_x, c.x)
		max_y = maxi(max_y, c.y)

	var lookup: Dictionary = {}
	for i in cells.size():
		lookup[cells[i]] = elements[i] if i < elements.size() else Elements.Element.NONE

	for y in max_y + 1:
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", SHAPE_GAP)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for x in max_x + 1:
			var cell := ColorRect.new()
			cell.custom_minimum_size = Vector2(SHAPE_CELL, SHAPE_CELL)
			cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var key := Vector2i(x, y)
			if lookup.has(key):
				var e: int = int(lookup[key])
				var tex: Texture2D = Elements.texture_of(e)
				if tex != null:
					cell.color = Color(0, 0, 0, 0)
					var tile := TextureRect.new()
					tile.set_anchors_preset(Control.PRESET_FULL_RECT)
					tile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
					tile.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
					tile.texture = tex
					tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
					cell.add_child(tile)
				else:
					cell.color = Elements.color_of(e)
			else:
				cell.color = Color(0.2, 0.18, 0.15, 0.35)
			row.add_child(cell)
		_detail_shape_host.add_child(row)
	_detail_shape_host.visible = true

func _on_slot_pressed(slot: int) -> void:
	_picker_slot = slot
	_populate_picker(slot)
	_picker_dim.visible = true
	_picker.visible = true

func _populate_picker(slot: int) -> void:
	_picker_title.text = EquipmentSlot.display_name(slot)
	for c in _picker_list.get_children():
		c.queue_free()

	var any := false
	var before := RunState.snapshot()
	for entry in RunState.list_entries(ItemCategory.Kind.EQUIPMENT):
		var eq := entry.ref as EquipmentDefinition
		if eq == null or eq.slot != slot:
			continue
		any = true
		var equipped := RunState.is_equipped(entry.id)
		var after_lo := _copy_loadout()
		if equipped:
			after_lo.unequip(slot)
		else:
			after_lo.equip(eq)
		var after := _snapshot_with_loadout(after_lo)

		var block := VBoxContainer.new()
		block.add_theme_constant_override("separation", 2)
		_picker_list.add_child(block)

		var row := Button.new()
		row.focus_mode = Control.FOCUS_NONE
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.custom_minimum_size = Vector2(0, ROW_MIN_HEIGHT)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.add_theme_font_size_override("font_size", FONT_BODY)
		row.add_theme_constant_override("icon_max_width", 48)
		var mark := "  [Equipped]" if equipped else ""
		row.text = "%s%s" % [entry.display_name(), mark]
		row.icon = IconLookup.for_item_id(entry.id)
		row.pressed.connect(_on_picker_equip.bind(entry.id, slot))
		block.add_child(row)

		# Exact stats/effects this item provides (not live loadout deltas).
		var provided := _equipment_provided_text(eq)
		if not provided.is_empty():
			var stats_lab := Label.new()
			stats_lab.text = provided
			stats_lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			stats_lab.add_theme_font_size_override("font_size", FONT_SMALL)
			stats_lab.add_theme_color_override("font_color", Color(0.82, 0.78, 0.7, 1))
			block.add_child(stats_lab)

		# Live change vs current loadout — one colored label per changed stat.
		var delta_row := _make_delta_stat_row(before, after)
		if delta_row != null:
			block.add_child(delta_row)
	if not any:
		var empty := Label.new()
		empty.text = "(no gear for this slot)"
		_picker_list.add_child(empty)

func _equipment_provided_text(eq: EquipmentDefinition) -> String:
	var bits: Array[String] = []
	bits.append_array(eq.ui_stat_bits())
	bits.append_array(eq.ui_effect_bits())
	return ", ".join(bits)

func _copy_loadout() -> EquipmentLoadout:
	var lo := EquipmentLoadout.new()
	for item in RunState.loadout.all_equipped():
		lo.equip(item)
	return lo

func _snapshot_with_loadout(lo: EquipmentLoadout) -> PlayerStatSnapshot:
	return StatCalculator.build_snapshot(
		RunState.base_player(), lo, RunState.pending, RunState.level_bonuses(),
		RunState.player_level, RunState.perm_start_shield)

func _make_delta_stat_row(before: PlayerStatSnapshot, after: PlayerStatSnapshot) -> Control:
	var deltas: Array[Dictionary] = []
	var da := after.attack() - before.attack()
	var dd := after.defence() - before.defence()
	var ds := after.speed() - before.speed()
	var dh := after.max_hp() - before.max_hp()
	if da != 0:
		deltas.append({"text": "ATK %+d" % da, "v": float(da)})
	if dd != 0:
		deltas.append({"text": "DEF %+d" % dd, "v": float(dd)})
	if not is_zero_approx(ds):
		deltas.append({"text": "SPD %+.0f" % ds, "v": ds})
	if dh != 0:
		deltas.append({"text": "MAX HP %+d" % dh, "v": float(dh)})
	if deltas.is_empty():
		return null
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	for d in deltas:
		var lab := Label.new()
		lab.text = str(d["text"])
		lab.add_theme_font_size_override("font_size", FONT_SMALL)
		var v: float = float(d["v"])
		if v > 0.0:
			lab.add_theme_color_override("font_color", Color(0.45, 0.85, 0.5, 1))
		elif v < 0.0:
			lab.add_theme_color_override("font_color", Color(0.95, 0.55, 0.4, 1))
		row.add_child(lab)
	return row

func _on_picker_equip(id: StringName, slot: int) -> void:
	if RunState.is_equipped(id):
		RunState.unequip_slot(slot)
	else:
		RunState.equip_item(id)
	_close_picker()
	_refresh()

func _close_picker() -> void:
	_picker.visible = false
	_picker_dim.visible = false
	_picker_slot = -1

func _on_use() -> void:
	if _selected == null:
		return
	var used_id := _selected.id
	var used_cat := _selected.category
	var err := PreBattleUse.use(_selected, RunState)
	if not err.is_empty():
		_detail_hint.visible = true
		_detail_hint.text = err
		return
	_refresh()
	if _selected != null and _selected.id == used_id and _selected.category == used_cat:
		_refresh_detail()

func _on_equip_toggle() -> void:
	if _selected == null or _selected.category != ItemCategory.Kind.EQUIPMENT:
		return
	var eq := _selected.ref as EquipmentDefinition
	if eq == null:
		return
	var keep_id := _selected.id
	var err := ""
	if RunState.is_equipped(keep_id):
		err = RunState.unequip_slot(eq.slot)
	else:
		err = RunState.equip_item(keep_id)
	if not err.is_empty():
		_detail_hint.visible = true
		_detail_hint.text = err
		return
	_refresh()
	# Reselect so the Equip/Unequip label updates.
	for i in _list_entries.size():
		if _list_entries[i].id == keep_id \
				and _list_entries[i].category == ItemCategory.Kind.EQUIPMENT:
			_select_index(i, false)
			return

func _on_deck() -> void:
	if _selected == null:
		return
	var err := ""
	if _selected.category == ItemCategory.Kind.FRAGMENT:
		if RunState.is_in_fragment_deck(_selected.id):
			err = RunState.remove_from_fragment_deck(_selected.id)
		else:
			err = RunState.add_to_fragment_deck(_selected.id)
	elif _selected.category == ItemCategory.Kind.SPELL:
		if RunState.is_in_spell_deck(_selected.id):
			err = RunState.remove_from_spell_deck(_selected.id)
		else:
			err = RunState.add_to_spell_deck(_selected.id)
	else:
		return
	if not err.is_empty():
		_detail_hint.visible = true
		_detail_hint.text = err
		return
	_refresh()

func _unhandled_input(event: InputEvent) -> void:
	if not visible or _animating:
		return
	if _picker.visible:
		if event.is_action_pressed("ui_cancel"):
			_close_picker()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
		return
	if _tab == EQUIP_TAB or _is_deck_tab():
		return
	if event.is_action_pressed("ui_up") or (event is InputEventKey and event.pressed \
			and not event.echo and event.keycode == KEY_UP):
		_move_selection(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_down") or (event is InputEventKey and event.pressed \
			and not event.echo and event.keycode == KEY_DOWN):
		_move_selection(1)
		get_viewport().set_input_as_handled()

func _move_selection(delta: int) -> void:
	if _list_entries.is_empty():
		return
	if _selected_index < 0:
		_select_index(_list_entries.size() - 1 if delta < 0 else 0, true)
		return
	var next := clampi(_selected_index + delta, 0, _list_entries.size() - 1)
	_select_index(next, true)
