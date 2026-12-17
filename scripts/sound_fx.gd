extends Node

## Pooled audio, ambient rain, radio voice & BGM manager for Z-Survivor.

var is_muted: bool = false
var bgm_volume: float = 0.80
var sfx_volume: float = 0.90
var _tab_hidden: bool = false
var _web_hidden_poll_t: float = 0.0
var _is_boss_bgm: bool = false
var _sfx: Dictionary = {}
var _sfx_variants: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _bgm_player: AudioStreamPlayer = null
var _bgm_alt_player: AudioStreamPlayer = null
var _rain_player: AudioStreamPlayer = null
var _radio_player: AudioStreamPlayer = null
var _chopper_player: AudioStreamPlayer = null
var _bgm_streams: Dictionary = {}
var _active_bgm_key: String = ""
var _bgm_fade_tween: Tween = null
var _last_cue_msec: Dictionary = {}
var _last_variant_idx: Dictionary = {}
var _heartbeat_stream: AudioStreamWAV = null
var _player_step_stream: AudioStreamWAV = null
var _impact_ping_stream: AudioStreamWAV = null
var _rain_target_db: float = -24.0
var _chopper_active: bool = false
var _chopper_target_db: float = -30.0

const SFX_BASE_PITCH: Dictionary = {
	"sleeper_wake": 0.84,
	"zombie_step": 0.96,
}

const SFX_PATHS: Dictionary = {
	"screamer_shriek": "res://assets/audio/pack/v15/screamer_shriek.ogg",
	"juggernaut_charge": "res://assets/audio/pack/v15/juggernaut_roar.ogg",
	"blackout": "res://assets/audio/pack/v15/power_blackout.ogg",
	"barricade_build": "res://assets/audio/pack/v15/barricade_build.ogg",
	"door_creak": "res://assets/audio/pack/v15/door_creak.ogg",
	"window_vault": "res://assets/audio/pack/v15/window_vault.ogg",
	"stomp": "res://assets/audio/pack/v15/stomp_crunch.ogg",
	"shove": "res://assets/audio/pack/v15/shove_whoosh.ogg",
	"melee_swing": "res://assets/audio/pack/v15/melee_swing.ogg",
	"car_alarm": "res://assets/audio/pack/v15/car_alarm_horn.ogg",
	"generator_start": "res://assets/audio/pack/v15/generator_start.ogg",
	"chopper_rotor": "res://assets/audio/pack/v15/chopper_rotor.ogg",
	"smg_shot": "res://assets/audio/pack/weapons/smg_shot.ogg",
	"rifle_shot": "res://assets/audio/pack/weapons/rifle_shot.ogg",
	"crossbow_shot": "res://assets/audio/pack/weapons/crossbow_shot.ogg",
	"flamer_burst": "res://assets/audio/pack/weapons/flamer_burst.ogg",
	"radio_squelch": "res://assets/audio/pack/radio/radio_squelch.ogg",
	"radio_vanguard_alpha": "res://assets/audio/pack/radio/radio_vanguard_alpha.ogg",
	"radio_vanguard_gate": "res://assets/audio/pack/radio/radio_vanguard_gate.ogg",
	"radio_vanguard_extract": "res://assets/audio/pack/radio/radio_vanguard_extract.ogg",
	"radio_sensor_boss": "res://assets/audio/pack/radio/radio_sensor_boss.ogg",
	"radio_vance_saved": "res://assets/audio/pack/radio/radio_vance_saved.ogg",
	"radio_ash_saved": "res://assets/audio/pack/radio/radio_ash_saved.ogg",
	"radio_kuro_saved": "res://assets/audio/pack/radio/radio_kuro_saved.ogg",
	"shotgun": "res://assets/audio/shotgun.wav",
	"explosion": "res://assets/audio/explosion.wav",
	"hurt": "res://assets/audio/hurt.wav",
	"coin": "res://assets/audio/coin.wav",
	"gem": "res://assets/audio/gem.wav",
	"level_up": "res://assets/audio/level_up.wav",
	"powerup": "res://assets/audio/powerup.wav",
	"fanfare": "res://assets/audio/fanfare.wav",
	"boss_alarm": "res://assets/audio/boss_alarm.wav",
	"sleeper_wake": "res://assets/audio/pack/zombie_voice/zombie_snarl_attack_01.ogg",
	"click": "res://assets/audio/ui_click.wav",
	"shop_buy": "res://assets/audio/ui_buy.wav",
	"deny": "res://assets/audio/ui_deny.wav",
	"gold": "res://assets/audio/coin.wav",
	"reload": "res://assets/audio/pack/weapons/pistol_reload.ogg",
	"empty_click": "res://assets/audio/pack/weapons/pistol_empty_click.ogg"
}

