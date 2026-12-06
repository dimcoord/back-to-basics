class_name MinigameHUD
extends CanvasLayer

const DOT_COUNT: int = 4
const HABIT_COLOR := Color(1.0, 0.45, 0.35)
const GOOD_COLOR := Color(0.45, 1.0, 0.6)
const SCORE_COLOR := Color(1.0, 0.85, 0.3)

var _root: Control
var _score_bar: ProgressBar
var _score_label: Label
var _dots: Array[Panel] = []
var _dot_index: int = 0
var _dot_row: HBoxContainer
## Bila false, kotak beat tidak berkedip (mis. sebelum gameplay dimulai).
var _beat_visuals_enabled: bool = true

var _habit_panel: PanelContainer
var _habit_title: Label
var _habit_bark: Label
var _habit_gauge: ProgressBar
var _habit_hint: Label

var _bark_label: Label
var _bark_tween: Tween

var _popup: Label
var _popup_tween: Tween

var _result_panel: Control
var _result_grade: Label
var _result_score: Label
var _replay_button: Button

var _countdown_label: Label
var _practice_label: Label
var _fade_rect: ColorRect

func _ready() -> void:
	layer = 20
	_build()
	if not RhythmClock.beat.is_connected(_on_beat):
		RhythmClock.beat.connect(_on_beat)

func setup(title: String, _habit_name: String) -> void:
	_habit_title.text = "%s" % title.to_upper()

# ---------------------------------------------------------------- build

func _build() -> void:
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_build_score()
	_build_beat_dots()
	_build_habit_panel()
	_build_bark()
	_build_popup()
	_build_practice()
	_build_countdown()
	_build_result()
	_build_fade()

func _build_score() -> void:
	var holder := VBoxContainer.new()
	holder.position = Vector2(24, 20)
	holder.custom_minimum_size = Vector2(260, 0)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(holder)

	_score_label = Label.new()
	_score_label.add_theme_font_size_override("font_size", 20)
	_score_label.text = "SCORE 100"
	holder.add_child(_score_label)

	_score_bar = ProgressBar.new()
	_score_bar.min_value = 0
	_score_bar.max_value = 100
	_score_bar.value = 100
	_score_bar.show_percentage = false
	_score_bar.custom_minimum_size = Vector2(260, 18)
	holder.add_child(_score_bar)

func _build_beat_dots() -> void:
	var center := CenterContainer.new()
	_root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	center.offset_top = 18
	center.offset_bottom = 54
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(row)
	_dot_row = row

	_rebuild_dots(DOT_COUNT)

## Buat ulang kotak beat sebanyak count (mis. sesuai jumlah onset di chart).
func set_dot_count(count: int) -> void:
	_rebuild_dots(max(count, 1))

## Nyalakan/matikan kedipan kotak beat.
func set_beat_visuals_enabled(enabled: bool) -> void:
	_beat_visuals_enabled = enabled
	if not enabled:
		_reset_dot_visuals()

## Kembalikan semua kotak ke keadaan awal (redup) dan mulai dari kotak 1.
func reset_beat_visuals() -> void:
	_reset_dot_visuals()

func _reset_dot_visuals() -> void:
	for d in _dots:
		if is_instance_valid(d):
			d.modulate = Color(1, 1, 1, 0.25)
			d.scale = Vector2.ONE
	_dot_index = 0

func _rebuild_dots(count: int) -> void:
	if _dot_row == null:
		return
	for d in _dots:
		if is_instance_valid(d):
			d.queue_free()
	_dots.clear()
	_dot_index = 0
	for i in count:
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(16, 16)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.modulate = Color(1, 1, 1, 0.25)
		_dot_row.add_child(dot)
		_dots.append(dot)

