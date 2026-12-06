
extends Node2D

# ==========================================
# TRANSITION SETTINGS
# ==========================================

@export var transition_duration: float = 1.2

## Durasi fade-in saat scene dapur baru dibuka (dari hitam).
@export var entry_fade_duration: float = 3.0

const STATION_ZOOM := {
	"chop_it": Vector2(2.5, 2.5),
	"mix_it": Vector2(2.5, 2.5),
	"heat_it": Vector2(2.5, 2.5),
	"time_it": Vector2(2.5, 2.5)
}

var transition_camera: Camera2D
var dark_overlay: ColorRect
var is_transitioning: bool = false


# ==========================================
# MINIGAME SCENES
# ==========================================

@export var chop_it_scene: PackedScene
@export var mix_it_scene: PackedScene
@export var heat_it_scene: PackedScene
@export var time_it_scene: PackedScene


# ==========================================
# GUIDE / DIALOGUE
# ==========================================

@export_file("*.dialogue") var guide_dialogue_path: String = "res://narrative/generic_retries/levels/minigame_guide.dialogue"

## Pemetaan station_id -> cue dialog panduan.
const GUIDE_CUES := {
	"chop_it": "guide_chop_it",
	"heat_it": "guide_heat_it",
	"mix_it": "guide_mix_it",
	"time_it": "guide_time_it",
}

## Pemetaan station_id -> nama tombol/node highlight.
var _balloon: CanvasLayer
var _blink_tween: Tween
var _blink_target: CanvasItem


# ==========================================
# STATION SETTINGS
# ==========================================

const TIME_STATION_POS := Vector2(506, 347)

const STATION_SIZE := Vector2(150, 110)

var _stations: Dictionary = {}


# ==========================================
# INSTRUCTION LABEL
# ==========================================

@onready var instruction: Label = _ensure_instruction()


func _ensure_instruction() -> Label:
	var existing := get_node_or_null("UI/Instruction") as Label

	if existing:
		return existing

	var ui := get_node_or_null("UI") as Control

	if ui == null:
		ui = Control.new()
		ui.name = "UI"
		add_child(ui)

	var label := Label.new()
	label.name = "Instruction"
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.position = Vector2(40, 40)

	ui.add_child(label)

	return label


# ==========================================
# READY
# ==========================================

func _ready() -> void:
	AudioHelper.enable_loop($BGM)
	$BGM.volume_db = 0.0
	$BGM.play()
		
	_setup_transition_effect()

	if chop_it_scene == null:
		chop_it_scene = load("res://minigames/chop_it/chop_it.tscn")

	if mix_it_scene == null:
		mix_it_scene = load("res://minigames/mix_it/mix_it.tscn")

	if heat_it_scene == null:
		heat_it_scene = load("res://minigames/heat_it/heat_it.tscn")

	if time_it_scene == null:
		time_it_scene = load("res://minigames/time_it/time_it.tscn")

	# Register existing stations
	_register_station($CutStation, "chop_it")
	_register_station($HeatStation, "heat_it")
	_register_station($MixStation, "mix_it")
	_register_station($TimeStation, "time_it")

	# Siapkan ring highlight untuk semua stasiun (disembunyikan dulu).
	for station_id in _stations.keys():
		_ensure_highlight(_stations[station_id] as Area2D)
	_hide_all_highlights()

	# Jangan tampilkan portrait apa pun saat scene baru masuk.
	_hide_selection_portraits()

	# Fade-in dari hitam, lalu mulai panduan setelah layar terang.
	_play_entry_fade()


# ==========================================
# GUIDANCE
# ==========================================

## Perbarui highlight & dialog panduan sesuai stasiun giliran saat ini.
func _update_guidance() -> void:
	var next_id := GameManager.get_next_station()

	# Matikan highlight lama.
	_stop_blink()

	if next_id.is_empty():
		# Semua stasiun selesai.
		if instruction:
			instruction.text = "Semua tahap selesai! Hebat."
		_show_serve_button()
		_show_dialogue("all_done")
		return

	_hide_serve_button()

	if instruction:
		instruction.text = "Giliran: %s. Ikuti panduan Theo." % _station_label(next_id)

	_start_blink(next_id)
	_show_dialogue(GUIDE_CUES.get(next_id, ""))


## Ambil node visual highlight stasiun (ring yang dibuat otomatis).
func _station_visual(station_id: String) -> CanvasItem:
	var area := _stations.get(station_id) as Area2D
	if area == null:
		return null
	_ensure_highlight(area)
	return area.get_node_or_null("Highlight") as CanvasItem