const SFX_VARIANT_PATHS: Dictionary = {
	"glass_shatter": [
		"res://assets/audio/pack/v15/glass_shatter_01.ogg",
		"res://assets/audio/pack/v15/glass_shatter_02.ogg"
	],
	"barricade_smash": [
		"res://assets/audio/pack/v15/barricade_smash_01.ogg",
		"res://assets/audio/pack/v15/barricade_smash_02.ogg"
	],
	"thunder": [
		"res://assets/audio/pack/v15/thunder_crack_01.ogg",
		"res://assets/audio/pack/v15/thunder_crack_02.ogg"
	],
	"gunshot": [
		"res://assets/audio/pack/weapons/pistol_shot_01.ogg",
		"res://assets/audio/pack/weapons/pistol_shot_02.ogg",
		"res://assets/audio/pack/weapons/pistol_shot_03.ogg"
	],
	"hit": [
		"res://assets/audio/pack/gore/flesh_hit_01.ogg",
		"res://assets/audio/pack/gore/flesh_hit_02.ogg",
		"res://assets/audio/pack/gore/flesh_hit_03.ogg",
		"res://assets/audio/pack/gore/flesh_hit_04.ogg",
		"res://assets/audio/pack/gore/flesh_hit_05.ogg"
	],
	"zombie_hit": [
		"res://assets/audio/pack/gore/flesh_hit_01.ogg",
		"res://assets/audio/pack/gore/flesh_hit_02.ogg",
		"res://assets/audio/pack/gore/flesh_hit_03.ogg",
		"res://assets/audio/pack/gore/flesh_hit_04.ogg",
		"res://assets/audio/pack/gore/flesh_hit_05.ogg"
	],
	"zombie_hurt": [
		"res://assets/audio/pack/zombie_voice/zombie_hurt_01.ogg",
		"res://assets/audio/pack/zombie_voice/zombie_hurt_02.ogg",
		"res://assets/audio/pack/zombie_voice/zombie_hurt_03.ogg",
		"res://assets/audio/pack/zombie_voice/zombie_hurt_04.ogg"
	],
	"zombie_death": [
		"res://assets/audio/pack/zombie_voice/zombie_death_01.ogg",
		"res://assets/audio/pack/zombie_voice/zombie_death_02.ogg",
		"res://assets/audio/pack/zombie_voice/zombie_death_03.ogg",
		"res://assets/audio/pack/zombie_voice/zombie_death_04.ogg",
		"res://assets/audio/pack/gore/blood_splat_01.ogg",
		"res://assets/audio/pack/gore/blood_splat_02.ogg",
		"res://assets/audio/pack/gore/blood_splat_03.ogg",
		"res://assets/audio/pack/gore/blood_splat_04.ogg"
	],
	"zombie_attack": [
		"res://assets/audio/pack/zombie_voice/zombie_snarl_attack_01.ogg",
		"res://assets/audio/pack/zombie_voice/zombie_snarl_attack_02.ogg",
		"res://assets/audio/pack/zombie_voice/zombie_snarl_attack_03.ogg",
		"res://assets/audio/pack/zombie_voice/zombie_snarl_attack_04.ogg",
		"res://assets/audio/pack/zombie_voice/zombie_snarl_attack_05.ogg"
	],
	"zombie_bite": [
		"res://assets/audio/pack/gore/zombie_bite_01.ogg",
		"res://assets/audio/pack/gore/zombie_bite_02.ogg",
		"res://assets/audio/pack/gore/zombie_bite_03.ogg"
	],
	"zombie_groan": [
		"res://assets/audio/pack/zombie_voice/zombie_groan_01.ogg",
		"res://assets/audio/pack/zombie_voice/zombie_groan_02.ogg",
		"res://assets/audio/pack/zombie_voice/zombie_groan_03.ogg",
		"res://assets/audio/pack/zombie_voice/zombie_groan_04.ogg",
		"res://assets/audio/pack/zombie_voice/zombie_groan_05.ogg",
		"res://assets/audio/pack/zombie_voice/zombie_groan_06.ogg",
		"res://assets/audio/pack/zombie_voice/zombie_groan_07.ogg",
		"res://assets/audio/pack/zombie_voice/zombie_groan_08.ogg"
	],
	"zombie_step": [
		"res://assets/audio/pack/zombie_movement/zombie_footstep_shuffle_01.ogg",
		"res://assets/audio/pack/zombie_movement/zombie_footstep_shuffle_02.ogg",
		"res://assets/audio/pack/zombie_movement/zombie_footstep_shuffle_03.ogg",
		"res://assets/audio/pack/zombie_movement/zombie_footstep_shuffle_04.ogg"
	],
	"step_asphalt": [
		"res://assets/audio/pack/foley/step_asphalt_01.ogg",
		"res://assets/audio/pack/foley/step_asphalt_02.ogg",
		"res://assets/audio/pack/foley/step_asphalt_03.ogg",
		"res://assets/audio/pack/foley/step_asphalt_04.ogg"
	],
	"step_indoor": [
		"res://assets/audio/pack/foley/step_indoor_01.ogg",
		"res://assets/audio/pack/foley/step_indoor_02.ogg",
		"res://assets/audio/pack/foley/step_indoor_03.ogg",
		"res://assets/audio/pack/foley/step_indoor_04.ogg"
	],
	"wall_impact": [
		"res://assets/audio/pack/foley/wall_impact_01.ogg",
		"res://assets/audio/pack/foley/wall_impact_02.ogg"
	],
	"ricochet": [
		"res://assets/audio/pack/foley/ricochet_01.ogg",
		"res://assets/audio/pack/foley/ricochet_02.ogg"
	]
}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	bgm_volume = clampf(GameData.bgm_volume, 0.0, 1.0)
	sfx_volume = clampf(GameData.sfx_volume, 0.0, 1.0)
	for key in SFX_PATHS.keys():
		var path: String = SFX_PATHS[key]
		if ResourceLoader.exists(path):
			_sfx[key] = load(path)
	for key in SFX_VARIANT_PATHS.keys():
		var arr: Array = []
		for vpath in SFX_VARIANT_PATHS[key]:
			if ResourceLoader.exists(vpath):
				arr.append(load(vpath))
		if not arr.is_empty():
			_sfx_variants[key] = arr
	for i in range(14):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_pool.append(p)
	var day_bgm: AudioStream = load("res://assets/audio/bgm_day.ogg") if ResourceLoader.exists("res://assets/audio/bgm_day.ogg") else null
	var night_bgm: AudioStream = load("res://assets/audio/bgm_night.ogg") if ResourceLoader.exists("res://assets/audio/bgm_night.ogg") else day_bgm
	var boss_bgm: AudioStream = load("res://assets/audio/bgm_boss.ogg") if ResourceLoader.exists("res://assets/audio/bgm_boss.ogg") else night_bgm
	_bgm_streams["day"] = day_bgm
	_bgm_streams["night"] = night_bgm
	_bgm_streams["boss"] = boss_bgm

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.volume_db = _scaled_bgm_db(-14.0)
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

	_rain_player = AudioStreamPlayer.new()
	_rain_player.volume_db = -26.0
	_rain_player.finished.connect(func():
		if not is_muted and DisplayServer.get_name() != "headless" and _rain_player.stream:
			_rain_player.play()
	)
	add_child(_rain_player)
	var rain_path := "res://assets/audio/pack/v15/rain_loop.ogg"
	if ResourceLoader.exists(rain_path):
		_rain_player.stream = load(rain_path) as AudioStream
		if DisplayServer.get_name() != "headless":
			_rain_player.play()

	_radio_player = AudioStreamPlayer.new()
	_radio_player.volume_db = -4.0
	add_child(_radio_player)

	_chopper_player = AudioStreamPlayer.new()
	_chopper_player.volume_db = -30.0
	_chopper_player.finished.connect(func():
		if _chopper_active and not is_muted and DisplayServer.get_name() != "headless" and _chopper_player.stream:
			_chopper_player.play()
	)
	add_child(_chopper_player)
	var chopper_path := "res://assets/audio/pack/v15/chopper_rotor.ogg"
	if ResourceLoader.exists(chopper_path):
		_chopper_player.stream = load(chopper_path) as AudioStream

	if _bgm_streams.get("day"):
		_active_bgm_key = "day"
		_bgm_player.stream = _bgm_streams["day"]
		if DisplayServer.get_name() != "headless":
			_bgm_player.play()
	if DisplayServer.get_name() != "headless":
		_heartbeat_stream = _build_heartbeat_stream()
	_player_step_stream = _build_player_step_stream()
	_impact_ping_stream = _build_impact_ping_stream()

