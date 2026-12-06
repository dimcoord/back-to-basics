extends Node2D

## Scene ending

@export_file("*.dialogue") var ending_dialogue_path: String = "res://narrative/generic_retries/epilogue/epilogue.dialogue"
@export var start_cue: String = "start"
@export var fade_in_duration: float = 3.0
@export var fade_out_duration: float = 3.0
@export var slide_duration: float = 0.8
@export var bgm_fade_out_duration: float = 3.0

@export_group("Teks Akhir")
@export var end_title: String = "TAMAT"
@export_multiline var end_subtitle: String = "Back to Basics\nTerima kasih sudah bermain."
@export var end_hint: String = "Tekan [SPASI] atau klik untuk kembali ke menu utama"
@export var end_text_fade_duration: float = 1.0
@export var end_hint_delay: float = 2.0

@export_group("Portrait")
@export var inactive_portrait_color: Color = Color(0.45, 0.45, 0.45, 1.0)
@export var active_scale_boost: float = 1.05

@onready var bgm: AudioStreamPlayer = $BGM
@onready var fade_rect: ColorRect = $ColorRect

var _balloon: CanvasLayer
var _portraits: Dictionary = {}
var _base_modulate: Dictionary = {}
var _base_scale: Dictionary = {}
var _base_position: Dictionary = {}
var _current_speaker: String = ""

var _end_layer: CanvasLayer
var _end_title_label: Label
var _end_subtitle_label: Label
var _end_hint_label: Label
var _end_screen_active: bool = false

func _ready() -> void:
	_apply_time_filter()
	_setup_portraits()

	if is_instance_valid(bgm):
		AudioHelper.enable_loop(bgm)
		bgm.volume_db = 0.0
		bgm.play()

	# Mulai dari hitam penuh; portrait disembunyikan & diparkir di luar layar
	# agar baru muncul bersamaan dengan dialog.
	if is_instance_valid(fade_rect):
		fade_rect.visible = true
		fade_rect.color.a = 1.0
	_hide_portraits()
	_park_portraits_offscreen()
	_build_end_screen()

	_run_flow()

func _run_flow() -> void:
	# Tunggu transisi masuk (fade dari hitam) benar-benar selesai DULU.
	await _fade_to(0.0, fade_in_duration)

	# Baru dialog dimulai, dengan portrait slide-in bersamaan (tidak di-await
	# agar meluncur masuk sambil baris pertama muncul).
	_slide_portraits_in()
	await _play_dialogue()

	# Selesai: fade-out total + BGM ikut memudar, lalu teks akhir.
	await _finale()

## Tampilkan portrait & slide ke posisi dasar (Bianca dari kiri, Theo dari kanan).
func _slide_portraits_in() -> void:
	_show_portraits()
	var tw := create_tween().set_parallel(true)
	for name_key in _portraits.keys():
		var node: Node2D = _portraits[name_key]
		var base: Vector2 = _base_position[name_key]
		tw.tween_property(node, "position", base, slide_duration)\
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw.finished

func _play_dialogue() -> void:
	if ending_dialogue_path.is_empty():
		return
	var resource := load(ending_dialogue_path) as DialogueResource
	if resource == null:
		push_error("EndingScene: gagal memuat dialogue '%s'." % ending_dialogue_path)
		return

	_current_speaker = ""
	_balloon = DialogueManager.show_dialogue_balloon(resource, start_cue) as CanvasLayer
	if _balloon == null:
		return
	await _balloon.tree_exited
	_balloon = null

func _process(_delta: float) -> void:
	if not is_instance_valid(_balloon):
		return
	var line: DialogueLine = _balloon.dialogue_line
	if line == null:
		return
	_update_portraits(line.character)

# ---------------------------------------------------------------- portraits

func _setup_portraits() -> void:
	_portraits.clear()
	_base_modulate.clear()
	_base_scale.clear()
	_base_position.clear()
	for child in get_children():
		if child is Node2D and child.name != "Background" and child.name != "ColorRect":
			var key := String(child.name).to_lower()
			_portraits[key] = child
			_base_modulate[key] = child.modulate
			_base_scale[key] = child.scale
			_base_position[key] = child.position

func _hide_portraits() -> void:
	for name_key in _portraits.keys():
		var node: Node2D = _portraits[name_key]
		if is_instance_valid(node):
			node.visible = false

func _show_portraits() -> void:
	for name_key in _portraits.keys():
		var node: Node2D = _portraits[name_key]
		if is_instance_valid(node):
			node.visible = true