## Buat ring highlight di posisi & ukuran collision shape stasiun.
func _ensure_highlight(area: Area2D) -> void:
	if area.get_node_or_null("Highlight") != null:
		return

	var shape_node := area.get_node_or_null("CollisionShape2D") as CollisionShape2D
	var offset := Vector2.ZERO
	var radius := Vector2(60, 45)
	if shape_node:
		offset = shape_node.position
		if shape_node.shape is RectangleShape2D:
			radius = (shape_node.shape as RectangleShape2D).size * 0.5
		elif shape_node.shape is CapsuleShape2D:
			var cap := shape_node.shape as CapsuleShape2D
			radius = Vector2(cap.radius, cap.height * 0.5)

	var highlight := Node2D.new()
	highlight.name = "Highlight"
	highlight.position = offset

	var line := Line2D.new()
	line.width = 6.0
	line.default_color = Color(1.0, 0.9, 0.2, 0.9)
	line.antialiased = true
	line.closed = true

	var points := PackedVector2Array()
	var steps := 48
	var rx := radius.x + 10.0
	var ry := radius.y + 10.0
	for i in steps:
		var a := TAU * float(i) / float(steps)
		points.append(Vector2(cos(a) * rx, sin(a) * ry))
	line.points = points

	highlight.add_child(line)
	area.add_child(highlight)


func _start_blink(station_id: String) -> void:
	# Sembunyikan semua ring dulu, hanya stasiun aktif yang berkedip.
	_hide_all_highlights()

	_blink_target = _station_visual(station_id)
	if _blink_target == null:
		return

	_blink_target.visible = true
	_blink_target.modulate = Color(1, 1, 1, 1)
	_blink_tween = create_tween().set_loops()
	_blink_tween.tween_property(_blink_target, "modulate:a", 0.2, 0.5)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_blink_tween.tween_property(_blink_target, "modulate:a", 1.0, 0.5)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _hide_all_highlights() -> void:
	for station_id in _stations.keys():
		var area := _stations[station_id] as Area2D
		if area == null:
			continue
		var hl := area.get_node_or_null("Highlight") as CanvasItem
		if hl and is_instance_valid(hl):
			hl.visible = false


func _stop_blink() -> void:
	if _blink_tween and _blink_tween.is_valid():
		_blink_tween.kill()
	_blink_tween = null
	if _blink_target and is_instance_valid(_blink_target):
		_blink_target.visible = false
	_blink_target = null


## ==========================================
# SERVE BUTTON + ENDING
# ==========================================

var _serve_button: Button
var _serve_layer: CanvasLayer

func _show_serve_button() -> void:
	if _serve_button == null:
		_serve_layer = CanvasLayer.new()
		_serve_layer.name = "ServeLayer"
		_serve_layer.layer = 20
		add_child(_serve_layer)

		_serve_button = Button.new()
		_serve_button.text = "Sajikan"
		_serve_button.add_theme_font_size_override("font_size", 24)
		_serve_layer.add_child(_serve_button)

		# Pojok kanan bawah.
		_serve_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		_serve_button.custom_minimum_size = Vector2(180, 56)
		_serve_button.offset_left = -212
		_serve_button.offset_top = -88
		_serve_button.offset_right = -32
		_serve_button.offset_bottom = -32

		_serve_button.pressed.connect(_on_serve_pressed)

	_serve_button.visible = true

func _hide_serve_button() -> void:
	if _serve_button:
		_serve_button.visible = false

func _on_serve_pressed() -> void:
	if is_instance_valid(_balloon):
		return
	# Tanya konfirmasi lewat dialog (opsi). Bila pilih "sajikan", GameManager
	# .serve_confirmed akan di-set oleh mutation di serve_yes.
	GameManager.serve_confirmed = false
	await _show_dialogue("serve_confirm")
	if GameManager.serve_confirmed:
		_go_to_ending()


## Fade-out lalu masuk ke scene ending.
func _go_to_ending() -> void:
	is_transitioning = true
	_stop_blink()
	_play_entry_fade_reverse()
	await get_tree().create_timer(entry_fade_duration).timeout
	get_tree().change_scene_to_file("res://narrative/ending_scene.tscn")