func _volume_to_offset_db(vol: float) -> float:
	var v := clampf(vol, 0.0, 1.0)
	if v <= 0.005:
		return -80.0
	return linear_to_db(v)

func _scaled_bgm_db(base_db: float) -> float:
	if bgm_volume <= 0.005:
		return -80.0
	return base_db + _volume_to_offset_db(bgm_volume)

func _scaled_sfx_db(base_db: float) -> float:
	if sfx_volume <= 0.005:
		return -80.0
	return base_db + _volume_to_offset_db(sfx_volume)

func set_bgm_volume(val: float) -> void:
	bgm_volume = clampf(val, 0.0, 1.0)
	GameData.bgm_volume = bgm_volume
	if is_instance_valid(_bgm_player):
		var base := -13.0 if _is_boss_bgm else -14.0
		_bgm_player.volume_db = _scaled_bgm_db(base)

func set_sfx_volume(val: float) -> void:
	sfx_volume = clampf(val, 0.0, 1.0)
	GameData.sfx_volume = sfx_volume

func set_tab_hidden(hidden: bool) -> void:
	if _tab_hidden == hidden:
		return
	_tab_hidden = hidden
	if AdManager.ad_active:
		return
	AudioServer.set_bus_mute(0, _tab_hidden or is_muted)

