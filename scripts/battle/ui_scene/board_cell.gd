class_name BoardCell
extends Button
# One board cell. Shows a tile, an outline, and accepts fragment drops.

var anchor := Vector2i.ZERO
var can_drop_cb := Callable()
var drop_cb := Callable()

@onready var _special_overlay: Label = %SpecialOverlay

var _badge: Control
var _corner: TextureRect
var _lock_veil: ColorRect
var _lock_label: Label
var _badge_kind := 0          # 0 none, 1 up, 2 down, 3 plus
var _ghost := false

func _ready() -> void:
	_special_overlay.visible = false
	_corner = TextureRect.new()
	_corner.name = "SpecialCorner"
	_corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_corner.z_index = 11
	_corner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_corner.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_corner.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_corner.visible = false
	add_child(_corner)
	_corner.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_corner.offset_left = 1.0
	_corner.offset_top = -15.0
	_corner.offset_right = 15.0
	_corner.offset_bottom = -1.0
	_badge = Control.new()
	_badge.name = "SpecialBadge"
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.z_index = 12
	_badge.visible = false
	_badge.draw.connect(_draw_badge)
	add_child(_badge)
	_badge.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_badge.offset_left = -13.0
	_badge.offset_top = -13.0
	_badge.offset_right = -1.0
	_badge.offset_bottom = -1.0
	_lock_veil = ColorRect.new()
	_lock_veil.name = "LockVeil"
	_lock_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lock_veil.color = Color(0.85, 0.12, 0.10, 0.45)
	_lock_veil.z_index = 17
	_lock_veil.visible = false
	add_child(_lock_veil)
	_lock_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lock_label = Label.new()
	_lock_label.name = "LockMark"
	_lock_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lock_label.text = "L"
	_lock_label.z_index = 18
	_lock_label.visible = false
	_lock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lock_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lock_label.add_theme_font_size_override("font_size", 16)
	_lock_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.95))
	_lock_label.add_theme_color_override("font_outline_color", Color(0.35, 0.0, 0.0, 0.95))
	_lock_label.add_theme_constant_override("outline_size", 2)
	add_child(_lock_label)
	_lock_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func show_tile(element: int, ghost: bool) -> void:
	_ghost = ghost
	if CastingBoardModel.is_special_value(element):
		_show_special_fill(element)
		_corner.visible = false
		return
	_set_badge(0)
	var tex: Texture2D = Elements.texture_of(element)
	icon = tex
	if tex != null:
		text = ""
		self_modulate = Color(0.45, 0.45, 0.45) if ghost else Color.WHITE
	else:
		text = Elements.letter_of(element)
		if ghost:
			self_modulate = Color(0.35, 0.35, 0.35)
		elif element == CastingBoardModel.EMPTY:
			self_modulate = Color(0.25, 0.25, 0.25)
		else:
			self_modulate = Elements.color_of(element)

func _show_special_fill(tile: int) -> void:
	var tex := BattleIcons.special_tile(tile)
	icon = tex
	text = "" if tex != null else _special_fallback(tile)
	self_modulate = Color(1, 1, 1, 0.55) if _ghost else Color.WHITE
	_set_badge(0)

func _special_fallback(tile: int) -> String:
	if CastingBoardModel.is_heal(tile):
		return "+"
	return ["A", "D", "S"][CastingBoardModel.special_stat(tile)]

func set_tint(color: Color) -> void:
	self_modulate = color

func set_locked(on: bool) -> void:
	if _lock_veil == null:
		return
	_lock_veil.visible = on
	_lock_label.visible = on

func set_special_overlay(tile: int) -> void:
	if _corner == null:
		return
	if tile == CastingBoardModel.EMPTY or not CastingBoardModel.is_special_value(tile):
		_corner.visible = false
		return
	var tex := BattleIcons.special_tile(tile)
	_corner.texture = tex
	_corner.visible = tex != null
	_corner.modulate.a = 0.55 if _ghost else 1.0
	_set_badge(0)

func _set_badge(kind: int) -> void:
	_badge_kind = kind
	if _badge == null:
		return
	_badge.visible = kind != 0
	_badge.modulate.a = 0.55 if _ghost else 1.0
	_badge.queue_redraw()

func _draw_badge() -> void:
	if _badge == null or _badge_kind == 0:
		return
	var s := _badge.size
	_badge.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.55))
	var c := s * 0.5
	if _badge_kind == 3:
		var plus := Color(0.45, 1.0, 0.55)
		_badge.draw_line(c + Vector2(-3.5, 0), c + Vector2(3.5, 0), plus, 2.0)
		_badge.draw_line(c + Vector2(0, -3.5), c + Vector2(0, 3.5), plus, 2.0)
		return
	var up := _badge_kind == 1
	var col := Color(0.35, 0.95, 0.45) if up else Color(0.95, 0.32, 0.28)
	if up:
		_badge.draw_colored_polygon(PackedVector2Array([
			Vector2(c.x, 2.0), Vector2(c.x - 4.0, s.y - 2.0), Vector2(c.x + 4.0, s.y - 2.0),
		]), col)
	else:
		_badge.draw_colored_polygon(PackedVector2Array([
			Vector2(c.x - 4.0, 2.0), Vector2(c.x + 4.0, 2.0), Vector2(c.x, s.y - 2.0),
		]), col)

func clear_outline() -> void:
	for style_name in ["normal", "hover", "pressed", "focus"]:
		remove_theme_stylebox_override(style_name)

func set_outline(color: Color, sides: Array) -> void:
	var sb := StyleBoxFlat.new()       # a style resource, not a UI node
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = color
	for s in sides:
		sb.set_border_width(s, 3)      # TUNABLE: outline thickness
	for style_name in ["normal", "hover", "pressed", "focus"]:
		add_theme_stylebox_override(style_name, sb)

func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if not can_drop_cb.is_valid():
		return false
	return bool(can_drop_cb.call(anchor, data))

func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if drop_cb.is_valid():
		drop_cb.call(anchor, data)
