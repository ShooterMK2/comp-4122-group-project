class_name DeckItemCard
extends PanelContainer
# Inventory card: name + level on top, elemental shape below.
# All cards share one fixed size (fits max 7x7 shapes) so I / II / III align in the flow.
# Smaller shapes are centered inside the shared shape area.

signal toggle_requested(kind: StringName, id: StringName, from_zone: StringName)
signal selected(kind: StringName, id: StringName)

const MAX_SHAPE := 7
const SHAPE_CELL := 16
const SHAPE_GAP := 2
const CARD_MARGIN := 6
const HEADER_H := 22
const BODY_SEP := 4
const FONT_NAME := 14
const FONT_LEVEL := 12
const GHOST_BORDER := Color(0.45, 0.4, 0.32, 0.55)

# Shared footprint: 7 cells + gaps, plus margins / header.
const SHAPE_AREA := MAX_SHAPE * SHAPE_CELL + (MAX_SHAPE - 1) * SHAPE_GAP  # 124
const CARD_SIZE := Vector2(
	SHAPE_AREA + CARD_MARGIN * 2,
	SHAPE_AREA + CARD_MARGIN * 2 + HEADER_H + BODY_SEP)

var item_id: StringName = &""
var item_kind: StringName = &""  # &"spell" | &"fragment"
var zone: StringName = &""  # &"deck" | &"owned" | &"all"
var primary_element: int = Elements.Element.NONE
var level_tier: int = 1  # 1..3 => I/II/III
var interactive_drag := true
var is_ghost := false
var drop_forward_zone: DeckDropZone = null

var _name_label: Label
var _level_label: Label
var _shape_host: VBoxContainer
var _click_ms := 0

func _ready() -> void:
	custom_minimum_size = CARD_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_ARROW if is_ghost \
			else (Control.CURSOR_MOVE if interactive_drag else Control.CURSOR_POINTING_HAND)
	_ignore_descendants(self)
	_apply_chrome()

static func level_roman(tier: int) -> String:
	match clampi(tier, 1, 3):
		1:
			return "I"
		2:
			return "II"
		_:
			return "III"

static func tier_from_cell_count(n: int) -> int:
	# Spell levels are 3 / 5 / 8 tiles; fragments use the same bands.
	if n >= 8:
		return 3
	if n >= 5:
		return 2
	return 1

func setup(p_id: StringName, p_kind: StringName, p_zone: StringName,
		display_name: String, cells: Array[Vector2i], elements: Array[int],
		p_element: int, p_tier: int, p_drag: bool = true) -> void:
	item_id = p_id
	item_kind = p_kind
	zone = p_zone
	primary_element = p_element
	level_tier = clampi(p_tier, 1, 3)
	interactive_drag = p_drag
	is_ghost = false
	if _name_label == null:
		_build()
	_name_label.text = display_name
	_level_label.text = level_roman(level_tier)
	_fill_shape(cells, elements)
	_apply_chrome()
	_ignore_descendants(self)

func setup_ghost() -> void:
	item_id = &""
	item_kind = &""
	zone = &"deck"
	interactive_drag = false
	is_ghost = true
	primary_element = Elements.Element.NONE
	if _name_label == null:
		_build()
	_name_label.text = ""
	_level_label.text = ""
	_fill_shape([], [])
	_apply_chrome()
	_ignore_descendants(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _build() -> void:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", CARD_MARGIN)
	margin.add_theme_constant_override("margin_top", CARD_MARGIN)
	margin.add_theme_constant_override("margin_right", CARD_MARGIN)
	margin.add_theme_constant_override("margin_bottom", CARD_MARGIN)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", BODY_SEP)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(col)

	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(head)
	_name_label = Label.new()
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_label.clip_text = true
	_name_label.add_theme_font_size_override("font_size", FONT_NAME)
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(_name_label)
	_level_label = Label.new()
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_level_label.add_theme_font_size_override("font_size", FONT_LEVEL)
	_level_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(_level_label)

	_shape_host = VBoxContainer.new()
	_shape_host.alignment = BoxContainer.ALIGNMENT_CENTER
	_shape_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shape_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_shape_host.custom_minimum_size = Vector2(SHAPE_AREA, SHAPE_AREA)
	_shape_host.add_theme_constant_override("separation", SHAPE_GAP)
	_shape_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_shape_host)