func _build_habit_panel() -> void:
	var center := CenterContainer.new()
	_root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	center.offset_top = 70
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_habit_panel = PanelContainer.new()
	_habit_panel.custom_minimum_size = Vector2(420, 0)
	_habit_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_habit_panel.visible = false
	center.add_child(_habit_panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_habit_panel.add_child(box)

	_habit_title = Label.new()
	_habit_title.add_theme_font_size_override("font_size", 22)
	_habit_title.add_theme_color_override("font_color", HABIT_COLOR)
	box.add_child(_habit_title)

	_habit_bark = Label.new()
	_habit_bark.add_theme_font_size_override("font_size", 15)
	_habit_bark.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_habit_bark.custom_minimum_size = Vector2(400, 0)
	box.add_child(_habit_bark)

	_habit_gauge = ProgressBar.new()
	_habit_gauge.min_value = 0
	_habit_gauge.max_value = 100
	_habit_gauge.show_percentage = false
	_habit_gauge.custom_minimum_size = Vector2(400, 20)
	box.add_child(_habit_gauge)

	_habit_hint = Label.new()
	_habit_hint.add_theme_font_size_override("font_size", 14)
	_habit_hint.add_theme_color_override("font_color", GOOD_COLOR)
	_habit_hint.text = "Tekan [SPASI] TEPAT di beat untuk melawan!"
	box.add_child(_habit_hint)

func _build_bark() -> void:
	_bark_label = Label.new()
	_root.add_child(_bark_label)
	_bark_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_bark_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bark_label.offset_top = -110
	_bark_label.offset_bottom = -70
	_bark_label.offset_left = -300
	_bark_label.offset_right = 300
	_bark_label.add_theme_font_size_override("font_size", 18)
	_bark_label.modulate.a = 0.0

func _build_popup() -> void:
	_popup = Label.new()
	_root.add_child(_popup)
	_popup.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_popup.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_popup.add_theme_font_size_override("font_size", 28)
	_popup.modulate.a = 0.0

func _build_practice() -> void:
	_practice_label = Label.new()
	_root.add_child(_practice_label)
	_practice_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_practice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_practice_label.offset_top = -180
	_practice_label.offset_bottom = -120
	_practice_label.offset_left = -420
	_practice_label.offset_right = 420
	_practice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_practice_label.add_theme_font_size_override("font_size", 22)
	_practice_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.4))
	_practice_label.visible = false

func _build_countdown() -> void:
	_countdown_label = Label.new()
	_root.add_child(_countdown_label)
	_countdown_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_countdown_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_countdown_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_countdown_label.add_theme_font_size_override("font_size", 110)
	_countdown_label.add_theme_color_override("font_color", SCORE_COLOR)
	_countdown_label.visible = false

func _build_result() -> void:
	_result_panel = Control.new()
	_root.add_child(_result_panel)
	_result_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_result_panel.visible = false

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	_result_panel.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	_result_panel.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)

	var title := Label.new()
	title.text = "SELESAI"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	box.add_child(title)

	_result_grade = Label.new()
	_result_grade.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_grade.add_theme_font_size_override("font_size", 72)
	_result_grade.add_theme_color_override("font_color", SCORE_COLOR)
	box.add_child(_result_grade)

	_result_score = Label.new()
	_result_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_score.add_theme_font_size_override("font_size", 22)
	box.add_child(_result_score)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 18)
	box.add_child(buttons)

	_replay_button = Button.new()
	_replay_button.text = "Ulangi"
	_replay_button.custom_minimum_size = Vector2(180, 48)
	_replay_button.pressed.connect(_on_replay_pressed)
	buttons.add_child(_replay_button)

	var next_button := Button.new()
	next_button.text = "Lanjut"
	next_button.custom_minimum_size = Vector2(180, 48)
	next_button.pressed.connect(_on_next_pressed)
	buttons.add_child(next_button)

func _build_fade() -> void:
	_fade_rect = ColorRect.new()
	_root.add_child(_fade_rect)
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0, 0, 0, 0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

# ---------------------------------------------------------------- events

func _on_beat(_beat_index: int) -> void:
	if not _beat_visuals_enabled:
		return
	if _dots.is_empty():
		return
	var dot := _dots[_dot_index % _dots.size()]
	for d in _dots:
		d.modulate = Color(1, 1, 1, 0.25)
	dot.modulate = Color(1, 1, 1, 1.0)
	dot.pivot_offset = dot.size / 2.0
	var tw := create_tween()
	tw.tween_property(dot, "scale", Vector2(1.4, 1.4), 0.08)
	tw.tween_property(dot, "scale", Vector2.ONE, 0.12)
	_dot_index += 1

func set_score(value: float) -> void:
	if _score_bar == null:
		return
	_score_bar.value = clampf(value, 0, 100)
	_score_label.text = "SCORE %d" % roundi(value)
	var ratio := clampf(value / 100.0, 0.0, 1.0)
	_score_bar.modulate = Color(1.0 - ratio, ratio, 0.3, 1.0)

