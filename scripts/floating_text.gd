extends Node2D

## Floating damage & pickup text spawner.

func spawn(world_pos: Vector2, text_val: String, color: Color = Color.WHITE, font_size: int = 15) -> void:
	if not get_tree() or not get_tree().current_scene:
		return
	var lbl := Label.new()
	lbl.text = text_val
	lbl.z_index = 900
	var pos := world_pos + Vector2(randf_range(-12, 12), -10)
	var cam := get_viewport().get_camera_2d()
	if is_instance_valid(cam):
		var c := cam.global_position
		pos.x = clampf(pos.x, c.x - 420.0, c.x + 360.0)
		pos.y = clampf(pos.y, c.y - 220.0, c.y + 220.0)
	lbl.global_position = pos
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 1)
	lbl.scale = Vector2(1.2, 1.2)
	if ResourceLoader.exists("res://assets/fonts/BeVietnamPro-Bold.ttf"):
		lbl.add_theme_font_override("font", load("res://assets/fonts/BeVietnamPro-Bold.ttf"))
	get_tree().current_scene.add_child(lbl)

	var tw := lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "position:y", lbl.position.y - 32.0, 0.55).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.55).set_delay(0.15)
	tw.chain().tween_callback(lbl.queue_free)
