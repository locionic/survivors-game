class_name DebugPinTool
extends CanvasLayer

## Dev-only F8 Spatial Bug-Pin & Context Dump overlay.
## Active only when OS.is_debug_build() is true.

const HISTORY_INTERVAL: float = 0.5
const MAX_HISTORY_SNAPSHOTS: int = 30
const NEARBY_RADIUS: float = 260.0
const PINS_DIR: String = "user://qa_pins"

var _arena: Node = null
var _history: Array[Dictionary] = []
var _sample_timer: float = 0.0
var _is_open: bool = false
var _was_paused: bool = false
var _captured_image: Image = null
var _has_pin: bool = false
var _pin_screen_pos: Vector2 = Vector2.ZERO
var _pin_world_pos: Vector2 = Vector2.ZERO
var _toast_timer: float = 0.0

var _overlay_root: Control
var _marker_canvas: Control
var _modal: PanelContainer
var _coords_label: Label
var _comment_input: LineEdit
var _save_btn: Button
var _cancel_btn: Button
var _toast_panel: PanelContainer
var _toast_label: Label

func setup(arena_node: Node) -> void:
	_arena = arena_node

func _ready() -> void:
	if not OS.is_debug_build():
		queue_free()
		return
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()

func _build_ui() -> void:
	_overlay_root = Control.new()
	_overlay_root.name = "DebugPinOverlay"
	_overlay_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay_root.visible = false
	_overlay_root.gui_input.connect(_on_overlay_gui_input)
	add_child(_overlay_root)

	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.02, 0.04, 0.08, 0.28)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_root.add_child(backdrop)

	_marker_canvas = Control.new()
	_marker_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_marker_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marker_canvas.draw.connect(_draw_pin_marker)
	_overlay_root.add_child(_marker_canvas)

	_modal = PanelContainer.new()
	_modal.anchor_left = 0.5
	_modal.anchor_right = 0.5
	_modal.anchor_top = 1.0
	_modal.anchor_bottom = 1.0
	_modal.offset_left = -210.0
	_modal.offset_right = 210.0
	_modal.offset_top = -156.0
	_modal.offset_bottom = -18.0
	_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.09, 0.14, 0.94)
	style.border_color = Color("#38BDF8")
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(12)
	_modal.add_theme_stylebox_override("panel", style)
	_overlay_root.add_child(_modal)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_modal.add_child(vbox)

	var title := Label.new()
	title.text = "QA BUG PIN (F8) — PAUSED"
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color("#38BDF8"))
	vbox.add_child(title)

	_coords_label = Label.new()
	_coords_label.text = "Click anywhere on screen to drop pin..."
	_coords_label.add_theme_font_size_override("font_size", 12)
	_coords_label.add_theme_color_override("font_color", Color("#CBD5E1"))
	vbox.add_child(_coords_label)

	_comment_input = LineEdit.new()
	_comment_input.placeholder_text = "Describe bug or expected behavior..."
	_comment_input.text_submitted.connect(func(_t: String): _on_save_pressed())
	vbox.add_child(_comment_input)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	vbox.add_child(btn_row)

	_cancel_btn = Button.new()
	_cancel_btn.text = "Cancel (Esc)"
	_cancel_btn.pressed.connect(close_overlay)
	btn_row.add_child(_cancel_btn)

	_save_btn = Button.new()
	_save_btn.text = "Save Pin"
	_save_btn.disabled = true
	_save_btn.pressed.connect(_on_save_pressed)
	btn_row.add_child(_save_btn)

	_toast_panel = PanelContainer.new()
	_toast_panel.anchor_left = 0.5
	_toast_panel.anchor_right = 0.5
	_toast_panel.anchor_top = 0.0
	_toast_panel.anchor_bottom = 0.0
	_toast_panel.offset_left = -240.0
	_toast_panel.offset_right = 240.0
	_toast_panel.offset_top = 16.0
	_toast_panel.offset_bottom = 54.0
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.visible = false
	var toast_style := StyleBoxFlat.new()
	toast_style.bg_color = Color(0.05, 0.12, 0.10, 0.92)
	toast_style.border_color = Color("#22C55E")
	toast_style.set_border_width_all(1)
	toast_style.set_corner_radius_all(6)
	toast_style.set_content_margin_all(8)
	_toast_panel.add_theme_stylebox_override("panel", toast_style)
	add_child(_toast_panel)

	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 12)
	_toast_label.add_theme_color_override("font_color", Color("#BBF7D0"))
	_toast_panel.add_child(_toast_label)