func show_score_delta(amount: float) -> void:
	if _popup == null:
		return
	if _popup_tween and _popup_tween.is_valid():
		_popup_tween.kill()
	_popup.position = _root.size * 0.5 + Vector2(0, -60)
	_popup.text = ("+%d" % roundi(amount)) if amount > 0 else ("%d" % roundi(amount))
	_popup.add_theme_color_override("font_color", GOOD_COLOR if amount > 0 else HABIT_COLOR)
	_popup.modulate.a = 1.0
	_popup_tween = create_tween().set_parallel(true)
	_popup_tween.tween_property(_popup, "position:y", _popup.position.y - 60, 0.7)
	_popup_tween.tween_property(_popup, "modulate:a", 0.0, 0.7)

func show_habit(title: String, bark: String) -> void:
	_habit_title.text = "KEBIASAAN LAMA: %s" % title.to_upper()
	_habit_bark.text = bark
	_habit_gauge.value = 35.0
	_habit_hint.modulate = Color(1, 1, 1, 1)
	_habit_hint.text = "Tekan [SPASI] TEPAT di beat untuk melawan!"
	_habit_hint.add_theme_color_override("font_color", GOOD_COLOR)
	_habit_panel.visible = true
	_event_pulse(_habit_panel)

func set_habit_meter(value: float) -> void:
	if _habit_gauge == null:
		return
	_habit_gauge.value = clampf(value, 0, 100)

func flash_habit_hit(grade: String) -> void:
	if _habit_hint == null:
		return
	_habit_hint.text = "%s! Tahan terus." % grade
	_habit_hint.add_theme_color_override("font_color", GOOD_COLOR)

func flash_habit_fail() -> void:
	if _habit_hint == null:
		return
	_habit_hint.text = "MELESET! Ikuti irama beat."
	_habit_hint.add_theme_color_override("font_color", HABIT_COLOR)

func hide_habit() -> void:
	if _habit_panel:
		_habit_panel.visible = false

func show_bark(text: String) -> void:
	if _bark_label == null:
		return
	if _bark_tween and _bark_tween.is_valid():
		_bark_tween.kill()
	_bark_label.text = text
	_bark_label.modulate.a = 1.0
	_bark_tween = create_tween()
	_bark_tween.tween_interval(1.6)
	_bark_tween.tween_property(_bark_label, "modulate:a", 0.0, 0.6)

# ---------------------------------------------------------------- practice

func show_practice_prompt(text: String) -> void:
	if _practice_label == null:
		return
	_practice_label.text = text
	_practice_label.visible = true

func hide_practice_prompt() -> void:
	if _practice_label:
		_practice_label.visible = false

# ---------------------------------------------------------------- countdown

func play_countdown(from_value: int = 3, step_seconds: float = 0.75) -> void:
	if _countdown_label == null:
		return
	if get_tree() == null:
		return
	_countdown_label.visible = true
	for i in range(from_value, 0, -1):
		_countdown_label.text = str(i)
		_countdown_label.modulate.a = 1.0
		_countdown_label.scale = Vector2(1.8, 1.8)
		_countdown_label.pivot_offset = _countdown_label.size / 2.0
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_countdown_label, "scale", Vector2.ONE, 0.5)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_countdown_label, "modulate:a", 0.15, step_seconds)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		await get_tree().create_timer(step_seconds).timeout

	_countdown_label.text = "MULAI!"
	_countdown_label.modulate.a = 1.0
	_countdown_label.scale = Vector2.ONE
	await get_tree().create_timer(0.4).timeout
	_countdown_label.visible = false

# ---------------------------------------------------------------- result

func show_result(score: float, grade: String, can_replay: bool = true) -> void:
	_result_panel.visible = true
	_result_grade.text = grade
	_result_score.text = "Skor akhir: %d" % roundi(score)
	if _replay_button:
		_replay_button.visible = can_replay

func _on_replay_pressed() -> void:
	_result_panel.visible = false
	await _fade_out()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().reload_current_scene()

func _on_next_pressed() -> void:
	_result_panel.visible = false
	await _fade_out()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://main_menu/minigame_selection.tscn")

func _fade_out(duration: float = 1.0) -> void:
	if _fade_rect == null:
		return
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0, duration)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished

func _event_pulse(node: Control) -> void:
	node.pivot_offset = node.size / 2.0
	node.scale = Vector2(0.9, 0.9)
	var tw := create_tween()
	tw.tween_property(node, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK)