func _play_entry_fade_reverse() -> void:
	var tw := create_tween()
	tw.tween_property(
		dark_overlay,
		"color:a",
		1.0,
		entry_fade_duration
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Portait Theo/Bianca disembunyikan total saat masuk scene.
func _hide_selection_portraits() -> void:
	var theo := get_node_or_null("Theo")
	var dark := get_node_or_null("DarkOverlay")
	var bianca := get_node_or_null("Bianca")
	if theo and theo is CanvasItem:
		theo.visible = false
	if dark and dark is CanvasItem:
		dark.visible = false
	if bianca and bianca is CanvasItem:
		bianca.visible = false


## Tampilkan Theo dengan slide-in dari kanan, lalu dialog.
func _show_dialogue(cue: String) -> void:
	if cue.is_empty():
		return
	var resource := load(guide_dialogue_path) as DialogueResource
	if resource == null:
		push_warning("MinigameSelection: guide dialogue tidak ditemukan di '%s'." % guide_dialogue_path)
		return

	var dark := get_node_or_null("DarkOverlay")
	var theo := get_node_or_null("Theo") as Node2D
	if dark and dark is CanvasItem:
		dark.visible = true
	if theo:
		_slide_theo_in(theo)

	_balloon = DialogueManager.show_dialogue_balloon(resource, cue) as CanvasLayer
	if _balloon == null:
		_hide_selection_portraits()
		return
	_balloon.process_mode = Node.PROCESS_MODE_ALWAYS
	await _balloon.tree_exited
	_balloon = null

	var t := get_node_or_null("Theo") as Node2D
	if t:
		await _slide_theo_out(t)
	_hide_selection_portraits()


func _slide_theo_in(theo: Node2D) -> void:
	if not theo.has_meta("base_pos"):
		theo.set_meta("base_pos", theo.position)
	var base: Vector2 = theo.get_meta("base_pos")
	var width := get_viewport_rect().size.x
	theo.visible = true
	theo.position = base + Vector2(width * 0.6, 0)
	var tw := create_tween()
	tw.tween_property(theo, "position", base, 0.5)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _slide_theo_out(theo: Node2D) -> void:
	if not theo.has_meta("base_pos"):
		return
	var base: Vector2 = theo.get_meta("base_pos")
	var width := get_viewport_rect().size.x
	var tw := create_tween()
	tw.tween_property(theo, "position", base + Vector2(width * 0.6, 0), 0.3)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await tw.finished


# ==========================================
# CREATE STATION
# ==========================================

func _ensure_station(node_name: String, pos: Vector2) -> Area2D:
	var existing := get_node_or_null(node_name) as Area2D

	if existing:
		return existing

	var area := Area2D.new()
	area.name = node_name
	area.position = pos
	area.input_pickable = true

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()

	rect.size = STATION_SIZE
	shape.shape = rect

	area.add_child(shape)

	var hint := Label.new()
	hint.name = "Hint"
	hint.text = ""
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_color_override(
		"font_color",
		Color(1, 1, 0.6)
	)

	hint.position = Vector2(
		-60,
		-STATION_SIZE.y * 0.5 - 26
	)

	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	area.add_child(hint)
	add_child(area)

	return area


# ==========================================
# REGISTER STATION
# ==========================================

func _register_station(area: Area2D, station_id: String) -> void:
	if area == null:
		push_warning("Station tidak ditemukan: " + station_id)
		return

	_stations[station_id] = area

	area.input_pickable = true

	_ensure_hint(area)

	if not area.input_event.is_connected(
		_on_station_clicked.bind(station_id)
	):
		area.input_event.connect(
			_on_station_clicked.bind(station_id)
		)

	area.mouse_entered.connect(
		_on_station_hover.bind(station_id, true)
	)

	area.mouse_exited.connect(
		_on_station_hover.bind(station_id, false)
	)


func _ensure_hint(area: Area2D) -> void:
	if area.get_node_or_null("Hint") != null:
		return

	var hint := Label.new()
	hint.name = "Hint"
	hint.text = ""

	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_color_override(
		"font_color",
		Color(1, 1, 0.6)
	)

	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.position = Vector2(-70, -90)

	area.add_child(hint)


# ==========================================
# STATION HOVER
# ==========================================

func _on_station_hover(
	station_id: String,
	hovered: bool
) -> void:

	var area := _stations.get(station_id) as Area2D

	if area == null:
		return

	var hint := area.get_node_or_null("Hint") as Label

	if hint:
		if hovered:
			hint.text = _station_label(station_id).to_upper()
		else:
			hint.text = ""

	Input.set_default_cursor_shape(
		Input.CURSOR_POINTING_HAND
		if hovered
		else Input.CURSOR_ARROW
	)


func _station_label(station_id: String) -> String:
	match station_id:
		"chop_it":
			return "Potong (Cut It)"

		"heat_it":
			return "Panaskan (Heat It)"

		"mix_it":
			return "Aduk (Mix It)"

		"time_it":
			return "Waktu (Time It)"

	return station_id


# ==========================================
# STATION CLICK
# ==========================================

func _on_station_clicked(
	viewport: Node,
	event: InputEvent,
	shape_idx: int,
	station_id: String
) -> void:

	if is_transitioning:
		return

	if not (event is InputEventMouseButton):
		return

	if not (event.button_index == MOUSE_BUTTON_LEFT and event.pressed):
		return

	# Cegah klik tembus ke balloon yang sedang tampil.
	if is_instance_valid(_balloon):
		return

	# Gate urutan: hanya stasiun giliran yang boleh dimainkan.
	if not GameManager.can_play_station(station_id):
		_reject_wrong_order(station_id)
		return

	open_minigame(station_id)


## Pemain memilih stasiun di luar urutan -> Theo menegur lewat dialog.
func _reject_wrong_order(station_id: String) -> void:
	if is_instance_valid(_balloon):
		return
	# Sorot ulang stasiun yang benar agar jelas.
	if instruction:
		var next_id := GameManager.get_next_station()
		if not next_id.is_empty():
			instruction.text = "Bukan itu. Giliran: %s." % _station_label(next_id)
	_show_dialogue("wrong_order")


# ==========================================
# GET STATION ZOOM
# ==========================================

func get_station_zoom(station_id: String) -> Vector2:
	return STATION_ZOOM.get(
		station_id,
		Vector2(2.5, 2.5)
	)


# ==========================================
# GET STATION POSITION
# ==========================================

func get_station_position(station_id: String) -> Vector2:
	var station := _stations.get(station_id) as Area2D

	if station == null:
		push_warning("Station tidak ditemukan: " + station_id)
		return Vector2.ZERO

	var collision := station.get_node_or_null("CollisionShape2D") as CollisionShape2D

	if collision == null:
		push_warning("CollisionShape2D tidak ditemukan: " + station_id)
		return station.global_position

	return collision.global_position


# ==========================================
# OPEN MINIGAME WITH TRANSITION
# ==========================================

func open_minigame(station_id: String) -> void:
	if is_transitioning:
		return

	var selected_scene: PackedScene

	match station_id:
		"chop_it":
			selected_scene = chop_it_scene

		"mix_it":
			selected_scene = mix_it_scene

		"heat_it":
			selected_scene = heat_it_scene

		"time_it":
			selected_scene = time_it_scene

	if selected_scene == null:
		push_warning(
			"Minigame scene belum di-assign: " + station_id
		)
		return

	var target_position := get_station_position(station_id)
	var target_zoom := get_station_zoom(station_id)

	is_transitioning = true
	_stop_blink()

	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	print("Selected station: ", station_id)
	print("Target position: ", target_position)
	print("Target zoom: ", target_zoom)

	var tween := create_tween()
	tween.set_parallel(true)

	# Camera moves to selected station
	tween.tween_property(
		transition_camera,
		"global_position",
		target_position,
		transition_duration
	).set_trans(
		Tween.TRANS_SINE
	).set_ease(
		Tween.EASE_IN_OUT
	)

	# Camera zooms in
	tween.tween_property(
		transition_camera,
		"zoom",
		target_zoom,
		transition_duration
	).set_trans(
		Tween.TRANS_SINE
	).set_ease(
		Tween.EASE_IN_OUT
	)

	# Screen fades to black
	tween.tween_property(
		dark_overlay,
		"color",
		Color(0, 0, 0, 1),
		transition_duration
	).set_trans(
		Tween.TRANS_SINE
	).set_ease(
		Tween.EASE_IN_OUT
	)

	await tween.finished

	get_tree().change_scene_to_packed(selected_scene)


# ==========================================
# SETUP CAMERA AND DARK OVERLAY
# ==========================================

func _setup_transition_effect() -> void:
	transition_camera = find_child(
		"Camera2D",
		true,
		false
	) as Camera2D

	if transition_camera == null:
		transition_camera = Camera2D.new()
		transition_camera.name = "TransitionCamera"
		add_child(transition_camera)

		transition_camera.position = (
			get_viewport_rect().size / 2.0
		)

	transition_camera.enabled = true
	transition_camera.position_smoothing_enabled = false
	transition_camera.offset = Vector2.ZERO
	transition_camera.make_current()

	var transition_layer := CanvasLayer.new()
	transition_layer.name = "TransitionLayer"
	transition_layer.layer = 100
	add_child(transition_layer)

	dark_overlay = ColorRect.new()
	dark_overlay.name = "DarkOverlay"
	# Mulai dari hitam penuh agar scene memudar masuk.
	dark_overlay.color = Color(0, 0, 0, 1)
	dark_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE

	dark_overlay.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	transition_layer.add_child(dark_overlay)


## Fade-in saat scene baru masuk, lalu tampilkan panduan.
func _play_entry_fade() -> void:
	is_transitioning = true
	var tween := create_tween()
	tween.tween_property(
		dark_overlay,
		"color:a",
		0.0,
		entry_fade_duration
	).set_trans(
		Tween.TRANS_SINE
	).set_ease(
		Tween.EASE_IN_OUT
	)
	await tween.finished
	is_transitioning = false
	_update_guidance()
