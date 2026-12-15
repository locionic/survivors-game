extends Node

## Global + Local Daily Outbreak Top-50 Leaderboard Client (Cloudflare Worker + KV + offline fallback).

signal leaderboard_updated(date_label: String, entries: Array, is_online: bool, player_rank: int)
signal submission_completed(ok: bool, rank: int)

const DEFAULT_API_URL: String = ""

var _cached_by_date: Dictionary = {}
var _online_by_date: Dictionary = {}
var _active_requests: Array[HTTPRequest] = []

func _ready() -> void:
	if not GameData.run_ended.is_connected(_on_run_ended):
		GameData.run_ended.connect(_on_run_ended)

func _on_run_ended(victory: bool) -> void:
	submit_run_telemetry(victory)

func submit_run_telemetry(victory: bool) -> void:
	var base_url: String = get_api_url()
	if base_url.is_empty() or DisplayServer.get_name() == "headless" or GameData.run_time < 5.0:
		return
	var payload: Dictionary = {
		"operator": GameData.selected_operator,
		"district": GameData.selected_district,
		"wave": GameData.current_wave,
		"kills": GameData.run_kills,
		"victory": victory,
		"is_daily": GameData.is_daily_outbreak,
		"duration_sec": int(round(GameData.run_time)),
		"version": GameData.GAME_VERSION,
	}
	var req: HTTPRequest = HTTPRequest.new()
	req.timeout = 4.0
	add_child(req)
	_active_requests.append(req)
	req.request_completed.connect(func(_result: int, _response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
		_cleanup_request(req)
	)
	var headers: PackedStringArray = PackedStringArray(["Content-Type: application/json"])
	var err: Error = req.request("%s/api/telemetry" % base_url, headers, HTTPClient.METHOD_POST, JSON.stringify(payload))
	if err != OK:
		_cleanup_request(req)

func get_api_url() -> String:
	if OS.has_feature("web") and Engine.has_singleton("JavaScriptBridge"):
		var web_url := str(JavaScriptBridge.eval("try { String(window.Z_SURVIVOR_LEADERBOARD_URL || ''); } catch(e) { ''; }")).strip_edges()
		if not web_url.is_empty():
			return web_url.trim_suffix("/")
	var cfg_url := str(ProjectSettings.get_setting("z_survivor/leaderboard_url", DEFAULT_API_URL)).strip_edges()
	return cfg_url.trim_suffix("/")

func get_merged_entries(date_label: String) -> Array:
	var target_date := date_label if not date_label.is_empty() else str(GameData.get_utc_daily_seed_info()["label"])
	var by_client: Dictionary = {}
	var remote_list: Variant = _cached_by_date.get(target_date, [])
	if remote_list is Array:
		for raw_item in remote_list:
			if raw_item is Dictionary:
				var cid := str(raw_item.get("client_id", ""))
				if not cid.is_empty():
					by_client[cid] = raw_item.duplicate()
	var local_list: Variant = GameData.local_daily_scores.get(target_date, [])
	if local_list is Array:
		for raw_local in local_list:
			if raw_local is Dictionary:
				var lcid := str(raw_local.get("client_id", ""))
				if lcid.is_empty():
					continue
				if by_client.has(lcid):
					var prev: Dictionary = by_client[lcid]
					if int(raw_local.get("score", 0)) > int(prev.get("score", 0)):
						by_client[lcid] = raw_local.duplicate()
				else:
					by_client[lcid] = raw_local.duplicate()
	var merged: Array = []
	for k in by_client.keys():
		merged.append(by_client[k])
	merged.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa := int(a.get("score", 0))
		var sb := int(b.get("score", 0))
		if sa != sb:
			return sa > sb
		var wa := int(a.get("wave", 0))
		var wb := int(b.get("wave", 0))
		if wa != wb:
			return wa > wb
		return int(a.get("kills", 0)) > int(b.get("kills", 0))
	)
	if merged.size() > 50:
		merged.resize(50)
	return merged

