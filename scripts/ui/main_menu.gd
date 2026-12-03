extends Control

const EXPLORATION_SCENE := "res://scenes/exploration/exploration_scene.tscn"

@onready var _new_game: Button = %NewGame
@onready var _quit: Button = %Quit

var _leaving := false


func _ready() -> void:
	AudioManager.play_exploration()
	_new_game.pressed.connect(_on_new_game)
	_quit.pressed.connect(_on_quit)
	_new_game.grab_focus()
	ScreenTransition.fade_in()


func _unhandled_input(event: InputEvent) -> void:
	if _leaving:
		return
	if event.is_action_pressed("ui_cancel"):
		_on_quit()
		get_viewport().set_input_as_handled()


func _on_new_game() -> void:
	if _leaving:
		return
	_leaving = true
	_new_game.disabled = true
	_quit.disabled = true
	RunState.reset_run()
	await ScreenTransition.fade_out()
	get_tree().change_scene_to_file(EXPLORATION_SCENE)


func _on_quit() -> void:
	if _leaving:
		return
	_leaving = true
	get_tree().quit()