func _apply_chrome() -> void:
	var style := StyleBoxFlat.new()
	if is_ghost:
		style.bg_color = Color(0.1, 0.09, 0.08, 0.35)
		style.border_color = GHOST_BORDER
		style.set_border_width_all(2)
		style.set_corner_radius_all(6)
		add_theme_stylebox_override("panel", style)
		return
	var accent := Elements.color_of(primary_element)
	style.bg_color = Color(0.14, 0.12, 0.1, 0.92).lerp(accent, 0.12)
	style.border_color = accent.lerp(Color(0.95, 0.9, 0.75, 1), 0.25)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	add_theme_stylebox_override("panel", style)
	if _name_label:
		_name_label.add_theme_color_override("font_color", accent.lerp(Color.WHITE, 0.35))
	if _level_label:
		_level_label.add_theme_color_override("font_color", accent.lerp(Color(1, 1, 1, 0.85), 0.4))

func _fill_shape(cells: Array[Vector2i], elements: Array[int]) -> void:
	for c in _shape_host.get_children():
		c.queue_free()
	custom_minimum_size = CARD_SIZE
	if cells.is_empty():
		return
	var max_x := 0
	var max_y := 0
	for cell in cells:
		max_x = maxi(max_x, cell.x)
		max_y = maxi(max_y, cell.y)
	var cols := max_x + 1
	var rows := max_y + 1
	var lookup: Dictionary = {}
	for i in cells.size():
		lookup[cells[i]] = elements[i] if i < elements.size() else Elements.Element.NONE
	# Center smaller shapes inside the shared MAX_SHAPE canvas.
	var draw_cols := mini(cols, MAX_SHAPE)
	var draw_rows := mini(rows, MAX_SHAPE)
	var pad_x := (MAX_SHAPE - draw_cols) / 2
	var pad_y := (MAX_SHAPE - draw_rows) / 2
	for y in MAX_SHAPE:
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", SHAPE_GAP)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.custom_minimum_size = Vector2(SHAPE_AREA, SHAPE_CELL)
		for x in MAX_SHAPE:
			var local := Vector2i(x - pad_x, y - pad_y)
			var rect := ColorRect.new()
			rect.custom_minimum_size = Vector2(SHAPE_CELL, SHAPE_CELL)
			rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if local.x >= 0 and local.y >= 0 and local.x < draw_cols and local.y < draw_rows \
					and lookup.has(local):
				var e: int = int(lookup[local])
				var tex: Texture2D = Elements.texture_of(e)
				if tex != null:
					rect.color = Color(0, 0, 0, 0)
					var tile := TextureRect.new()
					tile.set_anchors_preset(Control.PRESET_FULL_RECT)
					tile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
					tile.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
					tile.texture = tex
					tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
					rect.add_child(tile)
				else:
					rect.color = Elements.color_of(e)
			else:
				rect.color = Color(0, 0, 0, 0)
			row.add_child(rect)
		_shape_host.add_child(row)


func _ignore_descendants(n: Node) -> void:
	for c in n.get_children():
		if c is Control and c != self:
			(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ignore_descendants(c)

func _get_drag_data(_at_position: Vector2) -> Variant:
	if is_ghost or not interactive_drag:
		return null
	var preview := duplicate() as Control
	preview.modulate.a = 0.85
	preview.custom_minimum_size = CARD_SIZE
	set_drag_preview(preview)
	return {
		"kind": item_kind,
		"id": item_id,
		"from": zone,
	}

func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	if drop_forward_zone == null:
		return false
	return drop_forward_zone._can_drop_data(at_position, data)

func _drop_data(at_position: Vector2, data: Variant) -> void:
	if drop_forward_zone == null:
		return
	drop_forward_zone._drop_data(at_position, data)

func _gui_input(event: InputEvent) -> void:
	if is_ghost:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			if interactive_drag:
				toggle_requested.emit(item_kind, item_id, zone)
			accept_event()
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			var now := Time.get_ticks_msec()
			if now - _click_ms <= 280:
				if interactive_drag:
					toggle_requested.emit(item_kind, item_id, zone)
				else:
					selected.emit(item_kind, item_id)
				_click_ms = 0
				accept_event()
			else:
				_click_ms = now
				if not interactive_drag:
					selected.emit(item_kind, item_id)