func _process(delta: float) -> void:
	if not OS.is_debug_build():
		return
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and is_instance_valid(_toast_panel):
			_toast_panel.visible = false
	if _is_open:
		return
	if not is_instance_valid(_arena) or not GameData.is_run_active or get_tree().paused:
		return
	_sample_timer += delta
	if _sample_timer >= HISTORY_INTERVAL:
		_sample_timer -= HISTORY_INTERVAL
		record_snapshot(capture_run_state())

func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		var key_ev := event as InputEventKey
		if key_ev.keycode == KEY_F8:
			if not _is_open and GameData.is_run_active:
				open_overlay()
				get_viewport().set_input_as_handled()
		elif key_ev.keycode == KEY_ESCAPE and _is_open:
			close_overlay()
			get_viewport().set_input_as_handled()

func _on_overlay_gui_input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_pin_screen_pos = mb.position
			_pin_world_pos = screen_to_world(_pin_screen_pos)
			_has_pin = true
			_save_btn.disabled = false
			_coords_label.text = "World: (%.1f, %.1f)  |  Screen: (%.0f, %.0f)" % [
				_pin_world_pos.x, _pin_world_pos.y, _pin_screen_pos.x, _pin_screen_pos.y
			]
			_marker_canvas.queue_redraw()
			_comment_input.grab_focus()

func _draw_pin_marker() -> void:
	if not _has_pin:
		return
	var p := _pin_screen_pos
	var accent := Color("#F43F5E")
	_marker_canvas.draw_circle(p, 14.0, Color(accent.r, accent.g, accent.b, 0.22))
	_marker_canvas.draw_arc(p, 14.0, 0.0, TAU, 24, accent, 2.0)
	_marker_canvas.draw_line(p + Vector2(-20, 0), p + Vector2(20, 0), accent, 1.5)
	_marker_canvas.draw_line(p + Vector2(0, -20), p + Vector2(0, 20), accent, 1.5)
	_marker_canvas.draw_circle(p, 3.5, Color.WHITE)

func screen_to_world(screen_pos: Vector2) -> Vector2:
	if is_instance_valid(_arena) and _arena.get_viewport() != null:
		var xform: Transform2D = _arena.get_viewport().get_canvas_transform()
		return xform.affine_inverse() * screen_pos
	return screen_pos

func open_overlay() -> void:
	if not OS.is_debug_build() or _is_open:
		return
	var vp := get_viewport()
	if vp != null and vp.get_texture() != null:
		_captured_image = vp.get_texture().get_image()
	else:
		_captured_image = null
	_was_paused = get_tree().paused
	get_tree().paused = true
	_is_open = true
	_has_pin = false
	_comment_input.text = ""
	_save_btn.disabled = true
	_coords_label.text = "Click anywhere on screen to drop pin..."
	_overlay_root.visible = true
	_marker_canvas.queue_redraw()

func close_overlay() -> void:
	if not _is_open:
		return
	_is_open = false
	_overlay_root.visible = false
	_captured_image = null
	get_tree().paused = _was_paused

func _on_save_pressed() -> void:
	if not _has_pin:
		return
	var result := save_pin(_pin_world_pos, _pin_screen_pos, _comment_input.text.strip_edges())
	close_overlay()
	_show_toast("Saved %s (copied to clipboard)" % str(result.get("pin_id", "")))

