class_name BoardGrid
extends GridContainer
# The 10x10 board. The 100 BoardCell nodes are placed in board.tscn; this script only fills them.

signal cell_clicked(anchor: Vector2i)
signal fragment_dropped(hand_index: int, anchor: Vector2i)
signal manual_press(anchor: Vector2i, is_double: bool)
signal manual_drag(anchor: Vector2i)
signal manual_remove(anchor: Vector2i)

const CELL_PX := 32                 # TUNABLE: must match BoardCell min size in tile_cell.tscn

var board: CastingBoardModel
var fragment_lookup := Callable()
var outlined: Dictionary = {}
var ghosts: Dictionary = {}
var dimmed: Dictionary = {}         # cells of locked groups, drawn darker
var star_cell := Vector2i(-1, -1)   # cell that carries the strongest-match marker
var star_tip := ""
var _cells: Array = []
var _hover_key := ""
var _dragging := false
var _last_drag := Vector2i(-1, -1)
var placeable := Callable()

func bind(p_board: CastingBoardModel, p_lookup: Callable) -> void:
	board = p_board
	fragment_lookup = p_lookup
	columns = board.size.x
	_cells = get_children().filter(func(n): return n is BoardCell)
	if _cells.size() != board.size.x * board.size.y:
		push_warning("BoardGrid: scene has %d cells, board needs %d" % [
			_cells.size(), board.size.x * board.size.y])
	for i in _cells.size():
		var cell: BoardCell = _cells[i]
		cell.anchor = Vector2i(i % board.size.x, floori(float(i) / board.size.x))
		cell.pressed.connect(_on_cell_pressed.bind(cell.anchor))
		cell.gui_input.connect(_on_cell_gui_input.bind(cell.anchor))
		cell.can_drop_cb = _can_drop
		cell.drop_cb = _drop
	refresh()


func _on_cell_pressed(anchor: Vector2i) -> void:
	cell_clicked.emit(anchor)


# Manual selection: left press starts/extends, right click removes.
func _on_cell_gui_input(event: InputEvent, anchor: Vector2i) -> void:
	if not (event is InputEventMouseButton) or not event.pressed:
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = true
		_last_drag = anchor
		manual_press.emit(anchor, event.double_click)
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		manual_remove.emit(anchor)


# A pressed button captures the mouse, so neighbours get no mouse_entered during a drag.
# Hit-test the cells by position instead.
func _input(event: InputEvent) -> void:
	if not _dragging:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT \
			and not event.pressed:
		_dragging = false
	elif event is InputEventMouseMotion:
		var a := _anchor_at(get_global_mouse_position())
		if a.x >= 0 and a != _last_drag:
			_last_drag = a
			manual_drag.emit(a)


func _anchor_at(global_pos: Vector2) -> Vector2i:
	for cell: BoardCell in _cells:
		if cell.get_global_rect().has_point(global_pos):
			return cell.anchor
	return Vector2i(-1, -1)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		_hover_key = ""
		if board != null and not _cells.is_empty():
			refresh()


func _can_drop(anchor: Vector2i, data: Variant) -> bool:
	if not (data is Dictionary and data.has("hand_index")):
		return false
	var idx: int = data["hand_index"]
	var frag: FragmentData = fragment_lookup.call(idx)
	if frag == null:
		return false
	var ok: bool = placeable.call(frag, anchor) if placeable.is_valid() \
			else board.can_place(frag, anchor)
	var key := "%d,%d,%d" % [idx, anchor.x, anchor.y]
	if key != _hover_key:
		_hover_key = key
		refresh()
	var tint := Color(0.6, 1.0, 0.6) if ok else Color(1.0, 0.45, 0.45)   # green = fits, red = blocked
	for c in frag.cells:
		var p: Vector2i = anchor + c
		if board.in_bounds(p):
			var cell: BoardCell = _cells[p.y * board.size.x + p.x]
			cell.set_tint(tint)
	return ok


func _drop(anchor: Vector2i, data: Variant) -> void:
	_hover_key = ""
	fragment_dropped.emit(int(data["hand_index"]), anchor)


func _same_outline(p: Vector2i, color: Color) -> bool:
	return outlined.has(p) and outlined[p] == color


# Gold star in the top-left corner of the strongest match. Created lazily on the cell.
func _set_star(cell: BoardCell, on: bool) -> void:
	var star := cell.get_node_or_null("StrongStar") as Label
	if star == null:
		if not on:
			return
		star = Label.new()
		star.name = "StrongStar"
		star.text = "★"
		star.mouse_filter = Control.MOUSE_FILTER_IGNORE
		star.z_index = 30
		star.add_theme_font_size_override("font_size", 14)
		star.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))
		star.add_theme_color_override("font_outline_color", Color.BLACK)
		star.add_theme_constant_override("outline_size", 4)
		cell.add_child(star)
		star.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE)
	star.visible = on


func refresh() -> void:
	if board == null or _cells.is_empty():
		return
	var w := board.size.x
	for y in board.size.y:
		for x in w:
			var p := Vector2i(x, y)
			var cell: BoardCell = _cells[y * w + x]
			var t := board.get_tile(p)
			var special := board.special_tile_at(p)
			var is_ghost: bool = t == CastingBoardModel.EMPTY and ghosts.has(p)
			var shown: int = special if t == CastingBoardModel.EMPTY else t
			if is_ghost:
				shown = ghosts[p]
			cell.show_tile(shown, is_ghost)
			var overlay_tile: int = special if t != CastingBoardModel.EMPTY or is_ghost \
				else CastingBoardModel.EMPTY
			cell.set_special_overlay(overlay_tile)
			cell.modulate = Color(0.55, 0.55, 0.55) if dimmed.has(p) else Color.WHITE
			cell.set_locked(board.is_locked(p))
			if not board.is_locked(p):
				cell.tooltip_text = _special_tooltip(special) if special != CastingBoardModel.EMPTY else ""
			else:
				cell.tooltip_text = ""
			_set_star(cell, p == star_cell)
			if p == star_cell:
				cell.tooltip_text = star_tip
			if outlined.has(p):
				var col: Color = outlined[p]
				var sides: Array = []
				if not _same_outline(p + Vector2i.LEFT, col):
					sides.append(SIDE_LEFT)
				if not _same_outline(p + Vector2i.RIGHT, col):
					sides.append(SIDE_RIGHT)
				if not _same_outline(p + Vector2i.UP, col):
					sides.append(SIDE_TOP)
				if not _same_outline(p + Vector2i.DOWN, col):
					sides.append(SIDE_BOTTOM)
				cell.set_outline(col, sides)
			else:
				cell.clear_outline()


func _special_tooltip(tile: int) -> String:
	if CastingBoardModel.is_heal(tile):
		return "Heal tile: restores player HP"
	var stat: String = ["ATK", "DEF", "SPD"][CastingBoardModel.special_stat(tile)]
	if CastingBoardModel.is_buff(tile):
		return "Buff %s tile: applies to player" % stat
	return "Debuff %s tile: applies to spell target" % stat