## Sembunyikan semua portrait di luar kiri/kanan layar sesuai posisinya.
func _park_portraits_offscreen() -> void:
	var width := get_viewport_rect().size.x
	for name_key in _portraits.keys():
		var node: Node2D = _portraits[name_key]
		var base: Vector2 = _base_position[name_key]
		var dir := -1.0 if base.x < width * 0.5 else 1.0
		node.position = base + Vector2(width * dir, 0.0)

func _update_portraits(speaker: String) -> void:
	var key := speaker.to_lower()
	if key == _current_speaker:
		return
	_current_speaker = key

	var matched: bool = _portraits.has(key)
	for name_key in _portraits.keys():
		var node: Node2D = _portraits[name_key]
		if not is_instance_valid(node):
			continue
		var is_active: bool = matched and name_key == key
		_apply_portrait_state(name_key, node, is_active, matched)

func _apply_portrait_state(name_key: String, node: Node2D, is_active: bool, matched: bool) -> void:
	var base_mod: Color = _base_modulate[name_key]
	var base_scale: Vector2 = _base_scale[name_key]

	if not matched:
		node.modulate = base_mod
		node.scale = base_scale
		return

	if is_active:
		node.modulate = base_mod
		node.scale = base_scale * active_scale_boost
	else:
		node.modulate = inactive_portrait_color
		node.scale = base_scale

# ---------------------------------------------------------------- fade / finale

func _apply_time_filter() -> void:
	# Membolehkan fade berjalan walau scene di-pause saat dialog.
	if is_instance_valid(fade_rect):
		fade_rect.process_mode = Node.PROCESS_MODE_ALWAYS

func _fade_to(alpha: float, duration: float) -> void:
	if not is_instance_valid(fade_rect):
		return
	var tween := create_tween()
	tween.tween_property(fade_rect, "color:a", alpha, duration)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tween.finished

## Layar menjadi hitam penuh, BGM memudar, lalu teks "TAMAT" muncul.
func _finale() -> void:
	# Fade layar ke hitam dan BGM memudar bersamaan.
	_fade_out_bgm()
	await _fade_to(1.0, fade_out_duration)

	# Tampilkan teks akhir di tengah layar hitam.
	await _show_end_text()

	# Tunggu input untuk kembali ke menu.
	await _wait_for_end_input()
	get_tree().change_scene_to_file("res://main_menu/main_menu.tscn")

func _fade_out_bgm() -> void:
	if not is_instance_valid(bgm):
		return
	var tw := create_tween()
	tw.tween_property(bgm, "volume_db", -60.0, bgm_fade_out_duration)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		if is_instance_valid(bgm):
			bgm.stop()
	)

func _build_end_screen() -> void:
	_end_layer = CanvasLayer.new()
	_end_layer.name = "EndScreenLayer"
	_end_layer.layer = 200
	add_child(_end_layer)

	var center := CenterContainer.new()
	_end_layer.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	center.add_child(box)

	_end_title_label = Label.new()
	_end_title_label.text = end_title
	_end_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title_label.add_theme_font_size_override("font_size", 96)
	_end_title_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	_end_title_label.modulate.a = 0.0
	box.add_child(_end_title_label)

	_end_subtitle_label = Label.new()
	_end_subtitle_label.text = end_subtitle
	_end_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_subtitle_label.add_theme_font_size_override("font_size", 26)
	_end_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_end_subtitle_label.modulate.a = 0.0
	box.add_child(_end_subtitle_label)

	_end_hint_label = Label.new()
	_end_hint_label.text = end_hint
	_end_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_hint_label.add_theme_font_size_override("font_size", 16)
	_end_hint_label.add_theme_color_override("font_color", Color(0.8, 0.8, 0.8))
	_end_hint_label.modulate.a = 0.0
	box.add_child(_end_hint_label)

func _show_end_text() -> void:
	_end_screen_active = true
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_end_title_label, "modulate:a", 1.0, end_text_fade_duration)
	tw.tween_property(_end_subtitle_label, "modulate:a", 1.0, end_text_fade_duration)
	await tw.finished

	await get_tree().create_timer(end_hint_delay, true).timeout
	var tw2 := create_tween()
	tw2.tween_property(_end_hint_label, "modulate:a", 1.0, end_text_fade_duration)
	await tw2.finished

func _wait_for_end_input() -> void:
	while is_inside_tree():
		await get_tree().process_frame
		if Input.is_action_just_pressed("ui_accept"):
			return
		if Input.is_action_just_pressed("ui_cancel"):
			return
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			return
