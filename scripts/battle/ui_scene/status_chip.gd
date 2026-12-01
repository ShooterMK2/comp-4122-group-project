class_name StatusChip
extends PanelContainer
# One status icon with a stack number in the corner.
# Scene needs unique-name children: Icon (TextureRect), Letter (Label), Count (Label).

func show_entry(e: Dictionary) -> void:
	visible = true
	var tex: Texture2D = e["icon"]
	%Icon.texture = tex
	%Icon.visible = tex != null
	%Letter.visible = tex == null
	%Letter.text = e["letter"]
	%Letter.add_theme_font_size_override("font_size", 9)
	if e.has("tint"):
		self_modulate = e["tint"]
	elif tex == null:
		self_modulate = (e["color"] as Color).lerp(Color.WHITE, 0.35)
	else:
		self_modulate = Color.WHITE
	%Count.visible = true
	%Count.text = str(e["count"])
	%Count.offset_left = -14.0
	%Count.offset_top = -12.0
	%Count.offset_right = -1.0
	%Count.offset_bottom = 0.0
	tooltip_text = str(e.get("tooltip", ""))
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(0.08, 0.08, 0.1, 0.72)
	plate.set_corner_radius_all(2)
	add_theme_stylebox_override("panel", plate)

func show_overflow(extra: int) -> void:
	visible = true
	%Icon.visible = false
	%Letter.visible = true
	%Letter.text = "+%d" % extra
	%Count.visible = false
	self_modulate = Color(0.8, 0.8, 0.8)
	tooltip_text = ""