func get_player_rank(date_label: String) -> int:
	GameData.ensure_player_identity()
	var entries := get_merged_entries(date_label)
	for i in range(entries.size()):
		if str((entries[i] as Dictionary).get("client_id", "")) == GameData.leaderboard_client_id:
			return i + 1
	return -1

func fetch_daily_leaderboard(date_label: String = "") -> void:
	GameData.ensure_player_identity()
	var target_date := date_label if not date_label.is_empty() else str(GameData.get_utc_daily_seed_info()["label"])
	var initial_entries := get_merged_entries(target_date)
	var initial_online := bool(_online_by_date.get(target_date, false))
	emit_signal("leaderboard_updated", target_date, initial_entries, initial_online, get_player_rank(target_date))

	var base_url := get_api_url()
	if base_url.is_empty() or DisplayServer.get_name() == "headless":
		return
	var req := HTTPRequest.new()
	req.timeout = 6.0
	add_child(req)
	_active_requests.append(req)
	req.request_completed.connect(func(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray):
		_cleanup_request(req)
		if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
			emit_signal("leaderboard_updated", target_date, get_merged_entries(target_date), false, get_player_rank(target_date))
			return
		var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
		if parsed is Dictionary and bool(parsed.get("ok", false)) and parsed.get("entries") is Array:
			_cached_by_date[target_date] = parsed["entries"]
			_online_by_date[target_date] = true
			emit_signal("leaderboard_updated", target_date, get_merged_entries(target_date), true, get_player_rank(target_date))
	)
	var url := "%s/api/daily?date=%s" % [base_url, target_date.uri_encode()]
	var err := req.request(url)
	if err != OK:
		_cleanup_request(req)

func record_and_submit_daily_run(victory: bool, score: int) -> int:
	GameData.ensure_player_identity()
	var target_date := GameData.daily_seed_label if not GameData.daily_seed_label.is_empty() else str(GameData.get_utc_daily_seed_info()["label"])
	var entry := {
		"client_id": GameData.leaderboard_client_id,
		"callsign": GameData.player_callsign,
		"operator": GameData.selected_operator,
		"district": GameData.selected_district,
		"score": score,
		"wave": GameData.current_wave,
		"kills": GameData.run_kills,
		"streak": GameData.best_kill_streak,
		"victory": victory,
		"date": target_date,
	}
	var rank := GameData.record_local_daily_score(entry)
	GameData.last_daily_rank = rank
	emit_signal("leaderboard_updated", target_date, get_merged_entries(target_date), bool(_online_by_date.get(target_date, false)), rank)

	var base_url := get_api_url()
	if base_url.is_empty() or DisplayServer.get_name() == "headless":
		emit_signal("submission_completed", false, rank)
		return rank

	var req := HTTPRequest.new()
	req.timeout = 6.0
	add_child(req)
	_active_requests.append(req)
	req.request_completed.connect(func(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray):
		_cleanup_request(req)
		if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
			emit_signal("submission_completed", false, rank)
			return
		var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
		if parsed is Dictionary and bool(parsed.get("ok", false)):
			if parsed.get("entries") is Array:
				_cached_by_date[target_date] = parsed["entries"]
			_online_by_date[target_date] = true
			var global_rank := int(parsed.get("rank", rank))
			if global_rank > 0:
				GameData.last_daily_rank = global_rank
			emit_signal("leaderboard_updated", target_date, get_merged_entries(target_date), true, GameData.last_daily_rank)
			emit_signal("submission_completed", true, GameData.last_daily_rank)
		else:
			emit_signal("submission_completed", false, rank)
	)
	var headers := PackedStringArray(["Content-Type: application/json"])
	var err := req.request("%s/api/daily/submit" % base_url, headers, HTTPClient.METHOD_POST, JSON.stringify(entry))
	if err != OK:
		_cleanup_request(req)
		emit_signal("submission_completed", false, rank)
	return rank

func _cleanup_request(req: HTTPRequest) -> void:
	_active_requests.erase(req)
	if is_instance_valid(req):
		req.queue_free()

func _exit_tree() -> void:
	for req in _active_requests:
		if is_instance_valid(req):
			req.cancel_request()
			req.queue_free()
	_active_requests.clear()