func _show_toast(msg: String) -> void:
	if not is_instance_valid(_toast_panel) or not is_instance_valid(_toast_label):
		return
	_toast_label.text = msg
	_toast_panel.visible = true
	_toast_timer = 2.8

func record_snapshot(snapshot: Dictionary) -> void:
	_history.append(snapshot)
	while _history.size() > MAX_HISTORY_SNAPSHOTS:
		_history.remove_at(0)

func get_history() -> Array[Dictionary]:
	return _history.duplicate(true)

func clear_history() -> void:
	_history.clear()
	_sample_timer = 0.0

func _vec_dict(v: Vector2) -> Dictionary:
	return {"x": snappedf(v.x, 0.1), "y": snappedf(v.y, 0.1)}

func _get_active_weapon_id(player_node: Node) -> String:
	if not is_instance_valid(player_node):
		return ""
	var slots = player_node.get("_gun_slots")
	var slot_idx: int = int(player_node.get("selected_weapon_slot"))
	if slots is Array and slot_idx >= 0 and slot_idx < slots.size():
		return str(slots[slot_idx].get("id", ""))
	return ""

func capture_run_state() -> Dictionary:
	var player_node: Node2D = _arena.get("player") as Node2D if is_instance_valid(_arena) else null
	var player_pos := Vector2.ZERO
	var player_hp := 0.0
	var active_weapon := ""
	if is_instance_valid(player_node):
		player_pos = player_node.global_position
		player_hp = float(player_node.get("hp"))
		active_weapon = _get_active_weapon_id(player_node)

	var nearest_house: Variant = null
	var nearest_dist := INF
	if is_instance_valid(_arena):
		var houses = _arena.get("_houses")
		if houses is Array:
			for h in houses:
				if not is_instance_valid(h):
					continue
				var d := player_pos.distance_to((h as Node2D).global_position)
				if d < nearest_dist:
					nearest_dist = d
					nearest_house = {
						"label": str(h.get("house_label")),
						"distance": snappedf(d, 0.1)
					}

	var live_zombies := 0
	if is_instance_valid(_arena) and _arena.has_method("get_total_remaining_zombie_count"):
		live_zombies = int(_arena.call("get_total_remaining_zombie_count"))

	return {
		"wave": GameData.current_wave,
		"phase": str(_arena.get("phase")) if is_instance_valid(_arena) else "",
		"time_of_day": snappedf(GameData.time_of_day, 0.01),
		"district": GameData.selected_district,
		"blackout_active": bool(_arena.get("_blackout_active")) if is_instance_valid(_arena) else false,
		"noise": snappedf(GameData.noiseRating, 0.1),
		"player_pos": _vec_dict(player_pos),
		"player_hp": snappedf(player_hp, 0.1),
		"active_weapon": active_weapon,
		"live_zombies": live_zombies,
		"nearest_house": nearest_house
	}

func _zombie_state_name(ai_state: int) -> String:
	match ai_state:
		Zombie.AIState.IDLE:
			return "IDLE"
		Zombie.AIState.WANDER:
			return "WANDER"
		Zombie.AIState.INVESTIGATE:
			return "INVESTIGATE"
		Zombie.AIState.CHASE:
			return "CHASE"
		_:
			return str(ai_state)

