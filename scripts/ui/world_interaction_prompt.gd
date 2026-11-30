class_name WorldInteractionPrompt
extends Node2D

var canvas_layer: CanvasLayer
var panel: PanelContainer
var label: Label
var _prompt_text := ""
var _prompt_color := Color("#FDE68A")
var _prompt_width := 240.0

func configure(text: String, width: float = 240.0, text_color: Color = Color("#FDE68A")) -> void:
	_prompt_text = text
	_prompt_width = width
	_prompt_color = text_color
	_update_label()

func set_prompt(text: String, text_color: Color = Color("#FDE68A")) -> void:
	_prompt_text = text
	_prompt_color = text_color
	_update_label()

func set_active(active: bool) -> void:
	visible = active
	if is_instance_valid(panel):
		panel.visible = active

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_instance_valid(panel) and not visible:
		panel.visible = false

func _ready() -> void:
	canvas_layer = CanvasLayer.new()
	canvas_layer.layer = 6
	add_child(canvas_layer)

	panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(_prompt_width, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.04, 0.06, 0.94)
	style.border_color = Color("#64748B")
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	panel.add_theme_stylebox_override("panel", style)
	canvas_layer.add_child(panel)

	label = Label.new()
	label.custom_minimum_size = Vector2(maxf(40.0, _prompt_width - 18.0), 0.0)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 11)
	if UITheme.bold_font():
		label.add_theme_font_override("font", UITheme.bold_font())
	panel.add_child(label)
	_update_label()
	_update_screen_position()

func _process(_delta: float) -> void:
	_update_screen_position()

func _update_label() -> void:
	if not is_instance_valid(label):
		return
	label.text = _prompt_text
	label.add_theme_color_override("font_color", _prompt_color)
	if is_instance_valid(panel):
		panel.reset_size()

func _update_screen_position() -> void:
	if not is_instance_valid(panel):
		return
	panel.visible = visible
	if not visible:
		return
	var screen_position: Vector2 = get_viewport().get_canvas_transform() * global_position
	panel.position = screen_position - panel.size * 0.5
	var viewport_rect := get_viewport().get_visible_rect()
	panel.visible = viewport_rect.intersects(Rect2(panel.position, panel.size))

func fits_viewport() -> bool:
	if not is_instance_valid(panel):
		return false
	var screen_position: Vector2 = get_viewport().get_canvas_transform() * global_position
	return get_viewport().get_visible_rect().has_point(screen_position)