func _process(delta: float) -> void:
	if OS.has_feature("web") and Engine.has_singleton("JavaScriptBridge"):
		_web_hidden_poll_t -= delta
		if _web_hidden_poll_t <= 0.0:
			_web_hidden_poll_t = 0.25
			var hidden_now := bool(JavaScriptBridge.eval("try { Boolean(document.hidden); } catch(e) { false; }"))
			if hidden_now != _tab_hidden:
				set_tab_hidden(hidden_now)
	if is_instance_valid(_rain_player) and _rain_player.stream != null and not is_muted:
		_rain_player.volume_db = lerpf(_rain_player.volume_db, _scaled_sfx_db(_rain_target_db), clampf(delta * 3.0, 0.0, 1.0))
	if is_instance_valid(_chopper_player) and _chopper_active and not is_muted:
		_chopper_player.volume_db = lerpf(_chopper_player.volume_db, _scaled_sfx_db(_chopper_target_db), clampf(delta * 4.0, 0.0, 1.0))

func set_chopper_audio(active: bool, proximity: float = 0.5) -> void:
	_chopper_active = active
	_chopper_target_db = lerpf(-22.0, -7.5, clampf(proximity, 0.0, 1.0))
	if not is_instance_valid(_chopper_player) or _chopper_player.stream == null:
		return
	if active and not is_muted and DisplayServer.get_name() != "headless":
		if not _chopper_player.playing:
			_chopper_player.volume_db = -24.0
			_chopper_player.play()
	else:
		_chopper_player.stop()

