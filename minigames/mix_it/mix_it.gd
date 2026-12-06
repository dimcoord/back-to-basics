# minigames/mix_it/mix_it.gd
extends BaseMinigame

const TARGET_ROTATIONS: float = 3.0
const BEATS_PER_ROTATION: float = 4.0
const RING_RADIUS_FACTOR: float = 0.18
const RADIAL_TOLERANCE: float = 0.45
const TRACING_PENALTY_RATE: float = 8.0
const IDLE_PENALTY_RATE: float = 6.0
const DECOY_PENALTY: float = 12.0

const DECOY_INGREDIENTS: Array[String] = [
	"Garam ekstra", "Saus tiram", "Truffle oil", "Parmesan", "Merica",
]

@onready var ladle_cursor: LadleCursor = $LadleCursor

var _center: Vector2
var _radius: float
var _target_angle: float = 0.0
var _total_advanced: float = 0.0
var _engaged: bool = false
var _player_angle: float = 0.0
var _round_over: bool = false

var _overlay: CircleOverlay
var _decoy_layer: CanvasLayer
var _decoy_button: Button
var _decoy_timer: Timer

class CircleOverlay extends Control:
	var center: Vector2
	var radius: float
	var target_angle: float
	var player_angle: float
	var engaged: bool
	var progress: float

	func _draw() -> void:
		draw_arc(center, radius, 0.0, TAU, 96, Color(1, 1, 1, 0.15), 2.0)
		var target_dir := Vector2.from_angle(target_angle)
		draw_line(center, center + target_dir * radius, Color(1.0, 0.85, 0.2, 0.9), 3.0)
		draw_circle(center + target_dir * radius, 10.0, Color(1.0, 0.85, 0.2, 0.9))
		if engaged:
			var player_dir := Vector2.from_angle(player_angle)
			draw_circle(center + player_dir * radius, 8.0, Color(0.3, 0.9, 1.0, 0.9))
		draw_arc(center, radius + 14.0, -PI / 2.0, -PI / 2.0 + TAU * progress, 96, Color(0.3, 1.0, 0.5, 0.9), 4.0)

func _ready() -> void:
	super._ready()
	minigame_id = "mix_it"
	fundamental_name = "Proportion"
	habit_name = "Impulsiveness"

	var viewport_size := get_viewport_rect().size
	_center = viewport_size * 0.5
	_radius = minf(viewport_size.x, viewport_size.y) * RING_RADIUS_FACTOR
	_target_angle = -PI / 2.0

	_build_overlay()
	_build_decoy_timer()
	start_minigame()

func start_minigame() -> void:
	super.start_minigame()
	# Impulsiveness dimunculkan lewat timer bumbu liar, bukan jadwal habit generik.
	habit_timer.stop()
	ladle_cursor.set_hover_cursor()
	_schedule_decoy()

func _process(delta: float) -> void:
	if not is_running or _round_over:
		return

	_update_tracing(delta)
	_update_overlay()

func _update_tracing(delta: float) -> void:
	var mouse := get_viewport().get_mouse_position()
	var offset := mouse - _center
	var dist := offset.length()
	_player_angle = offset.angle()
	_engaged = absf(dist - _radius) <= _radius * RADIAL_TOLERANCE

	var angular_speed := TAU / (BEATS_PER_ROTATION * RhythmClock.seconds_per_beat())
	_target_angle = wrapf(_target_angle + angular_speed * delta, -PI, TAU - PI)
	_total_advanced += angular_speed * delta

	if _engaged:
		var error := absf(wrapf(_player_angle - _target_angle, -PI, PI))
		var error_ratio := clampf(error / PI, 0.0, 1.0)
		fundamental_score -= error_ratio * TRACING_PENALTY_RATE * delta
	else:
		# Tidak mengikuti lingkaran sama sekali juga merusak adukan.
		fundamental_score -= IDLE_PENALTY_RATE * delta

	if _total_advanced >= TARGET_ROTATIONS * TAU:
		_finish_round()

func _update_overlay() -> void:
	_overlay.target_angle = _target_angle
	_overlay.player_angle = _player_angle
	_overlay.engaged = _engaged
	_overlay.progress = clampf(_total_advanced / (TARGET_ROTATIONS * TAU), 0.0, 1.0)
	_overlay.queue_redraw()

func _finish_round() -> void:
	if _round_over:
		return
	_round_over = true
	_clear_decoy()
	finish_minigame()

func _schedule_decoy() -> void:
	if _round_over:
		return
	_decoy_timer.start(randf_range(2.0, 4.0))

func _on_decoy_timer_timeout() -> void:
	if not is_running or _round_over:
		return
	_spawn_decoy()
	_schedule_decoy()

func _spawn_decoy() -> void:
	if _decoy_button != null:
		return
	var viewport_size := get_viewport_rect().size
	_decoy_button = Button.new()
	_decoy_button.text = DECOY_INGREDIENTS.pick_random()
	_decoy_button.add_theme_font_size_override("font_size", 24)
	_decoy_button.position = Vector2(
		randf_range(viewport_size.x * 0.1, viewport_size.x * 0.8),
		randf_range(viewport_size.y * 0.1, viewport_size.y * 0.8),
	)
	_decoy_button.pressed.connect(_on_decoy_pressed)
	_decoy_layer.add_child(_decoy_button)
	EventBus.habit_triggered.emit(habit_name, 1.0)

func _on_decoy_pressed() -> void:
	# Impulsiveness: menuruti godaan menambah bumbu liar.
	fundamental_score -= DECOY_PENALTY
	_clear_decoy()

func _clear_decoy() -> void:
	if _decoy_button != null:
		if is_instance_valid(_decoy_button):
			_decoy_button.queue_free()
		_decoy_button = null

func _build_overlay() -> void:
	_overlay = CircleOverlay.new()
	_overlay.center = _center
	_overlay.radius = _radius
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.position = Vector2.ZERO
	_overlay.size = get_viewport_rect().size
	add_child(_overlay)

func _build_decoy_timer() -> void:
	_decoy_layer = CanvasLayer.new()
	_decoy_layer.layer = 5
	add_child(_decoy_layer)
	_decoy_timer = Timer.new()
	_decoy_timer.one_shot = true
	_decoy_timer.timeout.connect(_on_decoy_timer_timeout)
	add_child(_decoy_timer)

func finish_minigame() -> void:
	ladle_cursor.reset_cursor()
	super.finish_minigame()

func _exit_tree() -> void:
	ladle_cursor.reset_cursor()
