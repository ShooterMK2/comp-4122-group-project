extends CanvasLayer

signal choice_made(choice: Dictionary)

@onready var title_label = %TitleLabel
@onready var desc_label = %DescLabel
@onready var choice_container = %ChoiceContainer

func show_event(event_data: Dictionary) -> void:
	title_label.text = event_data["title"]
	desc_label.text = event_data["description"]
	var is_special = event_data.get("is_special", false)
	var is_story = event_data.get("is_story", false)
	if is_story:
		title_label.add_theme_font_size_override("font_size", 50)
		desc_label.add_theme_font_size_override("font_size", 20)
		desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART 
	else:
		title_label.add_theme_font_size_override("font_size", 50)
		desc_label.add_theme_font_size_override("font_size", 30)

	if is_special:
		title_label.add_theme_color_override("font_color", Color(1.0, 0.3, 0.3))
	else:
		title_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.7))
		
	for child in choice_container.get_children():
		child.queue_free()
		
	for choice in event_data["choices"]:
		var btn = Button.new()
		btn.text = choice["text"]
		btn.custom_minimum_size = Vector2(0, 50)
		var style_normal = StyleBoxFlat.new()
		if is_special:
			style_normal.bg_color = Color(0.2, 0.05, 0.05, 0.8)
			style_normal.border_color = Color(0.8, 0.2, 0.2, 1.0)
		else:
			style_normal.bg_color = Color(0.2, 0.1, 0.05, 0.6)
			style_normal.border_color = Color(0.4, 0.25, 0.1, 1.0)
			
		style_normal.set_corner_radius_all(8)
		style_normal.set_border_width_all(2)
		style_normal.content_margin_left = 20
		style_normal.content_margin_right = 20
		
		var style_hover = style_normal.duplicate()
		if is_special:
			style_hover.bg_color = Color(0.4, 0.1, 0.1, 0.9)
			style_hover.border_color = Color(1.0, 0.4, 0.4, 1.0)
		else:
			style_hover.bg_color = Color(0.3, 0.15, 0.05, 0.8)
			style_hover.border_color = Color(0.8, 0.6, 0.3, 1.0)
			
		btn.add_theme_stylebox_override("normal", style_normal)
		btn.add_theme_stylebox_override("hover", style_hover)
		btn.add_theme_stylebox_override("pressed", style_hover)

		if is_special:
			btn.add_theme_color_override("font_color", Color(1.0, 0.6, 0.6))
			btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
		else:
			btn.add_theme_color_override("font_color", Color(1.0, 0.9, 0.7))
			btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
		
		btn.pressed.connect(func(): 
			choice_made.emit(choice)
			hide()
		)
		choice_container.add_child(btn)
	show()
