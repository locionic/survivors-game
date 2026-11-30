extends Node

## Pooled audio & BGM manager for Z-Survivor.

var is_muted: bool = false
var _is_boss_bgm: bool = false
var _sfx: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _bgm_player: AudioStreamPlayer = null
var _bgm_alt_player: AudioStreamPlayer = null
var _bgm_streams: Dictionary = {}
var _active_bgm_key: String = ""
var _bgm_fade_tween: Tween = null

const SFX_PATHS: Dictionary = {
	"gunshot": "res://assets/audio/gunshot.wav",
	"shotgun": "res://assets/audio/shotgun.wav",
	"explosion": "res://assets/audio/explosion.wav",
	"hit": "res://assets/audio/zombie_hit.wav",
	"hurt": "res://assets/audio/hurt.wav",
	"coin": "res://assets/audio/coin.wav",
	"gem": "res://assets/audio/gem.wav",
	"level_up": "res://assets/audio/level_up.wav",
	"powerup": "res://assets/audio/powerup.wav",
	"fanfare": "res://assets/audio/fanfare.wav",
	"boss_alarm": "res://assets/audio/boss_alarm.wav",
	"zombie_groan": "res://assets/audio/zombie_groan.wav",
	"click": "res://assets/audio/ui_click.wav",
	"shop_buy": "res://assets/audio/ui_buy.wav",
	"deny": "res://assets/audio/ui_deny.wav",
	"gold": "res://assets/audio/coin.wav"
}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for key in SFX_PATHS.keys():
		var path: String = SFX_PATHS[key]
		if ResourceLoader.exists(path):
			_sfx[key] = load(path)
	for i in range(12):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_pool.append(p)
	var fallback_bgm: AudioStream = load("res://assets/audio/bgm.ogg") if ResourceLoader.exists("res://assets/audio/bgm.ogg") else null
	_bgm_streams["day"] = load("res://assets/audio/bgm_day.ogg") if ResourceLoader.exists("res://assets/audio/bgm_day.ogg") else fallback_bgm
	_bgm_streams["night"] = load("res://assets/audio/bgm_night.ogg") if ResourceLoader.exists("res://assets/audio/bgm_night.ogg") else fallback_bgm
	_bgm_streams["boss"] = load("res://assets/audio/boss_bgm.ogg") if ResourceLoader.exists("res://assets/audio/boss_bgm.ogg") else fallback_bgm

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.volume_db = -14.0
	_bgm_player.finished.connect(func():
		if not is_muted and DisplayServer.get_name() != "headless" and _bgm_player.stream:
			_bgm_player.play()
	)
	add_child(_bgm_player)

	_bgm_alt_player = AudioStreamPlayer.new()
	_bgm_alt_player.volume_db = -60.0
	_bgm_alt_player.finished.connect(func():
		if not is_muted and DisplayServer.get_name() != "headless" and _bgm_alt_player.stream:
			_bgm_alt_player.play()
	)
	add_child(_bgm_alt_player)

	if _bgm_streams.get("day"):
		_active_bgm_key = "day"
		_bgm_player.stream = _bgm_streams["day"]
		if DisplayServer.get_name() != "headless":
			_bgm_player.play()

func play(cue: String, pitch_jitter: float = 0.08, vol_db: float = -4.0) -> void:
	if is_muted or not _sfx.has(cue):
		return
	var jitter := maxf(0.08, pitch_jitter) if pitch_jitter > 0.0 else 0.08
	for p in _pool:
		if not p.playing:
			p.stream = _sfx[cue]
			p.pitch_scale = clampf(1.0 + randf_range(-jitter, jitter), 0.92, 1.08)
			p.volume_db = vol_db
			p.play()
			return

func set_day_night_bgm(is_night: bool) -> void:
	if _is_boss_bgm or is_muted or DisplayServer.get_name() == "headless":
		return
	var target_key := "night" if is_night else "day"
	if target_key == _active_bgm_key:
		return
	var next_stream: AudioStream = _bgm_streams.get(target_key)
	if not next_stream:
		return
	_active_bgm_key = target_key
	if _bgm_player.stream == next_stream:
		return
	if _bgm_fade_tween and _bgm_fade_tween.is_valid():
		_bgm_fade_tween.kill()
	_bgm_alt_player.stream = next_stream
	_bgm_alt_player.volume_db = -42.0
	_bgm_alt_player.play()
	_bgm_fade_tween = create_tween()
	_bgm_fade_tween.tween_property(_bgm_player, "volume_db", -42.0, 1.2)
	_bgm_fade_tween.parallel().tween_property(_bgm_alt_player, "volume_db", -14.0, 1.2)
	_bgm_fade_tween.tween_callback(func():
		_bgm_player.stop()
		var prev := _bgm_player
		_bgm_player = _bgm_alt_player
		_bgm_alt_player = prev
	)

func play_boss_bgm() -> void:
	if is_muted or DisplayServer.get_name() == "headless":
		return
	var boss_stream: AudioStream = _bgm_streams.get("boss")
	if boss_stream:
		_is_boss_bgm = true
		_active_bgm_key = "boss"
		if _bgm_fade_tween and _bgm_fade_tween.is_valid():
			_bgm_fade_tween.kill()
		_bgm_alt_player.stop()
		_bgm_player.volume_db = -14.0
		_bgm_player.stream = boss_stream
		_bgm_player.play()

func stop_boss_bgm() -> void:
	if not _is_boss_bgm:
		return
	_is_boss_bgm = false
	if is_muted or DisplayServer.get_name() == "headless":
		return
	var target_key := "night" if GameData.is_night_time() else "day"
	var stream: AudioStream = _bgm_streams.get(target_key)
	if stream:
		_active_bgm_key = target_key
		_bgm_player.volume_db = -14.0
		_bgm_player.stream = stream
		_bgm_player.play()

func toggle_mute() -> bool:
	is_muted = not is_muted
	if _bgm_player:
		_bgm_player.stream_paused = is_muted
	if _bgm_alt_player:
		_bgm_alt_player.stream_paused = is_muted
	return is_muted
