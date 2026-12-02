class_name TurnOrderBar
extends PanelContainer
# Shows the next moves as character icons. The first icon is the actor acting now.
# When that actor finishes, the row slides left so the next icon takes the front.

const ICON_SCENE := preload("res://scenes/battle/ui/character_icon.tscn")
const ICON_SIZE := Vector2(40, 40)          # TUNABLE
const GAP := 4.0
const STEP := ICON_SIZE.x + GAP
const VISIBLE_COUNT := 7
const SLIDE_TIME := 0.32                     # TUNABLE: seconds for one turn advance
const LATER_ROUND_ALPHA := 0.6              # icons from a projected round are dimmed

@onready var _icons: HBoxContainer = %Icons

var _holder: Control
var _track: Control
var _keys: Array[String] = []
var _target_keys: Array[String] = []
var _entries: Array[Dictionary] = []
var _slide: Tween


func _ready() -> void:
	_icons.clip_contents = true
	_holder = Control.new()
	_holder.custom_minimum_size = Vector2(STEP * VISIBLE_COUNT, ICON_SIZE.y)
	_holder.clip_contents = true
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icons.add_child(_holder)
	_track = Control.new()
	_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_holder.add_child(_track)


func show_order(entries: Array[Dictionary]) -> void:
	var keys := _keys_of(entries)
	if _slide != null and keys == _target_keys:
		return
	if keys == _keys:
		_restyle(entries, 0)
		_entries = entries.duplicate()
		return
	# A real turn advance is the old row with the front actor removed.
	# A speed change can put a different actor second and must repaint instead of sliding.
	var advancing := _is_advance(_keys, keys)
	if advancing:
		_slide_forward(entries, keys)
		return
	_stop_slide()
	_paint(entries, 0)
	_keys = keys
	_target_keys = keys
	_entries = entries.duplicate()


func _slide_forward(entries: Array[Dictionary], keys: Array[String]) -> void:
	_stop_slide()
	_target_keys = keys
	# Outgoing actor stays on the left; the new row starts one step to the right.
	var combined: Array[Dictionary] = []
	if not _entries.is_empty():
		combined.append(_entries[0])
	combined.append_array(entries)
	_paint(combined, 1)
	_track.position.x = 0.0
	_slide = create_tween()
	_slide.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_slide.tween_property(_track, "position:x", -STEP, SLIDE_TIME)
	_slide.finished.connect(func() -> void:
		_slide = null
		_track.position.x = 0.0
		_paint(entries, 0)
		_keys = keys
		_target_keys = keys
		_entries = entries.duplicate())


func _stop_slide() -> void:
	if _slide != null and _slide.is_valid():
		_slide.kill()
	_slide = null
	if _track != null:
		_track.position.x = 0.0


func _restyle(list: Array[Dictionary], lead: int) -> void:
	if list.is_empty():
		return
	var icons := _track.get_children()
	if icons.size() != list.size():
		_paint(list, lead)
		return
	var first_round: int = list[0]["round"]
	for i in list.size():
		var icon := icons[i] as HoverIcon
		var entry: Dictionary = list[i]
		if icon == null:
			continue
		icon.set_details(str(entry["name"]), _lines(entry))
		icon.highlighted = i == lead
		if i == lead:
			icon.modulate.a = 1.0
		elif int(entry["round"]) > first_round:
			icon.modulate.a = LATER_ROUND_ALPHA
		else:
			icon.modulate.a = 0.55


func _paint(list: Array[Dictionary], lead: int) -> void:
	for child in _track.get_children():
		_track.remove_child(child)
		child.free()
	if list.is_empty():
		return
	var first_round: int = list[0]["round"]
	for i in list.size():
		var entry: Dictionary = list[i]
		var icon := ICON_SCENE.instantiate() as HoverIcon
		icon.custom_minimum_size = ICON_SIZE
		icon.size = ICON_SIZE
		icon.position = Vector2(i * STEP, 0.0)
		_track.add_child(icon)
		var tex: Texture2D = entry.get("texture")
		var color: Color = entry.get("color", HoverIcon.PLACEHOLDER_COLOR)
		icon.show_art(tex, str(entry["name"]).left(1), color)
		icon.set_details(str(entry["name"]), _lines(entry))
		icon.highlighted = i == lead
		if i == lead:
			icon.modulate.a = 1.0
		elif int(entry["round"]) > first_round:
			icon.modulate.a = LATER_ROUND_ALPHA
		else:
			icon.modulate.a = 0.55
	_track.size = Vector2(list.size() * STEP, ICON_SIZE.y)


func _is_advance(old_keys: Array[String], new_keys: Array[String]) -> bool:
	if old_keys.size() < 2 or new_keys.is_empty() or new_keys.size() < old_keys.size() - 1:
		return false
	for i in old_keys.size() - 1:
		if new_keys[i] != old_keys[i + 1]:
			return false
	return true


func _keys_of(entries: Array[Dictionary]) -> Array[String]:
	var keys: Array[String] = []
	for entry in entries:
		keys.append("%d:%d" % [int(entry["actor"]), int(entry["round"])])
	return keys


func _lines(entry: Dictionary) -> Array[String]:
	var out: Array[String] = []
	out.append(str(entry["when"]))
	out.append("HP %d / %d" % [entry["hp"], entry["max_hp"]])
	out.append("Speed %.1f" % entry["speed"])
	out.append("Status: %s" % entry["status"])
	return out
