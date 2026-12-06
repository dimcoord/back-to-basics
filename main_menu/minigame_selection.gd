
extends Node2D

# ==========================================
# TRANSITION SETTINGS
# ==========================================

@export var transition_duration: float = 1.2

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
# STATION SETTINGS
# ==========================================

const MIX_STATION_POS := Vector2(485, 405)
const TIME_STATION_POS := Vector2(838, 360)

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

	# Create stations through code if they do not exist
	var mix_station := _ensure_station(
		"MixStation",
		MIX_STATION_POS
	)
	_register_station(mix_station, "mix_it")

	var time_station := _ensure_station(
		"TimeStation",
		TIME_STATION_POS
	)
	_register_station(time_station, "time_it")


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

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			open_minigame(station_id)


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
	dark_overlay.color = Color(0, 0, 0, 0)
	dark_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE

	dark_overlay.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	transition_layer.add_child(dark_overlay)
