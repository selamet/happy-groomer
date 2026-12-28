class_name ProtoHud
extends CanvasLayer
## Prototype HUD: progress at the top, completion message and restart button.

signal again_pressed

var _bar: ProgressBar
var _percent: Label
var _complete: VBoxContainer


func _ready() -> void:
	var top := VBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 90
	top.offset_right = -90
	top.offset_top = 170
	top.add_theme_constant_override("separation", 16)
	add_child(top)

	_percent = Label.new()
	_percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_percent.add_theme_font_size_override("font_size", 64)
	_percent.add_theme_color_override("font_color", Color(0.35, 0.27, 0.22))
	top.add_child(_percent)

	_bar = ProgressBar.new()
	_bar.min_value = 0.0
	_bar.max_value = 1.0
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 36)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.75)
	track.set_corner_radius_all(18)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.96, 0.52, 0.45)
	fill.set_corner_radius_all(18)
	_bar.add_theme_stylebox_override("background", track)
	_bar.add_theme_stylebox_override("fill", fill)
	top.add_child(_bar)

	_complete = VBoxContainer.new()
	_complete.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_complete.offset_top = -520
	_complete.offset_bottom = -200
	_complete.offset_left = 140
	_complete.offset_right = -140
	_complete.add_theme_constant_override("separation", 40)
	_complete.visible = false
	add_child(_complete)

	var title := Label.new()
	title.text = tr("All clean!")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 110)
	title.add_theme_color_override("font_color", Color(0.35, 0.27, 0.22))
	_complete.add_child(title)

	var again := Button.new()
	again.text = tr("Again")
	again.custom_minimum_size = Vector2(0, 150)
	again.add_theme_font_size_override("font_size", 64)
	var button_style := StyleBoxFlat.new()
	button_style.bg_color = Color(0.96, 0.52, 0.45)
	button_style.set_corner_radius_all(75)
	for state in ["normal", "hover", "pressed", "focus"]:
		again.add_theme_stylebox_override(state, button_style)
	again.add_theme_color_override("font_color", Color.WHITE)
	again.pressed.connect(func() -> void: again_pressed.emit())
	_complete.add_child(again)

	set_progress(0.0)


func set_progress(progress: float) -> void:
	_bar.value = progress
	_percent.text = "%d%%" % int(floor(progress * 100.0 + 0.0001))


func show_complete(shown: bool) -> void:
	_complete.visible = shown
