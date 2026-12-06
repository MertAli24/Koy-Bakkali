class_name SoundManager
extends Node

var muted: bool = false
var music_muted: bool = false
var _players: Dictionary = {}
var _music_player: AudioStreamPlayer

func _ready() -> void:
	_register_sound("doorbell", "res://assets/audio/doorbell.wav", -6.0)
	_register_sound("cash", "res://assets/audio/cash.wav", -4.0)
	_register_sound("restock", "res://assets/audio/restock.wav", -5.0)
	_register_sound("upgrade", "res://assets/audio/upgrade.wav", -4.0)
	_register_sound("event", "res://assets/audio/event.wav", -4.0)
	_setup_music("res://assets/audio/bg_loop.wav")

func _register_sound(key: String, path: String, db: float) -> void:
	if not ResourceLoader.exists(path):
		return
	var stream: AudioStream = load(path)
	if stream == null:
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = db
	add_child(player)
	_players[key] = player

func _setup_music(path: String) -> void:
	if not ResourceLoader.exists(path):
		return
	var stream: AudioStream = load(path)
	if stream == null:
		return
	_music_player = AudioStreamPlayer.new()
	_music_player.stream = stream
	_music_player.volume_db = -14.0
	_music_player.finished.connect(func():
		if not music_muted and _music_player != null:
			_music_player.play()
	)
	add_child(_music_player)
	if not music_muted:
		_music_player.play()

func play(key: String) -> void:
	if muted:
		return
	if not _players.has(key):
		return
	var player: AudioStreamPlayer = _players[key]
	if player != null:
		player.play()

func toggle_mute() -> bool:
	muted = not muted
	return muted

func toggle_music() -> bool:
	music_muted = not music_muted
	if _music_player != null:
		if music_muted:
			_music_player.stop()
		else:
			_music_player.play()
	return music_muted
