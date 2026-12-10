extends Node

## Web portal monetization wrapper (CrazyGames / Poki). Gracefully no-ops on desktop and itch.io.

var ad_active: bool = false
var _prev_paused: bool = false
var _prev_muted: bool = false
var _gameplay_active: bool = false

func _run_crazygames_after_init(js_body: String) -> void:
	JavaScriptBridge.eval("""
try {
  var run = function () {
    try {
      %s
    } catch (e) {}
  };
  if (window.__cgInitPromise && typeof window.__cgInitPromise.then === 'function') {
    window.__cgInitPromise.then(run, run);
  } else {
    run();
  }
} catch (e) {}
""" % js_body)

func notify_loading_finished() -> void:
	if not is_web_sdk_available():
		return
	_run_crazygames_after_init("if (window.CrazyGames && window.CrazyGames.SDK && window.CrazyGames.SDK.game && window.CrazyGames.SDK.game.loadingStop) window.CrazyGames.SDK.game.loadingStop();")
	JavaScriptBridge.eval("""
try {
  if (window.PokiSDK && window.PokiSDK.gameLoadingFinished) window.PokiSDK.gameLoadingFinished();
} catch(e) {}
""")

func notify_gameplay_start() -> void:
	if _gameplay_active:
		return
	_gameplay_active = true
	if not is_web_sdk_available():
		return
	_run_crazygames_after_init("if (window.CrazyGames && window.CrazyGames.SDK && window.CrazyGames.SDK.game && window.CrazyGames.SDK.game.gameplayStart) window.CrazyGames.SDK.game.gameplayStart();")
	JavaScriptBridge.eval("""
try {
  if (window.PokiSDK && window.PokiSDK.gameplayStart) window.PokiSDK.gameplayStart();
} catch(e) {}
""")

func notify_gameplay_stop() -> void:
	if not _gameplay_active:
		return
	_gameplay_active = false
	if not is_web_sdk_available():
		return
	_run_crazygames_after_init("if (window.CrazyGames && window.CrazyGames.SDK && window.CrazyGames.SDK.game && window.CrazyGames.SDK.game.gameplayStop) window.CrazyGames.SDK.game.gameplayStop();")
	JavaScriptBridge.eval("""
try {
  if (window.PokiSDK && window.PokiSDK.gameplayStop) window.PokiSDK.gameplayStop();
} catch(e) {}
""")

func notify_happytime() -> void:
	if not is_web_sdk_available():
		return
	_run_crazygames_after_init("if (window.CrazyGames && window.CrazyGames.SDK && window.CrazyGames.SDK.game && window.CrazyGames.SDK.game.happytime) window.CrazyGames.SDK.game.happytime();")

func is_web_sdk_available() -> bool:
	if not OS.has_feature("web") or not Engine.has_singleton("JavaScriptBridge"):
		return false
	var has_sdk = JavaScriptBridge.eval("""
try {
  !!((window.CrazyGames && window.CrazyGames.SDK) || window.PokiSDK);
} catch (e) {
  false;
}
""")
	return bool(has_sdk)

func request_rewarded_revive(on_reward: Callable) -> void:
	if ad_active:
		return
	if not is_web_sdk_available():
		if on_reward.is_valid():
			on_reward.call()
		return
	_begin_ad_break()
	var completed := false
	if bool(JavaScriptBridge.eval("try { Boolean(window.PokiSDK && window.PokiSDK.rewardedBreak); } catch(e) { false; }")):
		JavaScriptBridge.eval("""
try {
  window.PokiSDK.rewardedBreak().then(function(ok){ window.__agyAdResult = ok ? 1 : 0; }).catch(function(){ window.__agyAdResult = 0; });
} catch(e) {
  window.__agyAdResult = 0;
}
""")
		completed = await _await_js_ad_result()
	elif bool(JavaScriptBridge.eval("try { Boolean(window.CrazyGames && window.CrazyGames.SDK && window.CrazyGames.SDK.ad); } catch(e) { false; }")):
		_run_crazygames_after_init("window.CrazyGames.SDK.ad.requestAd('rewarded', { adStarted: function(){}, adFinished: function(){ window.__agyAdResult = 1; }, adError: function(){ window.__agyAdResult = 0; } });")
		completed = await _await_js_ad_result()
	_end_ad_break()
	if completed and on_reward.is_valid():
		on_reward.call()

func request_interstitial_break(on_done: Callable) -> void:
	if ad_active:
		return
	if not is_web_sdk_available():
		if on_done.is_valid():
			on_done.call()
		return
	_begin_ad_break()
	if bool(JavaScriptBridge.eval("try { Boolean(window.PokiSDK && window.PokiSDK.commercialBreak); } catch(e) { false; }")):
		JavaScriptBridge.eval("""
try {
  window.PokiSDK.commercialBreak().then(function(){ window.__agyAdResult = 1; }).catch(function(){ window.__agyAdResult = 1; });
} catch(e) {
  window.__agyAdResult = 1;
}
""")
		await _await_js_ad_result()
	elif bool(JavaScriptBridge.eval("try { Boolean(window.CrazyGames && window.CrazyGames.SDK && window.CrazyGames.SDK.ad); } catch(e) { false; }")):
		_run_crazygames_after_init("window.CrazyGames.SDK.ad.requestAd('midgame', { adStarted: function(){}, adFinished: function(){ window.__agyAdResult = 1; }, adError: function(){ window.__agyAdResult = 1; } });")
		await _await_js_ad_result()
	_end_ad_break()
	if on_done.is_valid():
		on_done.call()

func _begin_ad_break() -> void:
	ad_active = true
	_prev_paused = get_tree().paused
	_prev_muted = AudioServer.is_bus_mute(0)
	get_tree().paused = true
	AudioServer.set_bus_mute(0, true)
	if OS.has_feature("web") and Engine.has_singleton("JavaScriptBridge"):
		JavaScriptBridge.eval("window.__agyAdResult = -1;")

func _end_ad_break() -> void:
	ad_active = false
	AudioServer.set_bus_mute(0, _prev_muted)
	get_tree().paused = _prev_paused

func _await_js_ad_result() -> bool:
	var elapsed := 0.0
	while elapsed < 120.0:
		await get_tree().create_timer(0.1, true).timeout
		elapsed += 0.1
		var res := int(JavaScriptBridge.eval("""
try {
  typeof window.__agyAdResult === 'number' ? window.__agyAdResult : -1;
} catch(e) {
  -1;
}
"""))
		if res >= 0:
			return res == 1
	return false
