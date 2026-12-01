class_name TerrainDisplay
extends PanelContainer
# Primary and secondary terrain portraits. Hover rows are ATK, then DEF, then SPD.
# Attacks are ordered by element. Matching buffs stack, and the number is that stack.

const ICON_DIR := "res://assets/icons/terrain/"
const FALLBACK_COLOR := Color(0.3, 0.45, 0.3)
const CHIP_SCENE := preload("res://scenes/battle/ui/terrain_chip.tscn")

static var _portraits: Dictionary = {}

@onready var _chip: HoverIcon = %TerrainChip

var _secondary: HoverIcon
var _terrain: TerrainDefinition


func _ready() -> void:
	_fit_panel()
	var title := get_node_or_null("HBoxContainer/Label")
	if title is CanvasItem:
		(title as CanvasItem).visible = false
	var holder := Control.new()
	holder.name = "TerrainStack"
	holder.custom_minimum_size = _chip.custom_minimum_size
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := _chip.get_parent()
	var chip_index := _chip.get_index()
	row.remove_child(_chip)
	row.add_child(holder)
	row.move_child(holder, chip_index)
	holder.add_child(_chip)
	_chip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_secondary = CHIP_SCENE.instantiate() as HoverIcon
	_secondary.name = "SecondaryChip"
	_secondary.custom_minimum_size = Vector2(22, 22)
	_secondary.z_index = 3
	_secondary.visible = false
	holder.add_child(_secondary)
	_secondary.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_secondary.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_secondary.offset_left = -23.0
	_secondary.offset_top = -23.0
	_secondary.offset_right = -1.0
	_secondary.offset_bottom = -1.0
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = "Terrain"


func _fit_panel() -> void:
	var style := get_theme_stylebox("panel")
	if style == null:
		return
	var plate := style.duplicate() as StyleBox
	plate.content_margin_left = 1
	plate.content_margin_top = 1
	plate.content_margin_right = 1
	plate.content_margin_bottom = 1
	add_theme_stylebox_override("panel", plate)


func show_terrain(terrain: TerrainDefinition) -> void:
	_terrain = terrain
	if _secondary == null:
		return
	var primary_name := terrain.primary_id if not terrain.primary_id.is_empty() else terrain.display_name
	var secondary_name := terrain.secondary_id
	_chip.show_art(_icon_for(primary_name), primary_name.left(1), FALLBACK_COLOR)
	_chip.tooltip_text = ""
	var has_secondary := not secondary_name.is_empty()
	_secondary.visible = has_secondary
	if has_secondary:
		_secondary.show_art(_icon_for(secondary_name), secondary_name.left(1), FALLBACK_COLOR)
		_secondary.tooltip_text = ""
	tooltip_text = terrain.display_name if not terrain.display_name.is_empty() else "Terrain"


func _make_custom_tooltip(_for_text: String) -> Object:
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	margin.add_child(box)
	if _terrain == null or _terrain.modifiers.is_empty():
		var empty := Label.new()
		empty.text = "No modifiers."
		box.add_child(empty)
		return margin
	for row in _stacked_rows():
		box.add_child(_modifier_row(row))
	return margin


## Same stat, element, direction, and level count as one stack.
func _stacked_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var index := {}
	for modifier in _terrain.modifiers:
		var stat := int(modifier.get("stat", TerrainDefinition.Stat.OTHER))
		var delta := float(modifier.get("delta", 0.0))
		var element := int(modifier.get("element", -1))
		if stat != TerrainDefinition.Stat.ATTACK:
			element = -1
		var up := delta >= 0.0
		var levels := _arrow_count(delta)
		var key := "%d|%d|%s|%d" % [stat, element, up, levels]
		if index.has(key):
			var at := int(index[key])
			rows[at]["count"] = int(rows[at]["count"]) + 1
		else:
			index[key] = rows.size()
			rows.append({
				"stat": stat,
				"element": element,
				"up": up,
				"levels": levels,
				"count": 1,
			})
	rows.sort_custom(_row_before)
	return rows


static func _row_before(a: Dictionary, b: Dictionary) -> bool:
	var stat_a := int(a["stat"])
	var stat_b := int(b["stat"])
	if stat_a != stat_b:
		return stat_a < stat_b
	var el_a := int(a["element"])
	var el_b := int(b["element"])
	if el_a != el_b:
		return el_a < el_b
	var up_a := bool(a["up"])
	if up_a != bool(b["up"]):
		return up_a
	return int(a["levels"]) > int(b["levels"])


func _modifier_row(row: Dictionary) -> Control:
	var stat := int(row["stat"])
	var element := int(row["element"])
	var up := bool(row["up"])
	var levels := int(row["levels"])
	var count := int(row["count"])
	var attack := stat == TerrainDefinition.Stat.ATTACK and element > Elements.Element.NONE and Elements.is_valid(element)

	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plate := StyleBoxFlat.new()
	plate.bg_color = Elements.color_of(element) if attack else Color(0, 0, 0, 0)
	plate.set_corner_radius_all(3)
	plate.content_margin_left = 4
	plate.content_margin_right = 5
	plate.content_margin_top = 2
	plate.content_margin_bottom = 2
	panel.add_theme_stylebox_override("panel", plate)

	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", 4)
	panel.add_child(line)

	if attack:
		var glyph := TextureRect.new()
		glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		glyph.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		glyph.custom_minimum_size = Vector2(16, 16)
		glyph.texture = Elements.filter_icon_of(element)
		glyph.visible = glyph.texture != null
		line.add_child(glyph)

	var names: Array[String] = ["ATK", "DEF", "SPD", "—"]
	line.add_child(_chip_label(names[clampi(stat, 0, names.size() - 1)], Color.WHITE))

	var marks := BattleIcons.level_mark(up, levels)
	var arrows := TextureRect.new()
	arrows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrows.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	arrows.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arrows.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	arrows.custom_minimum_size = marks.get_size()
	arrows.texture = marks
	line.add_child(arrows)

	line.add_child(_chip_label(str(count), Color.WHITE))
	return panel


func _chip_label(text: String, color: Color) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	label.add_theme_constant_override("outline_size", 4)
	return label


## Nearest of the three official steps: low, medium, high.
static func _arrow_count(delta: float) -> int:
	var mag := absf(delta)
	var best := 1
	var best_gap := absf(mag - BattleConfig.TERRAIN_MULT_LOW)
	var mid_gap := absf(mag - BattleConfig.TERRAIN_MULT_MEDIUM)
	if mid_gap < best_gap:
		best = 2
		best_gap = mid_gap
	if absf(mag - BattleConfig.TERRAIN_MULT_HIGH) < best_gap:
		best = 3
	return best


func _icon_for(terrain_name: String) -> Texture2D:
	var key := terrain_name.to_lower().replace(" · ", "_").replace(" ", "_")
	if _portraits.has(key):
		return _portraits[key] as Texture2D
	var img := Image.new()
	var tex: Texture2D = null
	if img.load(ICON_DIR + key + ".png") == OK:
		tex = ImageTexture.create_from_image(img)
	_portraits[key] = tex
	return tex
