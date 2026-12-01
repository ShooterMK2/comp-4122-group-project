extends CanvasLayer

signal closed

@onready var title_label: Label = %TitleLabelA
@onready var item_icon: TextureRect = %ItemIconA
@onready var item_name: Label = %ItemNameA
@onready var confirm_btn: Button = %ConfirmButtonA

func show_artifact(artifact: ImportantDefinition) -> void:
	if RunState.has_full_gem:
		title_label.text = "Ancient Gem Restored !"
		item_name.text = artifact.display_name
		item_icon.texture = artifact.icon
	else:
		title_label.text = "You Find an Artifact !"
		item_name.text = artifact.display_name
		item_icon.texture = artifact.icon
	if not confirm_btn.pressed.is_connected(_on_confirm):
		confirm_btn.pressed.connect(_on_confirm)
	show()

func _on_confirm() -> void:
	hide()
	closed.emit()
