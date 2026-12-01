extends CanvasLayer

signal closed
signal notify_player(text: String, color: Color)

@onready var item_icon: TextureRect = %ItemIcon
@onready var item_name: Label = %ItemName
@onready var item_count: Label = %ItemCount
@onready var confirm_btn: Button = %ConfirmButton

func show_treasure() -> void:
	var reward = RewardHelper.roll_treasure_reward()
	RewardHelper.grant_reward(reward)
	var display_name = RewardHelper.get_reward_name(reward)
	var count = reward.get("amount", 1)
	item_name.text = display_name
	item_count.text = "x%d" % count
	
	item_icon.texture = null
	if reward["type"] == RewardHelper.RewardType.GOLD:
		notify_player.emit("+%d Gold" % count, Color.GOLD)
	elif reward.has("resource"):
		var res = reward["resource"]
		if "icon" in res and res.icon != null:
			item_icon.texture = res.icon
		notify_player.emit("+%d %s" % [count, display_name], Color.CYAN)
	confirm_btn.pressed.connect(_on_confirm, CONNECT_ONE_SHOT)
	show()

func _on_confirm() -> void:
	hide()
	closed.emit()
