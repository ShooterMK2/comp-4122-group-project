class_name DeckDropZone
extends PanelContainer
# Accepts DeckItemCard drag payloads for a target zone (&"deck" | &"owned").

signal card_dropped(kind: StringName, id: StringName, from_zone: StringName)
signal filter_changed(element: int)  # -1 = All

var target_zone: StringName = &"deck"
var show_filters := false
var _flow: HFlowContainer
var _count_label: Label
var _title_label: Label
var _hint_label: Label
var _filter_bar: HBoxContainer
var _filter_buttons: Array[Button] = []
var _active_filter: int = -1  # -1 all

const FILTER_ELEMENTS := [
	-1,
	Elements.Element.FIRE,
	Elements.Element.ICE,
	Elements.Element.EARTH,
	Elements.Element.WIND,
	Elements.Element.LIGHTNING,
	Elements.Element.DARK,
	Elements.Element.UNIVERSAL,
]

func configure(title: String, zone: StringName, with_filters: bool = false) -> void:
	target_zone = zone
	show_filters = with_filters
	mouse_filter = Control.MOUSE_FILTER_STOP
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_apply_style(false)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(col)

	_title_label = Label.new()
	_title_label.text = title
	_title_label.add_theme_font_size_override("font_size", 22)
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_title_label)

	if show_filters:
		_filter_bar = HBoxContainer.new()
		_filter_bar.add_theme_constant_override("separation", 4)
		col.add_child(_filter_bar)
		_filter_buttons.clear()
		for el in FILTER_ELEMENTS:
			var btn := Button.new()
			btn.toggle_mode = true
			btn.focus_mode = Control.FOCUS_NONE
			btn.custom_minimum_size = Vector2(34, 34)
			btn.add_theme_font_size_override("font_size", 14)
			btn.expand_icon = true
			btn.add_theme_constant_override("icon_max_width", 22)
			if el < 0:
				btn.text = "All"
				btn.custom_minimum_size = Vector2(40, 34)
				btn.button_pressed = true
			else:
				btn.text = ""
				btn.tooltip_text = Elements.name_of(el)
				var icon := Elements.filter_icon_of(el)
				if icon != null:
					btn.icon = icon
				else:
					btn.text = Elements.letter_of(el)
					btn.add_theme_color_override("font_color", Elements.color_of(el))
			btn.pressed.connect(_on_filter_pressed.bind(el))
			_filter_bar.add_child(btn)
			_filter_buttons.append(btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Forward drops so cards land on the scroll body, not only the frame.
	scroll.set_drag_forwarding(Callable(), _can_drop_data, _drop_data)
	col.add_child(scroll)

	_flow = HFlowContainer.new()
	_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_flow.add_theme_constant_override("h_separation", 8)
	_flow.add_theme_constant_override("v_separation", 8)
	_flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll.add_child(_flow)

	var footer := HBoxContainer.new()
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(footer)
	_hint_label = Label.new()
	_hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint_label.add_theme_font_size_override("font_size", 16)
	_hint_label.add_theme_color_override("font_color", Color(0.95, 0.55, 0.4, 1))
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_child(_hint_label)
	_count_label = Label.new()
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count_label.add_theme_font_size_override("font_size", 22)
	_count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_child(_count_label)

func _on_filter_pressed(element: int) -> void:
	_active_filter = element
	for i in _filter_buttons.size():
		_filter_buttons[i].button_pressed = (FILTER_ELEMENTS[i] == element)
	filter_changed.emit(element)

func get_active_filter() -> int:
	return _active_filter

func reset_filter_ui() -> void:
	_active_filter = -1
	for i in _filter_buttons.size():
		_filter_buttons[i].button_pressed = (FILTER_ELEMENTS[i] == -1)

func clear_cards() -> void:
	for c in _flow.get_children():
		c.queue_free()

func add_card(card: Control) -> void:
	if card is DeckItemCard:
		(card as DeckItemCard).drop_forward_zone = self
	_flow.add_child(card)

func add_empty_slots(count: int) -> void:
	for _i in count:
		var ghost := DeckItemCard.new()
		ghost.setup_ghost()
		ghost.drop_forward_zone = self
		# Ghosts ignore mouse for start-drag, but still forward drops via zone
		# by keeping a STOP hit target behind them: use a drop catcher.
		_flow.add_child(ghost)

func set_title(text: String) -> void:
	_title_label.text = text

func set_count_text(text: String) -> void:
	_count_label.text = text

func set_hint(text: String) -> void:
	_hint_label.text = text

func _apply_style(highlight: bool) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.09, 0.08, 0.88) if not highlight \
			else Color(0.18, 0.15, 0.1, 0.95)
	style.border_color = Color(0.85, 0.72, 0.35, 1) if highlight \
			else Color(0.55, 0.48, 0.35, 1)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	add_theme_stylebox_override("panel", style)

func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if typeof(data) != TYPE_DICTIONARY:
		return false
	if not data.has("kind") or not data.has("id") or not data.has("from"):
		return false
	var from: StringName = data["from"]
	var ok := from != target_zone
	_apply_style(ok)
	return ok

func _drop_data(_at_position: Vector2, data: Variant) -> void:
	_apply_style(false)
	if typeof(data) != TYPE_DICTIONARY:
		return
	card_dropped.emit(data["kind"], data["id"], data["from"])

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		_apply_style(false)