func set_rain_ambience(intensity: float, indoors: bool = false) -> void:
	var clamped := clampf(intensity, 0.0, 1.0)
	var base_db := lerpf(-28.0, -16.0, clamped)
	_rain_target_db = base_db - (7.5 if indoors else 0.0)

func play_radio_voice(cue: String, vol_db: float = -3.5) -> bool:
	if is_muted or sfx_volume <= 0.005 or DisplayServer.get_name() == "headless" or not is_instance_valid(_radio_player):
		return false
	var stream: AudioStream = _sfx.get(cue)
	if stream == null:
		return false
	_radio_player.stop()
	_radio_player.stream = stream
	_radio_player.pitch_scale = 1.0
	_radio_player.volume_db = _scaled_sfx_db(vol_db)
	_radio_player.play()
	return true

func is_radio_voice_playing() -> bool:
	return is_instance_valid(_radio_player) and _radio_player.playing

func _build_heartbeat_stream() -> AudioStreamWAV:
	var sample_rate := 22050
	var duration := 0.18
	var total_samples := int(sample_rate * duration)
	var data := PackedByteArray()
	data.resize(total_samples * 2)
	var phase := 0.0
	for i in range(total_samples):
		var t := float(i) / float(sample_rate)
		var freq := lerpf(56.0, 34.0, clampf(t / duration, 0.0, 1.0))
		phase += TAU * freq / float(sample_rate)
		var attack := clampf(t / 0.008, 0.0, 1.0)
		var decay := exp(-t * 20.0)
		var wave := sin(phase) * 0.82 + sin(phase * 2.0) * 0.18
		var s := clampi(int(round(wave * attack * decay * 28000.0)), -32767, 32767)
		data[i * 2] = s & 0xFF
		data[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = data
	return wav

func _build_player_step_stream() -> AudioStreamWAV:
	var sample_rate := 22050
	var duration := 0.085
	var total_samples := int(sample_rate * duration)
	var data := PackedByteArray()
	data.resize(total_samples * 2)
	var phase := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 40771
	for i in range(total_samples):
		var t := float(i) / float(sample_rate)
		var thud_freq := lerpf(155.0, 58.0, clampf(t / duration, 0.0, 1.0))
		phase += TAU * thud_freq / float(sample_rate)
		var env := clampf(t / 0.004, 0.0, 1.0) * exp(-t * 42.0)
		var grit_env := clampf(t / 0.003, 0.0, 1.0) * exp(-t * 55.0)
		var wave := sin(phase) * 0.68 + rng.randf_range(-1.0, 1.0) * 0.32 * (grit_env / maxf(0.001, env))
		var s := clampi(int(round(wave * env * 26000.0)), -32767, 32767)
		data[i * 2] = s & 0xFF
		data[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = data
	return wav

func _build_impact_ping_stream() -> AudioStreamWAV:
	var sample_rate := 22050
	var duration := 0.075
	var total_samples := int(sample_rate * duration)
	var data := PackedByteArray()
	data.resize(total_samples * 2)
	var p1 := 0.0
	var p2 := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 91823
	for i in range(total_samples):
		var t := float(i) / float(sample_rate)
		p1 += TAU * lerpf(1920.0, 980.0, clampf(t / duration, 0.0, 1.0)) / float(sample_rate)
		p2 += TAU * 2890.0 / float(sample_rate)
		var env := clampf(t / 0.002, 0.0, 1.0) * exp(-t * 56.0)
		var wave := (sin(p1) * 0.55 + sin(p2) * 0.30 + rng.randf_range(-0.35, 0.35))
		var s := clampi(int(round(wave * env * 22000.0)), -32767, 32767)
		data[i * 2] = s & 0xFF
		data[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = data
	return wav

func _pick_variant(cue: String) -> AudioStream:
	if not _sfx_variants.has(cue):
		return null
	var variants: Array = _sfx_variants[cue]
	var n := variants.size()
	if n == 0:
		return null
	if n == 1:
		return variants[0] as AudioStream
	var last_i := int(_last_variant_idx.get(cue, -1))
	var idx := randi() % n
	if idx == last_i:
		idx = (idx + 1 + (randi() % (n - 1))) % n
	_last_variant_idx[cue] = idx
	return variants[idx] as AudioStream

func play_player_step(is_sprinting: bool, is_stealth: bool = false, indoors: bool = false) -> void:
	if is_muted or sfx_volume <= 0.005 or DisplayServer.get_name() == "headless":
		return
	var step_cue := "step_indoor" if indoors else "step_asphalt"
	var stream: AudioStream = _pick_variant(step_cue)
	if stream == null:
		stream = _player_step_stream
	if stream == null:
		return
	var now_ms := Time.get_ticks_msec()
	var min_gap := 150 if is_sprinting else 230
	if now_ms - int(_last_cue_msec.get("player_step", -1000)) < min_gap:
		return
	_last_cue_msec["player_step"] = now_ms
	var base_db := -21.5 if is_stealth else (-8.5 if is_sprinting else -13.5)
	var pitch_base := (0.97 if indoors else 1.02) + (0.06 if is_sprinting else (-0.07 if is_stealth else 0.0))
	var target_player: AudioStreamPlayer = _acquire_pool_player()
	if target_player:
		target_player.stream = stream
		target_player.pitch_scale = clampf(pitch_base + randf_range(-0.07, 0.07), 0.70, 1.40)
		target_player.volume_db = _scaled_sfx_db(base_db)
		target_player.play()

func play_wall_impact(is_ricochet: bool = false) -> void:
	if is_muted or sfx_volume <= 0.005 or DisplayServer.get_name() == "headless":
		return
	var impact_cue := "ricochet" if is_ricochet else "wall_impact"
	var stream: AudioStream = _pick_variant(impact_cue)
	if stream == null:
		stream = _impact_ping_stream
	if stream == null:
		return
	var now_ms := Time.get_ticks_msec()
	if now_ms - int(_last_cue_msec.get("wall_impact", -1000)) < 45:
		return
	_last_cue_msec["wall_impact"] = now_ms
	var target_player: AudioStreamPlayer = _acquire_pool_player()
	if target_player:
		target_player.stream = stream
		target_player.pitch_scale = clampf((1.08 if is_ricochet else 0.96) + randf_range(-0.08, 0.08), 0.65, 1.45)
		target_player.volume_db = _scaled_sfx_db(-7.5 if is_ricochet else -10.0)
		target_player.play()

func _acquire_pool_player() -> AudioStreamPlayer:
	for p in _pool:
		if not p.playing:
			return p
	if not _pool.is_empty():
		var fallback := _pool[0]
		_pool.remove_at(0)
		_pool.append(fallback)
		fallback.stop()
		return fallback
	return null

func play_heartbeat(intensity: float, is_dub: bool = false) -> void:
	if is_muted or sfx_volume <= 0.005 or DisplayServer.get_name() == "headless" or intensity < 0.25 or _heartbeat_stream == null:
		return
	var frac := clampf((intensity - 0.25) / 0.75, 0.0, 1.0)
	var vol_db := _scaled_sfx_db(lerpf(-16.0, -5.0, frac) - (2.0 if is_dub else 0.0))
	var pitch := 1.12 if is_dub else 0.95
	for p in _pool:
		if not p.playing:
			p.stream = _heartbeat_stream
			p.pitch_scale = pitch
			p.volume_db = vol_db
			p.play()
			return

func play(cue: String, pitch_jitter: float = 0.08, vol_db: float = -4.0, base_pitch: float = -1.0) -> void:
	if is_muted or sfx_volume <= 0.005 or DisplayServer.get_name() == "headless":
		return
	var now_ms := Time.get_ticks_msec()
	if cue == "zombie_step":
		if now_ms - int(_last_cue_msec.get(cue, -1000)) < 350:
			return
		_last_cue_msec[cue] = now_ms
	elif cue == "hit" or cue == "zombie_hit":
		if now_ms - int(_last_cue_msec.get("hit_impact", -1000)) < 35:
			return
		_last_cue_msec["hit_impact"] = now_ms
	var stream: AudioStream = null
	if _sfx_variants.has(cue):
		var variants: Array = _sfx_variants[cue]
		if not variants.is_empty():
			stream = variants[randi() % variants.size()]
	elif _sfx.has(cue):
		stream = _sfx[cue]
	if stream == null:
		return
	var jitter := maxf(0.08, pitch_jitter) if pitch_jitter > 0.0 else 0.08
	var pitch_center := base_pitch if base_pitch > 0.0 else float(SFX_BASE_PITCH.get(cue, 1.0))
	var p := _acquire_pool_player()
	if p:
		p.stream = stream
		p.pitch_scale = clampf(pitch_center + randf_range(-jitter, jitter), 0.45, 1.75)
		p.volume_db = _scaled_sfx_db(vol_db)
		p.play()

func play_thunder() -> void:
	if is_muted or sfx_volume <= 0.005 or DisplayServer.get_name() == "headless":
		return
	var stream: AudioStream = null
	if _sfx_variants.has("thunder") and not (_sfx_variants["thunder"] as Array).is_empty():
		var variants: Array = _sfx_variants["thunder"]
		stream = variants[randi() % variants.size()]
	else:
		stream = _sfx.get("explosion")
	if stream == null:
		return
	for p in _pool:
		if not p.playing:
			p.stream = stream
			p.pitch_scale = randf_range(0.92, 1.08)
			p.volume_db = _scaled_sfx_db(-3.0)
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
	_bgm_fade_tween.parallel().tween_property(_bgm_alt_player, "volume_db", _scaled_bgm_db(-14.0), 1.2)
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
		_bgm_player.volume_db = _scaled_bgm_db(-13.0)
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
		_bgm_player.volume_db = _scaled_bgm_db(-14.0)
		_bgm_player.stream = stream
		_bgm_player.play()

func toggle_mute() -> bool:
	is_muted = not is_muted
	if not AdManager.ad_active:
		AudioServer.set_bus_mute(0, is_muted or _tab_hidden)
	if _bgm_player:
		_bgm_player.stream_paused = is_muted
	if _bgm_alt_player:
		_bgm_alt_player.stream_paused = is_muted
	if _rain_player:
		_rain_player.stream_paused = is_muted
	if _chopper_player:
		_chopper_player.stream_paused = is_muted
	if _radio_player and is_muted:
		_radio_player.stop()
	return is_muted

func _exit_tree() -> void:
	if _bgm_fade_tween and _bgm_fade_tween.is_valid():
		_bgm_fade_tween.kill()
	_bgm_fade_tween = null
	for p in _pool:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	if is_instance_valid(_bgm_player):
		_bgm_player.stop()
		_bgm_player.stream = null
	if is_instance_valid(_bgm_alt_player):
		_bgm_alt_player.stop()
		_bgm_alt_player.stream = null
	if is_instance_valid(_rain_player):
		_rain_player.stop()
		_rain_player.stream = null
	if is_instance_valid(_chopper_player):
		_chopper_player.stop()
		_chopper_player.stream = null
	if is_instance_valid(_radio_player):
		_radio_player.stop()
		_radio_player.stream = null
	_sfx.clear()
	_sfx_variants.clear()
	_bgm_streams.clear()
	_heartbeat_stream = null
	_player_step_stream = null
	_impact_ping_stream = null