func collect_nearby_entities(world_pos: Vector2, radius: float = NEARBY_RADIUS) -> Dictionary:
	var zombies_out: Array[Dictionary] = []
	var houses_out: Array[Dictionary] = []
	var crates_out: Array[Dictionary] = []
	var containers_out: Array[Dictionary] = []
	var tree := get_tree()
	if tree == null:
		return {"zombies": zombies_out, "houses": houses_out, "crates": crates_out, "containers": containers_out}

	for z in tree.get_nodes_in_group("zombies"):
		if not is_instance_valid(z) or bool(z.get("is_dead")):
			continue
		var z_node := z as Node2D
		var dist := z_node.global_position.distance_to(world_pos)
		if dist <= radius:
			zombies_out.append({
				"kind": str(z.get("kind")),
				"state": _zombie_state_name(int(z.get("ai_state"))),
				"hp": snappedf(float(z.get("hp")), 0.1),
				"max_hp": snappedf(float(z.get("max_hp")), 0.1),
				"pos": _vec_dict(z_node.global_position),
				"distance": snappedf(dist, 0.1)
			})

	for h in tree.get_nodes_in_group("houses"):
		if not is_instance_valid(h):
			continue
		var h_node := h as Node2D
		var dist := h_node.global_position.distance_to(world_pos)
		if dist <= radius:
			var barricade = h.get("_barricade")
			var barricade_hp := float(barricade.get("hp")) if is_instance_valid(barricade) else 0.0
			houses_out.append({
				"label": str(h.get("house_label")),
				"door_open": bool(h.get("door_open")),
				"door_hp": snappedf(float(h.get("door_hp")), 0.1),
				"barricade_hp": snappedf(barricade_hp, 0.1),
				"pos": _vec_dict(h_node.global_position),
				"distance": snappedf(dist, 0.1)
			})

	var seen_crates: Dictionary = {}
	for group_name in ["crates", "airdrops", "explosive_barrels"]:
		for c in tree.get_nodes_in_group(group_name):
			if not is_instance_valid(c):
				continue
			var cid := c.get_instance_id()
			if seen_crates.has(cid):
				continue
			seen_crates[cid] = true
			var c_node := c as Node2D
			var dist := c_node.global_position.distance_to(world_pos)
			if dist <= radius:
				crates_out.append({
					"loot_theme": str(c.get("loot_theme")),
					"is_barrel": bool(c.get("is_barrel")),
					"is_airdrop": bool(c.get("is_airdrop")),
					"hp": snappedf(float(c.get("hp")), 0.1),
					"is_broken": bool(c.get("is_broken")),
					"pos": _vec_dict(c_node.global_position),
					"distance": snappedf(dist, 0.1)
				})

	for cont in tree.get_nodes_in_group("searchable_containers"):
		if not is_instance_valid(cont):
			continue
		var cont_node := cont as Node2D
		var dist := cont_node.global_position.distance_to(world_pos)
		if dist <= radius:
			containers_out.append({
				"display_name": str(cont.get("display_name")),
				"loot_theme": str(cont.get("loot_theme")),
				"searched": bool(cont.get("_searched")),
				"pos": _vec_dict(cont_node.global_position),
				"distance": snappedf(dist, 0.1)
			})

	return {
		"zombies": zombies_out,
		"houses": houses_out,
		"crates": crates_out,
		"containers": containers_out
	}

func save_pin(world_pos: Vector2, screen_pos: Vector2, comment: String) -> Dictionary:
	DirAccess.make_dir_recursive_absolute(PINS_DIR)
	var ts_utc := Time.get_datetime_string_from_system(true)
	var pin_id := "pin_%s_%03d" % [ts_utc.replace(":", "-").replace("T", "_"), randi() % 1000]
	var png_path := "%s/%s.png" % [PINS_DIR, pin_id]
	var json_path := "%s/%s.json" % [PINS_DIR, pin_id]

	if _captured_image != null:
		_captured_image.save_png(png_path)

	var payload := {
		"pin_id": pin_id,
		"timestamp_utc": ts_utc + "Z",
		"comment": comment,
		"world_pos": _vec_dict(world_pos),
		"screen_pos": _vec_dict(screen_pos),
		"run_state": capture_run_state(),
		"nearby_entities": collect_nearby_entities(world_pos, NEARBY_RADIUS),
		"history": get_history()
	}

	var f := FileAccess.open(json_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload, "\t"))
		f.close()

	var global_json := ProjectSettings.globalize_path(json_path)
	if DisplayServer.get_name() != "headless":
		DisplayServer.clipboard_set("%s (%s)" % [pin_id, global_json])

	return {
		"pin_id": pin_id,
		"json_path": json_path,
		"png_path": png_path,
		"payload": payload
	}
