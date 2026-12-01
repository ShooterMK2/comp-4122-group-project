extends CanvasLayer

signal closed
signal notify_player(text: String, color: Color)

var _panels: Array[Control] = []
var _offers: Array = []

func _ready() -> void:
	for i in range(1, 7):
		var panel = get_node("ItemPanel%d" % i)
		_panels.append(panel)
		panel.gui_input.connect(_on_panel_clicked.bind(i - 1))
		panel.mouse_filter = Control.MOUSE_FILTER_STOP
	%LeaveButton.pressed.connect(_on_leave_button_pressed)

func show_trade() -> void:
	_offers = _generate_offers()
	_rebuild_ui()
	show()

func _generate_offers() -> Array:
	var offers = []
	# Fix: 1 Fragment + 1 Spell
	offers.append(_create_offer(RewardHelper.RewardType.FRAGMENT))
	offers.append(_create_offer(RewardHelper.RewardType.SPELL))
	# Other 4：Random
	var pool = [
		RewardHelper.RewardType.CONSUMABLE,
		RewardHelper.RewardType.EQUIPMENT,
		RewardHelper.RewardType.FRAGMENT,
		RewardHelper.RewardType.SPELL
	]
	for i in range(4):
		offers.append(_create_offer(pool.pick_random()))
	return offers

func _create_offer(type: RewardHelper.RewardType) -> Dictionary:
	var reward = RewardHelper._get_random_reward(type)
	var price = _get_price(type)
	return {"reward": reward, "price": price, "sold": false}

func _get_price(type: RewardHelper.RewardType) -> int:
	match type:
		RewardHelper.RewardType.EQUIPMENT: return 300
		RewardHelper.RewardType.SPELL: return 200
		RewardHelper.RewardType.FRAGMENT: return 150
		RewardHelper.RewardType.CONSUMABLE: return 50
	return 0

func _rebuild_ui() -> void:
	for i in range(6):
		var panel = _panels[i]
		var offer = _offers[i]
		var name_label = panel.get_node("ItemNameLabel")
		var icon_rect = panel.get_node("ItemIcon")
		var price_label = panel.get_node("ItemPrice")
		# Name and Price
		name_label.text = RewardHelper.get_reward_name(offer["reward"])
		price_label.text = "$" + str(offer["price"])
		# Icon
		icon_rect.texture = null
		if offer["reward"].has("resource"):
			var res = offer["reward"]["resource"]
			if "icon" in res and res.icon != null:
				icon_rect.texture = res.icon
		if icon_rect.texture != null:
			icon_rect.modulate = Color.WHITE
			icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		else:
			icon_rect.modulate = Color(1, 1, 1, 0)

		if offer["sold"]:
			name_label.text = "SOLD OUT"
			price_label.text = ""
			icon_rect.modulate = Color(0.3, 0.3, 0.3, 0.5)
			panel.modulate = Color(1, 1, 1, 0.5)
		else:
			panel.modulate = Color.WHITE
			# Check if enough gold to buy
			if RunState.gold < offer["price"]:
				price_label.add_theme_color_override("font_color", Color.RED)
			else:
				price_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))

func _on_panel_clicked(event: InputEvent, index: int) -> void:
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed):
		return
	var offer = _offers[index]
	if offer["sold"]: return
	if not RunState.spend_gold(offer["price"]):
		_flash_insufficient_gold(index)
		return
	RewardHelper.grant_reward(offer["reward"])
	offer["sold"] = true
	_rebuild_ui()
	var item_name = RewardHelper.get_reward_name(offer["reward"])
	var count = offer["reward"].get("amount", 1)
	if offer["reward"]["type"] == RewardHelper.RewardType.GOLD:
		notify_player.emit("+%d Gold" % count, Color.GOLD)
	else:
		notify_player.emit("+%d %s" % [count, item_name], Color.CYAN)

func _flash_insufficient_gold(index: int) -> void:
	var panel = _panels[index]
	var price_label = panel.get_node("ItemPrice")
	var tween = create_tween()
	for i in range(3):
		tween.tween_property(panel, "position:x", panel.position.x + 10, 0.05)
		tween.tween_property(panel, "position:x", panel.position.x - 10, 0.05)
	tween.tween_property(panel, "position:x", panel.position.x, 0.05)
	price_label.add_theme_color_override("font_color", Color.RED)
	await get_tree().create_timer(1.0).timeout
	_rebuild_ui()

func _on_leave_button_pressed() -> void:
	hide()
	closed.emit()
