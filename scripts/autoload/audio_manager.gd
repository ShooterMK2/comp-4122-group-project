extends Node

const BGM_EXPLORATION = preload("res://assets/audio/music/exploration.mp3")
const BGM_BATTLE = preload("res://assets/audio/music/battle.mp3")

var _audio_player: AudioStreamPlayer
var _current_bgm: AudioStream
var _tween: Tween

func _ready() -> void:
	_audio_player = AudioStreamPlayer.new()
	_audio_player.bus = "Master"
	_audio_player.volume_db = -10.0
	add_child(_audio_player)

func play_exploration() -> void:
	_play_bgm(BGM_EXPLORATION)

func play_battle() -> void:
	_play_bgm(BGM_BATTLE)

func _play_bgm(new_bgm: AudioStream) -> void:
	if _current_bgm == new_bgm:
		return
	if _tween:
		_tween.kill()
	# Fade out current bgm
	if _audio_player.playing:
		_tween = create_tween()
		_tween.tween_property(_audio_player, "volume_db", -40.0, 1.0)
		await _tween.finished
	# Fade in new bgm
	_current_bgm = new_bgm
	_audio_player.stream = new_bgm
	_audio_player.play()
	_audio_player.volume_db = -40.0
	_tween = create_tween()
	_tween.tween_property(_audio_player, "volume_db", -10.0, 1.0)
