extends Node2D

@export_group("Alur Scene")
@export_file("*.tscn") var next_scene_path: String = "res://main_menu/minigame_selection.tscn"
@export_file("*.dialogue") var prologue_dialogue_path: String = "res://narrative/generic_retries/prologue/opening.dialogue"
@export_file("*.dialogue") var second_prologue_dialogue_path: String = "res://narrative/generic_retries/prologue/after_opening.dialogue"
@export var start_cue: String = "start"

@export_group("Visual")
## Latar untuk babak kedua.
@export var second_background_texture: Texture2D
## Teks di layar hitam saat perpindahan antar babak.
@export_multiline var transition_caption: String = "Bianca akhirnya sampai di restoran Theo yang sudah lama tak ia kunjungi..."

@export_group("Durasi")
@export var fade_duration: float = 2.0
@export var slide_duration: float = 0.8
@export var caption_fade_duration: float = 0.5
@export var caption_hold_duration: float = 2.5

@export_group("Portrait")
@export var dim_inactive_portraits: bool = true
@export var inactive_portrait_color: Color = Color(0.45, 0.45, 0.45, 1.0)
@export var active_scale_boost: float = 1.05

@onready var bgm: AudioStreamPlayer = $BGM
@onready var background: Sprite2D = get_node_or_null("Background")

var _fade_layer: CanvasLayer
var _fade_rect: ColorRect
var _caption_label: Label

var _dialogue_running: bool = false
var _balloon: CanvasLayer
var _portraits: Dictionary = {} # nama(lowercase) -> Node2D
var _base_modulate: Dictionary = {}
var _base_scale: Dictionary = {}
var _base_position: Dictionary = {}
var _current_speaker: String = ""

func _ready() -> void:
	_build_overlay()
	_fit_overlay_to_viewport()
	_setup_portraits()

	_set_fade_alpha(1.0)
	_park_portraits_offscreen()

	if is_instance_valid(bgm):
		AudioHelper.enable_loop(bgm)
		bgm.volume_db = 0.0
		bgm.play()

	_run_flow()

# ---------------------------------------------------------------- flow

func _run_flow() -> void:
	if _dialogue_running:
		return
	_dialogue_running = true

	# fade-in + slide-in, lalu dialog pertama.
	await _fade_to(0.0)
	await _slide_portraits_in()
	await _play_dialogue(prologue_dialogue_path)

	# fade-out -> teks -> ganti background -> fade-in.
	await _fade_to(1.0)
	await _show_caption()
	_swap_background()
	# JANGAN _setup_portraits() ulang di sini: saat ini portrait mungkin
	# sedang redup/boost, sehingga base warna & skala ikut tercemar.
	_reset_portraits_to_base()
	_park_portraits_offscreen()
	await _fade_to(0.0)
	await _slide_portraits_in()

	# dialog kedua.
	await _play_dialogue(second_prologue_dialogue_path)

	# fade-out lalu masuk ke scene gameplay.
	await _fade_to(1.0)
	_go_to_next_scene()

func _play_dialogue(path: String) -> void:
	if path.is_empty():
		return
	var resource := load(path) as DialogueResource
	if resource == null:
		push_error("PrologueScene: gagal memuat dialogue di '%s'." % path)
		return

	_current_speaker = ""
	_balloon = DialogueManager.show_dialogue_balloon(resource, start_cue) as CanvasLayer
	if _balloon == null:
		push_warning("PrologueScene: balloon tidak tersedia untuk '%s'." % path)
		return

	await _balloon.tree_exited
	_balloon = null

# ---------------------------------------------------------------- portraits

func _setup_portraits() -> void:
	_portraits.clear()
	_base_modulate.clear()
	_base_scale.clear()
	_base_position.clear()
	for child in get_children():
		if child is Node2D and child.name != "Background":
			var key := String(child.name).to_lower()
			_portraits[key] = child
			_base_modulate[key] = child.modulate
			_base_scale[key] = child.scale
			_base_position[key] = child.position

