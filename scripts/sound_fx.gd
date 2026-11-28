extends Node

## Pooled audio & BGM manager for Z-Survivor.

var is_muted: bool = false
var _sfx: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _bgm_player: AudioStreamPlayer = null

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
	"zombie_groan": "res://assets/audio/zombie_groan.wav"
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
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.volume_db = -14.0
	add_child(_bgm_player)
	if ResourceLoader.exists("res://assets/audio/bgm_new.wav"):
		_bgm_player.stream = load("res://assets/audio/bgm_new.wav")
		if not DisplayServer.get_name() == "headless":
			_bgm_player.play()
	elif ResourceLoader.exists("res://assets/audio/bgm.ogg"):
		_bgm_player.stream = load("res://assets/audio/bgm.ogg")
		if not DisplayServer.get_name() == "headless":
			_bgm_player.play()

func play(cue: String, pitch_jitter: float = 0.08, vol_db: float = -4.0) -> void:
	if is_muted or not _sfx.has(cue):
		return
	for p in _pool:
		if not p.playing:
			p.stream = _sfx[cue]
			p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
			p.volume_db = vol_db
			p.play()
			return

func toggle_mute() -> bool:
	is_muted = not is_muted
	if _bgm_player:
		_bgm_player.stream_paused = is_muted
	return is_muted