## Kembalikan semua portrait ke warna & skala dasar (tanpa menyentuh posisi).
func _reset_portraits_to_base() -> void:
	for name_key in _portraits.keys():
		var node: Node2D = _portraits[name_key]
		if is_instance_valid(node):
			node.modulate = _base_modulate[name_key]
			node.scale = _base_scale[name_key]

## Sembunyikan semua portrait di luar kiri/kanan layar sesuai posisinya.
func _park_portraits_offscreen() -> void:
	var width := get_viewport_rect().size.x
	for name_key in _portraits.keys():
		var node: Node2D = _portraits[name_key]
		var base: Vector2 = _base_position[name_key]
		var dir := -1.0 if base.x < width * 0.5 else 1.0
		node.position = base + Vector2(width * dir, 0.0)

func _slide_portraits_in() -> void:
	var tween := create_tween().set_parallel(true)
	for name_key in _portraits.keys():
		var node: Node2D = _portraits[name_key]
		var base: Vector2 = _base_position[name_key]
		tween.tween_property(node, "position", base, slide_duration)\
			.set_trans(Tween.TRANS_CUBIC)\
			.set_ease(Tween.EASE_OUT)
	await tween.finished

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
		node.modulate = inactive_portrait_color if dim_inactive_portraits else base_mod
		node.scale = base_scale

func _process(_delta: float) -> void:
	if not is_instance_valid(_balloon):
		return
	var line: DialogueLine = _balloon.dialogue_line
	if line == null:
		return
	_update_portraits(line.character)

# ---------------------------------------------------------------- background

func _swap_background() -> void:
	if second_background_texture == null:
		return
	if is_instance_valid(background):
		background.texture = second_background_texture

# ---------------------------------------------------------------- overlay

func _build_overlay() -> void:
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 100
	add_child(_fade_layer)

	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0, 0, 0, 1)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_layer.add_child(_fade_rect)
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_caption_label = Label.new()
	_caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption_label.add_theme_font_size_override("font_size", 28)
	_caption_label.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	_caption_label.modulate.a = 0.0
	_fade_layer.add_child(_caption_label)
	_caption_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_caption_label.offset_left = 120
	_caption_label.offset_right = -120
	_caption_label.offset_top = 80
	_caption_label.offset_bottom = -80

func _set_fade_alpha(alpha: float) -> void:
	if is_instance_valid(_fade_rect):
		_fade_rect.color.a = alpha

func _fit_overlay_to_viewport() -> void:
	if is_instance_valid(_caption_label):
		_caption_label.offset_left = 120
		_caption_label.offset_right = -120
		_caption_label.offset_top = 80
		_caption_label.offset_bottom = -80

func _fade_to(alpha: float) -> void:
	if not is_instance_valid(_fade_rect):
		return
	var tween := create_tween()
	tween.tween_property(_fade_rect, "color:a", alpha, fade_duration)\
		.set_trans(Tween.TRANS_SINE)\
		.set_ease(Tween.EASE_IN_OUT)
	await tween.finished

func _show_caption() -> void:
	if not is_instance_valid(_caption_label):
		return
	_caption_label.text = transition_caption

	var fade_in := create_tween()
	fade_in.tween_property(_caption_label, "modulate:a", 1.0, caption_fade_duration)
	await fade_in.finished

	await get_tree().create_timer(caption_hold_duration).timeout

	var fade_out := create_tween()
	fade_out.tween_property(_caption_label, "modulate:a", 0.0, caption_fade_duration)
	await fade_out.finished

# ---------------------------------------------------------------- exit

func _go_to_next_scene() -> void:
	if next_scene_path.is_empty():
		push_warning("PrologueScene: next_scene_path belum diisi.")
		return
	get_tree().change_scene_to_file(next_scene_path)
